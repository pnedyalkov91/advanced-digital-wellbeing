import QtQuick

// A ring with an arc drawn clockwise from the top: `fraction` (0..1) of the
// circle. Used for a day in the Calendar.
Canvas {
    id: ring

    property real fraction: 0
    property color trackColor: "gray"
    property color arcColor: "blue"

    onFractionChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onArcColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    // The canvas takes CSS colour strings
    function css(c) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + ","
               + Math.round(c.b * 255) + "," + c.a + ")"
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        var size = Math.min(width, height)
        var line = Math.max(3, Math.round(size * 0.11))
        var radius = (size - line) / 2
        var cx = width / 2
        var cy = height / 2
        var top = -Math.PI / 2

        ctx.lineWidth = line
        ctx.lineCap = "round"
        ctx.strokeStyle = css(ring.trackColor)
        ctx.beginPath()
        ctx.arc(cx, cy, radius, 0, 2 * Math.PI, false)
        ctx.stroke()

        if (ring.fraction > 0) {
            ctx.strokeStyle = css(ring.arcColor)
            ctx.beginPath()
            ctx.arc(cx, cy, radius, top, top + 2 * Math.PI * Math.min(1, ring.fraction), false)
            ctx.stroke()
        }
    }

    Component.onCompleted: requestPaint()
}
