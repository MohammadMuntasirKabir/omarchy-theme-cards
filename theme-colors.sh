#!/bin/bash
# Print the colour roles a theme ships, as key<TAB>#hex lines. Invalid values
# are omitted so the GUI preview falls back to its built-in palette.
slug="${1:-}"
[[ -n $slug && $slug != */* && $slug != .* && ! $slug =~ [[:cntrl:]] ]] || exit 1

theme_dir=$(timeout 5 omarchy theme dir "$slug" 2>/dev/null || true)
if [[ -z $theme_dir || ! -d $theme_dir ]]; then
  for candidate in "$HOME/.config/omarchy/themes/$slug" "${OMARCHY_PATH:-/usr/share/omarchy}/themes/$slug"; do
    [[ -d $candidate ]] && { theme_dir="$candidate"; break; }
  done
fi
[[ -n $theme_dir && -f $theme_dir/colors.toml ]] || exit 0

awk '
  /^[a-z_]+[[:space:]]*=/ {
    key = $1
    gsub(/[[:space:]]/, "", key)
    value = substr($0, index($0, "=") + 1)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
    sub(/^"/, "", value)
    sub(/"$/, "", value)
    if (value ~ /^#[0-9A-Fa-f]{3,8}$/) print key "\t" value
  }
' "$theme_dir/colors.toml" 2>/dev/null || true
