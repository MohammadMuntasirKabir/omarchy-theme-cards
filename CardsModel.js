// Parsing/helpers for the rows produced by list-cards.sh.
// Rows are: name<TAB>previewPath<TAB>backgroundPath<TAB>backgroundLabel
function parse(text) {
  var out = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var columns = lines[i].split("\t")
    var name = columns[0]
    if (!name) continue
    out.push({
      name: name,
      preview: columns[1] || "",
      background: columns[2] || columns[1] || "",
      backgroundLabel: columns[3] || ""
    })
  }
  return out
}

function label(name) {
  return String(name || "")
    .replace(/[-_]+/g, " ")
    .replace(/\b\w/g, function(match) { return match.toUpperCase() })
}

function matchesCard(card, needle) {
  if (!card) return false
  if (!needle) return true
  return String(card.name).toLowerCase().indexOf(needle) !== -1
      || label(card.name).toLowerCase().indexOf(needle) !== -1
      || String(card.backgroundLabel || "").toLowerCase().indexOf(needle) !== -1
}

// Indices of cards that pass the filter, in list order.
function matching(cards, filter) {
  var needle = String(filter || "").trim().toLowerCase()
  var out = []
  for (var i = 0; i < cards.length; i++) {
    if (matchesCard(cards[i], needle)) out.push(i)
  }
  return out
}

// A video wallpaper cannot be drawn by a still Image; fall back to the
// theme's preview so the card and the full-screen preview never go blank.
function isVideo(path) {
  return /\.(mp4|m4v|mov|webm|mkv|avi)$/i.test(String(path || ""))
}

function previewFor(card) {
  if (!card) return ""
  return isVideo(card.background) ? (card.preview || card.background) : (card.background || card.preview || "")
}

function backgroundFor(cards, index) {
  return previewFor(cards[index])
}

// Names reach an argv element and a state-file path. The shell script already
// vets them; mirror the check here as defence in depth.
function validThemeName(name) {
  var value = String(name || "")
  if (!value || value.length > 128) return false
  if (value.charAt(0) === "." || value.indexOf("/") !== -1 || value.indexOf("|") !== -1) return false
  return !/[\x00-\x1f\x7f\t\n\r]/.test(value)
}
