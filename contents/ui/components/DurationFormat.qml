import QtQml
import "../js/looks.js" as Looks
import "../look"

// Writes a number of seconds in words: "2 days 3 hours", "1 hour 45 minutes",
// "8 minutes" or "42 seconds". Every unit is a plural-aware, translatable string.
// Seconds are only shown below a minute, minutes are left out from a day on.
// Use one instance and call text(secs).
//
// In words is the default; Appearance > Misc can choose "2h 5m" or "2:05:09" for the
// whole widget. A user of this can ask for one of them whatever the setting says
// with `style` ("words", "short" or "clock"; empty follows the setting).
QtObject {
    property string style: ""

    readonly property string effectiveStyle: style !== "" ? style : Look.durationStyle


    function days(n) {
        return i18np("%1 day", "%1 days", n)
    }

    function hours(n) {
        return i18np("%1 hour", "%1 hours", n)
    }

    function minutes(n) {
        return i18np("%1 minute", "%1 minutes", n)
    }

    function seconds(n) {
        return i18np("%1 second", "%1 seconds", n)
    }

    function text(secs) {
        if (effectiveStyle === "clock") {
            return Looks.clockDuration(secs)
        }
        if (effectiveStyle === "short") {
            return Looks.shortDuration(secs,
                i18nc("Hours, abbreviated, as in 2h 5m", "h"),
                i18nc("Minutes, abbreviated, as in 2h 5m", "m"),
                i18nc("Seconds, abbreviated, as in 42s", "s"))
        }
        var total = Math.max(0, Math.floor(secs || 0))
        var d = Math.floor(total / 86400)
        var h = Math.floor((total % 86400) / 3600)
        var m = Math.floor((total % 3600) / 60)
        var s = total % 60
        if (d > 0) {
            return h > 0 ? days(d) + " " + hours(h) : days(d)
        }
        if (h > 0) {
            return m > 0 ? hours(h) + " " + minutes(m) : hours(h)
        }
        if (m > 0) {
            return minutes(m)
        }
        return seconds(s)
    }
}
