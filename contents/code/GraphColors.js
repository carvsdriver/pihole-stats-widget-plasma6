.pragma library

var palette = [
    "#F44336", "#E91E63", "#9C27B0", "#673AB7",
    "#3F51B5", "#2196F3", "#03A9F4", "#00BCD4",
    "#009688", "#4CAF50", "#8BC34A", "#CDDC39",
    "#FFC107", "#FF9800", "#FF5722", "#795548"
]

var queryColors = {
    forwarded: "#4CAF50",
    cached:    "#2196F3",
    blocked:   "#F44336",
    other:     "#9E9E9E"
}

var donutPalette = [
    "#EF4444", "#3B82F6", "#10B981", "#F59E0B",
    "#8B5CF6", "#EC4899", "#06B6D4", "#84CC16"
]

function hashColor(id) {
    var hash = 0
    for (var i = 0; i < id.length; i++)
        hash = (hash * 31 + id.charCodeAt(i)) & 0xffffffff
    var r = (hash >> 16) & 0xff
    var g = (hash >> 8) & 0xff
    var b = hash & 0xff
    return "rgb(" + r + "," + g + "," + b + ")"
}

// index: the client's rank in a list sorted by total query count descending.
// Clients with index < palette.length get a distinct palette color; others
// fall back to a deterministic hash of their ID.
function colorForClient(id, index) {
    if (index < palette.length)
        return palette[index]
    return hashColor(id)
}
