#!/bin/bash
# Print the colour roles of a theme as key<TAB>#hex lines.
# Used to theme the GUI preview windows. Malformed values are dropped so the
# QML side falls back to its built-in colours instead of failing a binding.
name="${1:-}"

[[ -n $name && $name != .* && $name != */* && $name != *'|'* ]] || exit 1
[[ ${#name} -le 128 ]] || exit 1
[[ $name != *$'\t'* && $name != *$'\n'* && $name != *$'\r'* ]] || exit 1
[[ ! $name =~ [[:cntrl:]] ]] || exit 1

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
  key="${BASH_REMATCH[1]}"
  value="${BASH_REMATCH[2]}"
  # Only accept literal hex colours; rgba()/gradients and other non-colour
  # values are not valid QML colour strings.
  [[ $value =~ ^#[0-9A-Fa-f]{3,8}$ ]] || continue
  printf '%s\t%s\n' "$key" "$value"
done < "$path"
