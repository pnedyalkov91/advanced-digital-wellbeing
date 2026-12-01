import QtQml

// Writes a number of seconds in words: "2 days 3 hours", "1 hour 45 minutes",
// "8 minutes" or "42 seconds". Every unit is a plural-aware, translatable string.
// Seconds are only shown below a minute, minutes are left out from a day on.
// Use one instance and call text(secs).
QtObject {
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
