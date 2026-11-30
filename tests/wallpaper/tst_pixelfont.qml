// Contract tests for wallpapers/pixel-voyage/contents/ui/PixelFont.js. Run: qmltestrunner -platform offscreen -input tests/wallpaper
import QtQuick
import QtTest
import "../../wallpapers/pixel-voyage/contents/ui/PixelFont.js" as Font

TestCase {
    name: "PixelFont"
    readonly property string upper: "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    readonly property string lower: "abcdefghijklmnopqrstuvwxyz"
    readonly property string digits: "0123456789"
    readonly property string punct: ":-./'!?"

    function wellFormed(g) {
        if (!g || g.length !== 7)
            return false
        for (var r = 0; r < 7; r++)
            if (typeof g[r] !== "string" || !/^[01]{5}$/.test(g[r]))
                return false
        return true
    }
    function lit(g) { return g.join("").split("1").length - 1 }

    function test_dimensions() {
        compare(Font.rows, 7)
        compare(Font.columns, 5)
    }
    function test_every_supported_character_is_7x5() {
        var all = upper + lower + digits + punct + " "
        for (var i = 0; i < all.length; i++)
            verify(wellFormed(Font.glyph(all[i])), "malformed glyph for " + JSON.stringify(all[i]))
    }
    function test_space_is_blank_and_others_are_not() {
        compare(Font.glyph(" ").join(""), "00000000000000000000000000000000000")
        var all = upper + lower + digits + punct
        for (var i = 0; i < all.length; i++)
            verify(lit(Font.glyph(all[i])) > 0, "blank glyph for " + all[i])
    }
    function test_unsupported_input_returns_null() {
        compare(Font.glyph("€"), null)
        compare(Font.glyph(""), null)
        compare(Font.glyph("AB"), null)
        compare(Font.glyph(undefined), null)
    }
    function test_keeps_the_original_glyphs() {
        compare(Font.glyph("B"), ["11110","10001","10001","11110","10001","10001","11110"])
        compare(Font.glyph("a"), ["00000","00000","01110","00001","01111","10001","01111"])
        compare(Font.glyph("z"), ["00000","00000","11111","00010","00100","01000","11111"])
        compare(Font.glyph("i"), ["00100","00000","01100","00100","00100","00100","01110"])
        compare(Font.glyph("t"), ["01000","01000","11110","01000","01000","01001","00110"])
        compare(Font.glyph("e"), ["00000","00000","01110","10001","11111","10000","01111"])
    }
    function test_glyphs_are_distinct_within_each_set() {
        var sets = [upper, lower, digits, punct]
        for (var s = 0; s < sets.length; s++) {
            var seen = {}
            for (var i = 0; i < sets[s].length; i++) {
                var key = Font.glyph(sets[s][i]).join("")
                verify(!(key in seen), sets[s][i] + " looks the same as " + seen[key])
                seen[key] = sets[s][i]
            }
        }
    }
    function test_confusable_pairs_differ() {
        var pairs = ["O0", "Il", "I1", "l1", "S5", "B8", "Z2", "o0"]
        for (var i = 0; i < pairs.length; i++)
            verify(Font.glyph(pairs[i][0]).join("") !== Font.glyph(pairs[i][1]).join(""), pairs[i] + " identical")
    }
    function test_lowercase_letters_differ_from_their_capitals_where_shapes_differ() {
        var differ = "abdefghiqrt"
        for (var i = 0; i < differ.length; i++)
            verify(Font.glyph(differ[i]).join("") !== Font.glyph(differ[i].toUpperCase()).join(""), differ[i])
    }
    function test_colon_is_two_separate_dots() {
        var g = Font.glyph(":")
        var rows = g.map(function(r) { return r.indexOf("1") >= 0 })
        verify(lit(g) >= 2 && lit(g) <= 8, "colon pixel count")
        var runs = 0
        for (var r = 0; r < 7; r++)
            if (rows[r] && (r === 0 || !rows[r - 1]))
                runs++
        compare(runs, 2)
    }
}
