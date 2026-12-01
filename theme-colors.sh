#!/bin/bash
# Print the colour roles a theme ships, as key<TAB>value lines.
# The theme path comes from Omarchy itself, so no theme discovery is done here.
slug="${1:-}"
[[ -n $slug ]] || exit 1

theme_dir=$(omarchy theme dir "$slug" 2>/dev/null) || exit 1
colors="$theme_dir/colors.toml"
[[ -f $colors ]] || exit 0

awk '
  /^[a-z_]+[[:space:]]*=/ {
    key = $1
    gsub(/[[:space:]]/, "", key)
    value = substr($0, index($0, "=") + 1)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
    sub(/^"/, "", value)
    sub(/"$/, "", value)
    print key "\t" value
  }
' "$colors"
