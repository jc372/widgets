// Contract tests for wallpapers/pixel-voyage/contents/ui/WordSource.js.
import QtQuick
import QtTest
import "../../wallpapers/pixel-voyage/contents/ui/WordSource.js" as Source

TestCase {
    name: "WordSource"
    readonly property var when: new Date(2026, 10, 30, 13, 42, 7)

    function test_clean_os_name() {
        compare(Source.cleanOsName("CachyOS Linux"), "CachyOS")
        compare(Source.cleanOsName("Arch Linux"), "Arch")
        compare(Source.cleanOsName("Debian GNU/Linux"), "Debian")
        compare(Source.cleanOsName("Fedora Linux"), "Fedora")
        compare(Source.cleanOsName("openSUSE Tumbleweed"), "openSUSE Tumbleweed")
        compare(Source.cleanOsName("  Ubuntu  "), "Ubuntu")
        compare(Source.cleanOsName("Linux"), "Linux")
        compare(Source.cleanOsName("GNU/Linux"), "Linux")
        compare(Source.cleanOsName(""), "Linux")
        compare(Source.cleanOsName(undefined), "Linux")
        compare(Source.cleanOsName(null), "Linux")
    }
    function test_custom_word_wins() {
        compare(Source.wordFor("Hello", "Fedora Linux", when, "HH:mm"), "Hello")
        compare(Source.wordFor("  Hello there  ", "Fedora Linux", when, "HH:mm"), "Hello there")
    }
    function test_empty_word_shows_os_and_time() {
        compare(Source.wordFor("", "CachyOS Linux", when, "HH:mm"), "CachyOS 13:42")
        compare(Source.wordFor("   ", "Debian GNU/Linux", when, "h:mm AP"), "Debian 1:42 PM")
        compare(Source.wordFor(undefined, undefined, when, "HH:mm"), "Linux 13:42")
    }
    function test_bad_time_format_falls_back_to_24_hour() {
        compare(Source.wordFor("", "Arch Linux", when, ""), "Arch 13:42")
        compare(Source.wordFor("", "Arch Linux", when, undefined), "Arch 13:42")
    }
}
