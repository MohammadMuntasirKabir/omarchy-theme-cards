#!/bin/bash
# Print the colour roles of a theme as key<TAB>#hex lines.
# Used to theme the GUI preview terminal / neovim / file manager / browser windows.
name="${1:-}"
[[ $name =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || exit 1

path=""
for base in "$HOME/.config/omarchy/themes/$name" "${OMARCHY_PATH:-/usr/share/omarchy}/themes/$name"; do
  if [[ -f $base/colors.toml ]]; then
    path="$base/colors.toml"
    break
  fi
done
[[ -n $path ]] || exit 0

while IFS= read -r line; do
  [[ $line =~ ^([a-z_]+)[[:space:]]*=[[:space:]]*\"([^\"]+)\" ]] || continue
  printf '%s\t%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
done < "$path"
