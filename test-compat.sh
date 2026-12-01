#!/bin/bash
# Compatibility checks for Theme Cards. Reads real themes, then exercises the
# helpers against an isolated temporary HOME with awkward but valid content.
set -u

PLUGIN_DIR="$(cd "$(dirname "$0")" && pwd)"
fail=0
bad() { printf 'FAIL: %s\n' "$*" >&2; fail=1; }
ok()  { printf 'ok: %s\n' "$*"; }

check_rows() {
  local rows="$1" row name preview background label
  while IFS= read -r row; do
    [[ -n $row ]] || continue
    IFS=$'\t' read -r name preview background label <<< "$row"
    [[ -n $name && -n $preview && -n $background && -n $label ]] || bad "incomplete row: $row"
    [[ $name != */* && $name != .* ]] || bad "unsafe theme name: $name"
    [[ -e $preview ]] || bad "missing preview: $preview"
    [[ -e $background ]] || bad "missing wallpaper: $background"
  done <<< "$rows"
}

echo "== installed themes =="
rows=$("$PLUGIN_DIR/list-cards.sh")
count=$(printf '%s\n' "$rows" | grep -c . || true)
themes=$(printf '%s\n' "$rows" | cut -f1 | sort -u | grep -c . || true)
echo "themes: $themes   cards: $count"
[[ $count -gt 0 ]] || bad "no cards produced"
check_rows "$rows"
dupes=$(printf '%s\n' "$rows" | cut -f1,3 | sort | uniq -d | wc -l)
[[ $dupes -eq 0 ]] || bad "$dupes duplicate theme/wallpaper pairs"
ok "installed theme data"

echo
echo "== isolated edge cases =="
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
export OMARCHY_PATH="$tmp/omarchy"
export PATH="$tmp/bin:$PATH"
export PREVIEW_DIR="$tmp/previews"
mkdir -p "$HOME/.config/omarchy/themes" "$HOME/.local/state/omarchy/current" \
         "$OMARCHY_PATH/themes" "$tmp/bin" "$PREVIEW_DIR"

cat > "$tmp/bin/omarchy-theme-switcher" <<'SCRIPT'
#!/bin/bash
[[ ${SWITCHER_FAIL:-0} == 1 ]] && exit 1
[[ ${1:-} == --print-rows ]] || exit 0
printf '%s\t%s\n' \
  "$PREVIEW_DIR/normal.png" "" \
  "$PREVIEW_DIR/Theme With Spaces.png" "" \
  "$PREVIEW_DIR/dup.png" "$PREVIEW_DIR/dup.jpg" \
  "$PREVIEW_DIR/broken.png" ""
SCRIPT
cat > "$tmp/bin/omarchy" <<'SCRIPT'
#!/bin/bash
[[ ${1:-} == theme && ${2:-} == dir ]] || exit 1
for dir in "$HOME/.config/omarchy/themes/$3" "$OMARCHY_PATH/themes/$3"; do
  [[ -d $dir ]] && { echo "$dir"; exit 0; }
done
exit 1
SCRIPT
chmod +x "$tmp/bin/"*

make_theme() {
  local root="$1" name="$2" preview="$3"
  mkdir -p "$root/$name/backgrounds"
  : > "$root/$name/$preview"
  ln -sf "$root/$name/$preview" "$PREVIEW_DIR/$preview"
}

make_theme "$HOME/.config/omarchy/themes" "normal" "normal.png"
for file in a.jpg 'b with space.png' clip.mp4; do
  : > "$HOME/.config/omarchy/themes/normal/backgrounds/$file"
done
# A user background with the same filename as a theme background must not
# produce a duplicate card.
mkdir -p "$HOME/.config/omarchy/backgrounds/normal"
ln -sf "$HOME/.config/omarchy/themes/normal/backgrounds/a.jpg" "$HOME/.config/omarchy/backgrounds/normal/a.jpg"

make_theme "$HOME/.config/omarchy/themes" "Theme With Spaces" "Theme With Spaces.png"
: > "$HOME/.config/omarchy/themes/Theme With Spaces/backgrounds/wall.png"
make_theme "$OMARCHY_PATH/themes" "dup" "dup.png"
: > "$OMARCHY_PATH/themes/dup/backgrounds/one.png"
ln -sf "$OMARCHY_PATH/themes/dup/dup.png" "$PREVIEW_DIR/dup.jpg"
make_theme "$OMARCHY_PATH/themes" "broken" "broken.png"
: > "$OMARCHY_PATH/themes/broken/backgrounds/a.png"
mkdir -p "$OMARCHY_PATH/themes/no-preview/backgrounds"
: > "$OMARCHY_PATH/themes/no-preview/backgrounds/one.png"
printf 'accent = "not-a-colour"\nbackground = "#101010"\n' > "$OMARCHY_PATH/themes/broken/colors.toml"

edge=$("$PLUGIN_DIR/list-cards.sh")
printf '%s\n' "$edge" | grep -q $'^normal\t' || bad "missing normal theme"
printf '%s\n' "$edge" | grep -q $'^Theme With Spaces\t' || bad "theme with spaces dropped"
printf '%s\n' "$edge" | grep -q 'b with space.png' || bad "spaced filename dropped"
printf '%s\n' "$edge" | grep -q 'clip.mp4' || bad "video background dropped"
[[ $(printf '%s\n' "$edge" | grep -c $'^dup\t') -eq 1 ]] || bad "duplicate preview produced extra cards"
[[ $(printf '%s\n' "$edge" | grep -c $'^normal\t.*/a.jpg') -eq 1 ]] || bad "duplicate background produced extra cards"
check_rows "$edge"

broken_colors=$("$PLUGIN_DIR/theme-colors.sh" broken)
[[ $broken_colors != *"not-a-colour"* ]] || bad "invalid colour passed through"
[[ $broken_colors == *$'background\t#101010'* ]] || bad "valid colour dropped"
ok "awkward names, videos, duplicate previews/backgrounds and malformed colours"

echo
echo "== switcher failure fallback =="
export SWITCHER_FAIL=1
fallback=$("$PLUGIN_DIR/list-cards.sh")
printf '%s\n' "$fallback" | grep -q $'^Theme With Spaces\t' || bad "fallback lost spaced theme"
printf '%s\n' "$fallback" | grep -q $'^no-preview\t' || bad "fallback dropped theme without a preview"
check_rows "$fallback"
ok "fallback enumeration works without the theme switcher"

echo
if [[ $fail -eq 0 ]]; then
  echo "ALL CHECKS PASSED"
else
  echo "SOME CHECKS FAILED" >&2
fi
exit "$fail"
