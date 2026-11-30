import QtQuick

// Canvas backend of UsagePieChart: needs no chart module, so it is the last
// resort. `host` is the UsagePieChart that owns the geometry and the data.
Item {
    id: root

    property var host: null

    // Gap between neighbouring slices, in radians. None: the other backends
    // draw the slices edge to edge too.
    readonly property real gap: 0

    Connections {
        target: root.host
        function onValuesChanged() { canvas.requestPaint() }
        function onColorsChanged() { canvas.requestPaint() }
        function onOuterRadiusChanged() { canvas.requestPaint() }
        function onThicknessChanged() { canvas.requestPaint() }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (!root.host) {
                return
            }
            var values = root.host.values
            var colors = root.host.colors
            var thickness = root.host.thickness
            var mid = root.host.outerRadius - thickness / 2
            var cx = width / 2
            var cy = height / 2
            var start = -Math.PI / 2
            var gap = values.length > 1 ? root.gap : 0

            ctx.lineWidth = thickness
            for (var i = 0; i < values.length; i++) {
                var sweep = values[i] * 2 * Math.PI
                var a0 = start + gap / 2
                var a1 = start + sweep - gap / 2
                start += sweep
                if (a1 <= a0) {
                    continue
                }
                ctx.strokeStyle = colors[i]
                ctx.beginPath()
                ctx.arc(cx, cy, mid, a0, a1, false)
                ctx.stroke()
            }
        }
    }

    Component.onCompleted: canvas.requestPaint()
}
