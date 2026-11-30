// Contract tests for wallpapers/pixel-voyage/contents/ui/Scene.js: any word lays out and every phase draws.
import QtQuick
import QtTest
import "../../wallpapers/pixel-voyage/contents/ui/Scene.js" as Scene

TestCase {
    name: "Scene"
    readonly property var plates: ({ earth: "", hole: "", nebula: "", starship: "", destination: "" })

    // A 2D context that accepts every call and counts non-finite numbers passed to it.
    function mockContext(stats) {
        var gradient = { addColorStop: function() {} }
        return new Proxy({}, {
            get: function(target, name) {
                if (name in target)
                    return target[name]
                return function() {
                    stats.calls++
                    for (var i = 0; i < arguments.length; i++)
                        if (typeof arguments[i] === "number" && !isFinite(arguments[i]))
                            stats.bad++
                    return gradient
                }
            },
            set: function(target, name, value) {
                if (typeof value === "number" && !isFinite(value))
                    stats.bad++
                target[name] = value
                return true
            }
        })
    }

    function drawAll(word, width, height) {
        Scene.setWord(word)
        var stats = { calls: 0, bad: 0 }
        var ctx = mockContext(stats)
        for (var t = 0; t < Scene.cycleLength; t += 0.5)
            Scene.draw(ctx, width, height, t, 1, plates)
        Scene.draw(ctx, width, height, Scene.restPhase, 3, plates)
        return stats
    }

    function test_api_is_kept() {
        compare(typeof Scene.draw, "function")
        compare(typeof Scene.setWord, "function")
        compare(Scene.cycleLength, 96)
        compare(Scene.restPhase, 86)
    }
    function test_every_phase_draws_for_any_word() {
        var words = ["Bazzite", "CachyOS 1:42 PM", "Hi", "", "ABCDEFGHIJKLMNOPQRSTUVWX"]
        for (var i = 0; i < words.length; i++) {
            var stats = drawAll(words[i], 1920, 1080)
            verify(stats.calls > 1000, "too few draw calls for " + words[i])
            compare(stats.bad, 0, "non-finite drawing values for " + JSON.stringify(words[i]))
        }
    }
    function test_small_and_portrait_screens() {
        compare(drawAll("Fedora 21:07", 800, 1280).bad, 0)
        compare(drawAll("Fedora 21:07", 1366, 768).bad, 0)
    }
    function test_long_words_are_scaled_into_the_original_width() {
        Scene.setWord("Bazzite")
        compare(Scene.wordScale, 1)
        compare(Scene.carveCell, 7)
        for (var i = 0; i < Scene.pixels.length; i++)
            compare(Scene.pixels[i].x, Math.round(Scene.pixels[i].x))
        Scene.setWord("CachyOS 13:42")
        fuzzyCompare(Scene.wordScale, 41 / 77, 1e-9)
        compare(Scene.carveCell, 7)
        // Outer edge = pixel centre plus half a (scaled) cell; the original word's edge is 20.5 columns.
        var edge = 0
        for (var j = 0; j < Scene.pixels.length; j++)
            edge = Math.max(edge, Math.abs(Scene.pixels[j].x) + Scene.wordScale / 2)
        verify(edge <= 20.5 + 1e-9, "word wider than the original 41 columns: " + edge)
    }
    function test_pixel_size_follows_the_scale() {
        Scene.setWord("CachyOS 13:42")
        var stats = { calls: 0, bad: 0 }
        var sizes = []
        var ctx = mockContext(stats)
        ctx.fillRect = function(x, y, w, h) { sizes.push(w) }
        Scene.draw(ctx, 1920, 1080, 3.0, 1, plates)
        function has(w) { return sizes.some(function(s) { return Math.abs(s - w) < 1e-6 }) }
        verify(has(10.8 * Scene.wordScale), "no title pixel drawn at the scaled size")
        verify(!has(10.8), "a title pixel was drawn at the unscaled size")
    }
    function test_set_word_replaces_the_previous_word() {
        Scene.setWord("ABCDEFGH")
        var first = Scene.pixels.length
        Scene.setWord("A")
        verify(Scene.pixels.length < first)
        compare(Scene.carvings.length, 1)
    }
}
