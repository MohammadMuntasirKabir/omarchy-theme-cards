#!/bin/bash
# Compatibility check for Theme Cards.
#   1. Validates the rows/palette produced from the currently installed themes.
#   2. Runs the same scripts against an isolated fake HOME containing awkward
#      theme names, spaced filenames, videos, duplicate previews and a broken
#      colours file.
# Exits non-zero on any structural problem.
set -u

PLUGIN_DIR="$(cd "$(dirname "$0")" && pwd)"
fail=0
bad() { printf 'FAIL: %s\n' "$*" >&2; fail=1; }
ok()  { printf 'ok: %s\n' "$*"; }

echo "== installed themes =="

rows=$("$PLUGIN_DIR/list-cards.sh")
count=$(printf '%s\n' "$rows" | grep -c . || true)
echo "cards: $count"

if [[ -z $rows ]]; then
  bad "no cards produced"
else
  while IFS= read -r row; do
    [[ -n $row ]] || continue
    IFS=$'\t' read -r name preview background label <<< "$row"
    if [[ -z $name || -z $preview || -z $background || -z $label ]]; then
      bad "incomplete row: $row"
      continue
    fi
    [[ $name != */* && $name != .* ]] || bad "unsafe theme name: $name"
    [[ $preview != *$'\t'* && $background != *$'\t'* ]] || bad "tab in path: $row"
    [[ -e $preview ]] || bad "missing preview: $preview"
    [[ -e $background ]] || bad "missing background: $background"
  done <<< "$rows"

  dupes=$(printf '%s\n' "$rows" | cut -f1,3 | sort | uniq -d | wc -l)
  [[ $dupes -eq 0 ]] || bad "$dupes duplicate theme/background pairs"
fi

while IFS= read -r name; do
  [[ -n $name ]] || continue
  colors=$("$PLUGIN_DIR/theme-colors.sh" "$name")
  while IFS= read -r line; do
    [[ -n $line ]] || continue
    key=${line%%$'\t'*}
    value=${line#*$'\t'}
    [[ $key =~ ^[a-z_]+$ ]] || bad "bad colour key '$key' for $name"
    [[ $value =~ ^#[0-9A-Fa-f]{3,8}$ ]] || bad "bad colour value '$value' for $name"
  done <<< "$colors"
done < <(printf '%s\n' "$rows" | cut -f1 | sort -u)
ok "installed theme data is structurally valid"

echo
echo "== isolated edge cases =="

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
export OMARCHY_PATH="$tmp/omarchy"
export PATH="$tmp/bin:$PATH"

mkdir -p "$HOME/.config/omarchy/themes" "$HOME/.local/state/omarchy/current" \
         "$OMARCHY_PATH/themes" "$tmp/bin" "$tmp/previews"

cat > "$tmp/bin/omarchy-theme-switcher" <<'SCRIPT'
#!/bin/bash
[[ ${1:-} == --print-rows ]] || exit 0
for preview in "$@"; do :; done
printf '%s\t%s\n' \
  "$PREVIEW_DIR/normal.png" "" \
  "$PREVIEW_DIR/Theme With Spaces.png" "" \
  "$PREVIEW_DIR/dup.png" "$PREVIEW_DIR/dup.jpg" \
  "$PREVIEW_DIR/broken.png" ""
SCRIPT
chmod +x "$tmp/bin/omarchy-theme-switcher"
export PREVIEW_DIR="$tmp/previews"

make_theme() {
  local root="$1" name="$2" preview="$3"
  mkdir -p "$root/$name/backgrounds"
  : > "$root/$name/$preview"
  ln -sf "$root/$name/$preview" "$PREVIEW_DIR/$preview"
}

make_theme "$HOME/.config/omarchy/themes" "normal" "normal.png"
for f in 'a.jpg' 'b with space.png' 'clip.mp4'; do : > "$HOME/.config/omarchy/themes/normal/backgrounds/$f"; done
make_theme "$HOME/.config/omarchy/themes" "Theme With Spaces" "Theme With Spaces.png"
: > "$HOME/.config/omarchy/themes/Theme With Spaces/backgrounds/wall.png"
make_theme "$OMARCHY_PATH/themes" "dup" "dup.png"
: > "$OMARCHY_PATH/themes/dup/backgrounds/one.png"
ln -sf "$OMARCHY_PATH/themes/dup/dup.png" "$PREVIEW_DIR/dup.jpg"
make_theme "$OMARCHY_PATH/themes" "broken" "broken.png"
printf 'accent = "not-a-colour"\nbackground = "#101010"\n' > "$OMARCHY_PATH/themes/broken/colors.toml"

edge=$("$PLUGIN_DIR/list-cards.sh")
printf '%s\n' "$edge" | grep -q $'^normal\t' || bad "missing normal theme"
printf '%s\n' "$edge" | grep -q $'^Theme With Spaces\t' || bad "theme with spaces was dropped"
printf '%s\n' "$edge" | grep -q 'b with space.png' || bad "spaced filename was dropped"
printf '%s\n' "$edge" | grep -q 'clip.mp4' || bad "video background was dropped"
[[ $(printf '%s\n' "$edge" | grep -c $'^dup\t') -eq 1 ]] || bad "duplicate preview produced extra cards"
[[ -z $(printf '%s\n' "$edge" | cut -f1 | grep -E '[[:cntrl:]]') ]] || bad "control character in a theme name"

broken_colors=$("$PLUGIN_DIR/theme-colors.sh" broken)
[[ $broken_colors != *"not-a-colour"* ]] || bad "invalid colour value was passed through"
[[ $broken_colors == *$'background\t#101010'* ]] || bad "valid colour value was dropped"
[[ -n $broken_colors ]] && ok "malformed colours fall back cleanly"

ok "awkward names, video backgrounds and duplicate previews handled"

echo
if [[ $fail -eq 0 ]]; then
  echo "ALL CHECKS PASSED"
else
  echo "SOME CHECKS FAILED" >&2
fi
exit "$fail"
