import QtQuick

// Canvas backend of UsageGraph: the lines of `host.curves` on a plain Canvas. Always
// available, so it is the last resort. The sample j of a line lies at the slot
// position j / host.sub; slot i is centred in the cell i of host.step pixels.
Canvas {
    id: root

    property var host: null

    function css(c) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a + ")";
    }

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        if (!host || host.scale.max <= 0) {
            return;
        }
        ctx.lineWidth = 2.5;
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        for (var i = 0; i < host.curves.length; i++) {
            var ys = host.curves[i].ys;
            if (ys.length === 0) {
                continue;
            }
            ctx.strokeStyle = css(host.curves[i].color);
            ctx.beginPath();
            for (var j = 0; j < ys.length; j++) {
                var x = (j / host.sub + 0.5) * host.step;
                var y = height - Math.max(0, Math.min(ys[j], host.scale.max)) / host.scale.max * height;
                if (j === 0) {
                    ctx.moveTo(x, y);
                } else {
                    ctx.lineTo(x, y);
                }
            }
            // A single slot is a dot, which the graph draws
            ctx.stroke();
        }
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    Connections {
        target: root.host
        function onCurvesChanged() {
            root.requestPaint();
        }
        function onScaleChanged() {
            root.requestPaint();
        }
        function onStepChanged() {
            root.requestPaint();
        }
    }

    Component.onCompleted: requestPaint()
}
