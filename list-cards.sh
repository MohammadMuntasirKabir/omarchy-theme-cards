#!/bin/bash
# Build one row per (theme, wallpaper) pair using Omarchy's own data:
#   theme slug <TAB> theme preview <TAB> wallpaper <TAB> wallpaper name
# Themes come from Omarchy's theme switcher, and each theme's directory comes
# from `omarchy theme dir`, which already prefers a user-installed copy.
set -o pipefail

rows=$(omarchy-theme-switcher --print-rows 2>/dev/null) || exit 0

while IFS= read -r row; do
  [[ -n $row ]] || continue
  preview=${row%%$'\t'*}
  slug=${preview##*/}
  slug=${slug%.*}

  theme_dir=$(omarchy theme dir "$slug" 2>/dev/null) || continue
  [[ -n $theme_dir ]] || continue

  # Only the background locations Omarchy itself reads.
  for dir in "$theme_dir/backgrounds" "$HOME/.config/omarchy/backgrounds/$slug"; do
    [[ -d $dir ]] || continue
    for background in "$dir"/*; do
      [[ -f $background ]] || continue
      case "$background" in
        *.jpg|*.jpeg|*.png|*.webp|*.gif|*.bmp|*.avif) ;;
        *) continue ;;
      esac
      label=${background##*/}
      printf '%s\t%s\t%s\t%s\n' "$slug" "$preview" "$background" "${label%.*}"
    done
  done
done <<< "$rows"
