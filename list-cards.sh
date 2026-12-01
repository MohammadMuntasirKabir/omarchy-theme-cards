#!/bin/bash
# Build one row per (theme, wallpaper) pair from Omarchy's own sources:
#   theme slug <TAB> theme preview <TAB> wallpaper <TAB> wallpaper name
# Falls back to direct theme directories if the theme switcher is unavailable
# or its cached rows are empty. Malformed rows are skipped, never rendered.
set -o pipefail

stock_themes="${OMARCHY_PATH:-/usr/share/omarchy}/themes"
user_themes="$HOME/.config/omarchy/themes"
user_backgrounds="$HOME/.config/omarchy/backgrounds"

safe_name() {
  local value="${1:-}"
  [[ -n $value && $value != .* && $value != */* && $value != *'|'* ]] || return 1
  [[ ${#value} -le 128 ]] || return 1
  [[ ! $value =~ [[:cntrl:]] ]] || return 1
}

safe_path() {
  local value="${1:-}"
  [[ -n $value && ! $value =~ [[:cntrl:]] ]] || return 1
}

theme_dir_for() {
  local slug="$1" dir
  dir=$(timeout 5 omarchy theme dir "$slug" 2>/dev/null || true)
  if [[ -n $dir && -d $dir ]]; then
    printf '%s\n' "$dir"
    return 0
  fi
  for dir in "$user_themes/$slug" "$stock_themes/$slug"; do
    [[ -d $dir ]] && { printf '%s\n' "$dir"; return 0; }
  done
  return 1
}

# Normalise both sources to slug<TAB>preview entries.
entries=()
rows=$(timeout 20 omarchy-theme-switcher --print-rows 2>/dev/null || true)
if [[ -n $rows ]]; then
  while IFS= read -r row; do
    [[ -n $row ]] || continue
    preview=${row%%$'\t'*}
    safe_path "$preview" && [[ -e $preview ]] || continue
    slug=${preview##*/}
    slug=${slug%.*}
    safe_name "$slug" || continue
    entries+=("$slug"$'\t'"$preview")
  done <<< "$rows"
else
  # Fallback: enumerate the same directories Omarchy itself uses. A theme with
  # no preview image uses its first background as the card image.
  for theme_dir in "$user_themes"/* "$stock_themes"/*; do
    [[ -d $theme_dir ]] || continue
    slug=${theme_dir##*/}
    safe_name "$slug" || continue
    preview=""
    for candidate in preview.png preview.jpg preview.jpeg preview.webp preview.gif preview.bmp; do
      [[ -f $theme_dir/$candidate ]] && { preview="$theme_dir/$candidate"; break; }
    done
    if [[ -z $preview && -d $theme_dir/backgrounds ]]; then
      for candidate in "$theme_dir/backgrounds"/*; do
        [[ -f $candidate ]] || continue
        case "$candidate" in
          *.jpg|*.jpeg|*.png|*.webp|*.gif|*.bmp|*.avif) preview="$candidate"; break ;;
        esac
      done
    fi
    [[ -n $preview ]] && entries+=("$slug"$'\t'"$preview")
  done
fi

((${#entries[@]} > 0)) || exit 0

declare -A seen_theme=()
for entry in "${entries[@]}"; do
  IFS=$'\t' read -r slug preview <<< "$entry"
  safe_name "$slug" && safe_path "$preview" || continue
  [[ -z ${seen_theme[$slug]+x} ]] || continue
  seen_theme[$slug]=1

  theme_dir=$(theme_dir_for "$slug") || continue

  declare -A seen_background=()
  for dir in "$theme_dir/backgrounds" "$user_backgrounds/$slug"; do
    [[ -d $dir ]] || continue
    for background in "$dir"/*; do
      [[ -f $background ]] || continue
      safe_path "$background" || continue
      case "$background" in
        *.jpg|*.jpeg|*.png|*.webp|*.gif|*.bmp|*.avif|*.mp4|*.m4v|*.mov|*.webm|*.mkv|*.avi) ;;
        *) continue ;;
      esac
      background_key=$(readlink -f "$background" 2>/dev/null || printf '%s' "$background")
      [[ -z ${seen_background[$background_key]+x} ]] || continue
      seen_background[$background_key]=1
      label=${background##*/}
      printf '%s\t%s\t%s\t%s\n' "$slug" "$preview" "$background" "${label%.*}"
    done
  done
done
