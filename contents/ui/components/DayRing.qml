import QtQuick

// The hero's donut in small: a ring split into slices, clockwise from 12 o'clock,
// with the same proportions as UsagePieChart (thickness is a share of the radius).
// It is drawn on a Canvas because a calendar shows dozens of them, too many for
// UsagePieChart's chart backends.
//
//   spec:         the slices as JSON, [[fraction, colour]] where colour is a CSS
//                 colour or "other" (the merged slice, drawn in otherColor).
//                 A string, so that setting the same slices again changes nothing.
//   trackColor:   the empty ring, drawn while there are no slices
Canvas {
    id: ring

    property string spec: "[]"
    property color trackColor: "gray"
    property color otherColor: "gray"
    property real thicknessRatio: 0.34

    onSpecChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onOtherColorChanged: requestPaint()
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

        var slices = []
        try {
            slices = JSON.parse(ring.spec)
        } catch (e) {
            slices = []
        }

        var outer = Math.max(0, Math.min(width, height) / 2 - 1)
        var thickness = outer * ring.thicknessRatio
        var mid = outer - thickness / 2
        var cx = width / 2
        var cy = height / 2

        ctx.lineWidth = thickness
        ctx.lineCap = "butt"

        if (slices.length === 0) {
            ctx.strokeStyle = css(ring.trackColor)
            ctx.beginPath()
            ctx.arc(cx, cy, mid, 0, 2 * Math.PI, false)
            ctx.stroke()
            return
        }

        var start = -Math.PI / 2
        for (var i = 0; i < slices.length; i++) {
            var sweep = slices[i][0] * 2 * Math.PI
            if (sweep <= 0) {
                continue
            }
            ctx.strokeStyle = slices[i][1] === "other" ? css(ring.otherColor) : slices[i][1]
            ctx.beginPath()
            ctx.arc(cx, cy, mid, start, start + sweep, false)
            ctx.stroke()
            start += sweep
        }
    }

    Component.onCompleted: requestPaint()
}
