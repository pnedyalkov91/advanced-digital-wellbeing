.pragma library

// Display helpers. Unit labels are passed in so the callers can localize them
// with i18nc() (i18n is not available inside a .pragma library).

// 7500 -> "2h 5m", 300 -> "5m", 42 -> "42s"
function formatDuration(secs, hourLabel, minuteLabel, secondLabel) {
    var total = Math.max(0, Math.floor(secs || 0))
    var h = Math.floor(total / 3600)
    var m = Math.floor((total % 3600) / 60)
    var s = total % 60
    if (h > 0) {
        return h + hourLabel + " " + m + minuteLabel
    }
    if (m > 0) {
        return m + minuteLabel
    }
    return s + secondLabel
}
