#!/bin/bash
# Emit one row per (theme, background) pair:
#   name<TAB>themePreview<TAB>backgroundPath<TAB>backgroundLabel
# Rows are deliberately strict: any field containing a tab/newline is skipped,
# and theme names are vetted before they ever reach an argv element or a state
# path. Unusual but legitimate names (spaces, unicode) are fine.
set -o pipefail

rows=$(omarchy-theme-switcher --print-rows 2>/dev/null) || exit 0
[[ -n $rows ]] || exit 0

state_dir="$HOME/.local/state/omarchy/theme-backgrounds"
current_theme_name=$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)
user_backgrounds="$HOME/.config/omarchy/backgrounds"
user_themes="$HOME/.config/omarchy/themes"
stock_themes="${OMARCHY_PATH:-/usr/share/omarchy}/themes"

media_test=( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \
             -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.avif' \
             -o -iname '*.mp4' -o -iname '*.m4v' -o -iname '*.mov' \
             -o -iname '*.webm' -o -iname '*.mkv' )

# A name must be a single safe path component and a single argv element.
safe_name() {
  local value="${1:-}"
  [[ -n $value && $value != .* && $value != */* && $value != *'|'* ]] || return 1
  [[ ${#value} -le 128 ]] || return 1
  [[ $value != *$'\t'* && $value != *$'\n'* && $value != *$'\r'* ]] || return 1
  [[ ! $value =~ [[:cntrl:]] ]] || return 1
  return 0
}

safe_path() {
  local value="${1:-}"
  [[ -n $value && $value != *$'\t'* && $value != *$'\n'* && $value != *$'\r'* ]] || return 1
  [[ ! $value =~ [[:cntrl:]] ]] || return 1
  return 0
}

declare -A seen_theme=()

while IFS= read -r row; do
  [[ -n $row ]] || continue
  preview=${row%%$'\t'*}
  safe_path "$preview" || continue
  [[ -e $preview ]] || continue

  name=${preview##*/}
  name=${name%.*}
  safe_name "$name" || continue
  # A theme may ship several preview formats; list it only once.
  [[ -z ${seen_theme[$name]+x} ]] || continue
  seen_theme[$name]=1

  mapfile -d '' -t found < <(
    find -L "$user_backgrounds/$name/" "$user_themes/$name/backgrounds/" "$stock_themes/$name/backgrounds/" \
      -maxdepth 1 -type f \( "${media_test[@]}" \) -print0 2>/dev/null | sort -z
  )

  # A user theme can shadow a stock theme; keep the first copy of each file.
  declare -A seen_file=()
  unique=()
  for file in "${found[@]}"; do
    safe_path "$file" || continue
    base=${file##*/}
    [[ -n ${seen_file[$base]+x} ]] && continue
    seen_file[$base]=1
    unique+=("$file")
  done

  # Show the currently active/remembered wallpaper first for each theme.
  remembered=""
  if [[ $name == "$current_theme_name" ]]; then
    remembered=$(readlink -f "$HOME/.local/state/omarchy/current/background" 2>/dev/null || true)
  fi
  state_file="$state_dir/$name"
  if [[ -z $remembered && -f $state_file ]]; then
    candidate=$(cat "$state_file" 2>/dev/null || true)
    [[ -f $candidate ]] && remembered=$(readlink -f "$candidate" 2>/dev/null || true)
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
    safe_path "$background" || continue
    label=${background##*/}
    label=${label%.*}
    label=${label//$'\t'/ }
    printf '%s\t%s\t%s\t%s\n' "$name" "$preview" "$background" "$label"
  done
done <<< "$rows"
