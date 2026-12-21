.pragma library
// Which color a part of the card uses. source: 0 the card's accent, 1 the text color, 2 the Plasma accent, 3 a color
// of the user's own. (The card accent itself has its own list: 0 cover colors, 1 Plasma accent, 2 a color of its own.)
function pick(source, accent, text, plasma, custom) {
    return source === 1 ? text : source === 2 ? plasma : source === 3 ? custom : accent
}
// The four colors that can come from the cover (the panel, and the lyrics' shadow, outline and highlight): source 1 a shade of
// the cover's main color, anything else (0) the user's own color.
function fromCover(role, c) {
    return role === "panel" ? Qt.alpha(Qt.darker(c, 2.4), 0.85)
         : role === "shadow" ? Qt.alpha(Qt.darker(c, 5), 0.75)
         : role === "outline" ? Qt.darker(c, 3)
         : Qt.alpha(Qt.lighter(c, 1.5), 0.3)
}
function resolve(role, source, mine, cover) {
    return source === 1 ? fromCover(role, cover) : mine
}
function accent(source, cover, plasma, custom) {
    return source === 1 ? plasma : source === 2 ? custom : cover
}
