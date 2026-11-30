.pragma library
.import "PixelFont.js" as Font

var maxLength = 24

function layout(text) {
    if (typeof text !== "string")
        text = ""
    text = text.trim()
    var chars = []
    for (var i = 0; i < text.length && chars.length < maxLength; i++) {
        var ch = text[i]
        var g = Font.glyph(ch)
        if (g !== null)
            chars.push(ch)
    }
    // Dropping a character can leave a space at either end; trim again so the word stays centred.
    while (chars.length && chars[0] === " ")
        chars.shift()
    while (chars.length && chars[chars.length - 1] === " ")
        chars.pop()
    var columns = chars.length * 6 - 1
    var half = (columns - 1) / 2
    var scale = columns > 41 ? 41 / columns : 1
    if (chars.length === 0) {
        columns = 0
        half = 0
        scale = 1
    }
    var carvings = []
    var pixels = []
    var links = []
    for (var i = 0; i < chars.length; i++) {
        var ch = chars[i]
        var g = Font.glyph(ch)
        if (g === null)
            continue
        var path = []
        for (var row = 0; row < 7; row++) {
            for (var j = 0; j < 5; j++) {
                var col = row % 2 ? 4 - j : j
                if (g[row][col] !== "1")
                    continue
                var seed = (i * 6 + col) * 7 + row
                var point = {
                    x: i * 6 + col - half,
                    y: row - 3,
                    letter: carvings.length,
                    scatter: random(seed, 5),
                    drift: random(seed, 9),
                    turn: random(seed, 13),
                    flare: random(seed, 17)
                }
                path.push(point)
                pixels.push(point)
            }
        }
        if (path.length > 0) {
            path[Math.floor(path.length / 2)].leader = true
            for (var a = 0; a < path.length; a++) {
                for (var b = a + 1; b < path.length; b++) {
                    if (Math.abs(path[a].x - path[b].x) <= 1 && Math.abs(path[a].y - path[b].y) <= 1) {
                        links.push([path[a], path[b]])
                    }
                }
            }
            carvings.push(path)
        }
    }
    return { carvings: carvings, pixels: pixels, links: links, columns: columns, scale: scale }
}

function random(seed, salt) {
    var n = Math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453
    return n - Math.floor(n)
}
