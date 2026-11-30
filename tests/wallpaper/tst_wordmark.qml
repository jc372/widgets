// Contract tests for wallpapers/pixel-voyage/contents/ui/Wordmark.js.
import QtQuick
import QtTest
import "../../wallpapers/pixel-voyage/contents/ui/Wordmark.js" as Wordmark

TestCase {
    name: "Wordmark"

    // The original module-level construction from the Bazzite version, kept verbatim as the golden reference.
    function original() {
        var glyphs = [
            ["11110","10001","10001","11110","10001","10001","11110"],
            ["00000","00000","01110","00001","01111","10001","01111"],
            ["00000","00000","11111","00010","00100","01000","11111"],
            ["00000","00000","11111","00010","00100","01000","11111"],
            ["00100","00000","01100","00100","00100","00100","01110"],
            ["01000","01000","11110","01000","01000","01001","00110"],
            ["00000","00000","01110","10001","11111","10000","01111"]
        ]
        function random(seed, salt) {
            var n = Math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453
            return n - Math.floor(n)
        }
        var carvings = [], pixels = [], links = []
        for (var letter = 0; letter < glyphs.length; letter++) {
            var path = []
            for (var row = 0; row < 7; row++) {
                for (var j = 0; j < 5; j++) {
                    var col = row % 2 ? 4 - j : j
                    if (glyphs[letter][row][col] !== "1")
                        continue
                    var seed = (letter * 6 + col) * 7 + row
                    var point = {
                        x: letter * 6 + col - 20, y: row - 3, letter: letter,
                        scatter: random(seed, 5), drift: random(seed, 9),
                        turn: random(seed, 13), flare: random(seed, 17)
                    }
                    path.push(point)
                    pixels.push(point)
                }
            }
            path[Math.floor(path.length / 2)].leader = true
            for (var a = 0; a < path.length; a++)
                for (var b = a + 1; b < path.length; b++)
                    if (Math.abs(path[a].x - path[b].x) <= 1 && Math.abs(path[a].y - path[b].y) <= 1)
                        links.push([path[a], path[b]])
            carvings.push(path)
        }
        return { carvings: carvings, pixels: pixels, links: links }
    }
    function key(p) { return [p.x, p.y, p.letter, p.scatter, p.drift, p.turn, p.flare, !!p.leader].join(",") }
    function finite(v) { return typeof v === "number" && isFinite(v) }

    function test_reproduces_the_original_word_exactly() {
        var want = original()
        var got = Wordmark.layout("Bazzite")
        compare(got.columns, 41)
        compare(got.scale, 1)
        compare(got.pixels.map(key), want.pixels.map(key))
        compare(got.carvings.length, 7)
        for (var c = 0; c < 7; c++)
            compare(got.carvings[c].map(key), want.carvings[c].map(key))
        compare(got.links.map(function(l) { return key(l[0]) + "|" + key(l[1]) }),
                want.links.map(function(l) { return key(l[0]) + "|" + key(l[1]) }))
    }
    function test_carvings_and_pixels_share_point_objects() {
        var got = Wordmark.layout("Hi 5")
        var n = 0
        for (var c = 0; c < got.carvings.length; c++)
            for (var i = 0; i < got.carvings[c].length; i++) {
                verify(got.pixels.indexOf(got.carvings[c][i]) >= 0)
                n++
            }
        compare(n, got.pixels.length)
    }
    function test_spaces_take_a_column_but_no_carving() {
        var got = Wordmark.layout("CachyOS 13:42")
        compare(got.columns, 13 * 6 - 1)
        compare(got.carvings.length, 12)
        fuzzyCompare(got.scale, 41 / 77, 1e-9)
        var maxX = -1e9, minX = 1e9
        for (var i = 0; i < got.pixels.length; i++) {
            maxX = Math.max(maxX, got.pixels[i].x)
            minX = Math.min(minX, got.pixels[i].x)
        }
        verify(minX >= -38 && maxX <= 38, "pixels outside the centred columns")
        // the space sits between "S" (index 6) and "1" (index 8): no pixel in column range of index 7
        for (var j = 0; j < got.pixels.length; j++) {
            var col = got.pixels[j].x + 38
            verify(col < 42 || col > 46, "pixel drawn in the space's columns")
        }
    }
    function test_every_carving_has_one_leader_and_its_index() {
        var got = Wordmark.layout("Fedora 9:05 PM")
        for (var c = 0; c < got.carvings.length; c++) {
            var path = got.carvings[c]
            verify(path.length > 0)
            compare(path.filter(function(p) { return p.leader }).length, 1)
            for (var i = 0; i < path.length; i++)
                compare(path[i].letter, c)
        }
    }
    function test_unsupported_characters_are_dropped() {
        compare(Wordmark.layout("A€B").pixels.map(key), Wordmark.layout("AB").pixels.map(key))
        // a dropped character must not leave a space at either end (the word would sit off centre)
        compare(Wordmark.layout("A €").pixels.map(key), Wordmark.layout("A").pixels.map(key))
        compare(Wordmark.layout("€ A").pixels.map(key), Wordmark.layout("A").pixels.map(key))
    }
    function test_trims_and_caps_length() {
        compare(Wordmark.layout("  Arch  ").pixels.map(key), Wordmark.layout("Arch").pixels.map(key))
        var long = Wordmark.layout("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        compare(long.columns, Wordmark.maxLength * 6 - 1)
        compare(Wordmark.maxLength, 24)
    }
    function test_empty_or_unusable_text_gives_an_empty_layout() {
        var cases = ["", "   ", "€€", null, undefined]
        for (var i = 0; i < cases.length; i++) {
            var got = Wordmark.layout(cases[i])
            compare(got.pixels.length, 0)
            compare(got.carvings.length, 0)
            compare(got.links.length, 0)
            compare(got.columns, 0)
            compare(got.scale, 1)
        }
    }
    function test_short_words_are_not_enlarged() {
        compare(Wordmark.layout("Hi").scale, 1)
        compare(Wordmark.layout("Hi").columns, 11)
    }
    function test_point_fields_are_finite_numbers() {
        var got = Wordmark.layout("Pop!_OS 24.04")
        verify(got.pixels.length > 0)
        for (var i = 0; i < got.pixels.length; i++) {
            var p = got.pixels[i]
            verify(finite(p.x) && finite(p.y) && finite(p.scatter) && finite(p.drift) && finite(p.turn) && finite(p.flare))
            verify(p.scatter >= 0 && p.scatter < 1 && p.flare >= 0 && p.flare < 1)
        }
    }
}
