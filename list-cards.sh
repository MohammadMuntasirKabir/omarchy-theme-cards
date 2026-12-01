#!/bin/bash
# Emit one row per (theme, background) pair:
#   name<TAB>themePreview<TAB>backgroundPath<TAB>backgroundLabel
# The theme preview is the theme preview (terminal, browser, file manager, ...);
# the background is the wallpaper that will actually be applied by the card.
set -o pipefail

rows=$(omarchy-theme-switcher --print-rows 2>/dev/null) || exit 0
[[ -n $rows ]] || exit 0

state_dir="$HOME/.local/state/omarchy/theme-backgrounds"
current_theme_name=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)
user_backgrounds="$HOME/.config/omarchy/backgrounds"
user_themes="$HOME/.config/omarchy/themes"
stock_themes="${OMARCHY_PATH:-/usr/share/omarchy}/themes"

image_test=( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \
             -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.avif' )

while IFS= read -r row; do
  [[ -n $row ]] || continue
  preview=${row%%$'\t'*}
  [[ -e $preview ]] || continue

  name=${preview##*/}
  name=${name%.*}
  # Only simple names ever reach an argv element or a state path.
  [[ $name =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || continue

  mapfile -d '' -t found < <(
    find -L "$user_backgrounds/$name/" "$user_themes/$name/backgrounds/" "$stock_themes/$name/backgrounds/" \
      -maxdepth 1 -type f \( "${image_test[@]}" \) -print0 2>/dev/null | sort -z
  )

  # A user theme can shadow a stock theme; keep the first copy of each file.
  declare -A seen=()
  unique=()
  for file in "${found[@]}"; do
    base=${file##*/}
    [[ -n ${seen[$base]+x} ]] && continue
    seen[$base]=1
    unique+=("$file")
  done

  # Show the currently active/remembered wallpaper first for each theme.
  remembered=""
  if [[ $name == "$current_theme_name" ]]; then
    remembered=$(readlink -f "$HOME/.local/state/omarchy/current/background" 2>/dev/null || true)
  fi
  state_file="$state_dir/$name"
  if [[ -z $remembered && -f $state_file ]]; then
    candidate=$(cat "$state_file" 2>/dev/null)
    [[ -f $candidate ]] && remembered=$(readlink -f "$candidate")
  fi

  ordered=()
  if [[ -n $remembered ]]; then
    for file in "${unique[@]}"; do
      [[ ${file##*/} == "${remembered##*/}" ]] && ordered+=("$file")
    done
  fi
  for file in "${unique[@]}"; do
    [[ -n $remembered && ${file##*/} == "${remembered##*/}" ]] && continue
    ordered+=("$file")
  done
  ((${#ordered[@]} > 0)) || ordered=("$preview")

  for background in "${ordered[@]}"; do
    label=${background##*/}
    label=${label%.*}
    printf '%s\t%s\t%s\t%s\n' "$name" "$preview" "$background" "$label"
  done
done <<< "$rows"
