import QtQuick 2.15

Canvas {
    id: graph

    antialiasing: true
    renderTarget: Canvas.Image

    //
    // --- Modular Data Property ---
    //
    property var queryBuckets: []

    //
    // --- Graph Appearance ---
    //
    property real barWidth: 4
    property real barGap: 1

    property real dpr: Screen.devicePixelRatio

    onQueryBucketsChanged: requestPaint()
    onWidthChanged:        requestPaint()
    onHeightChanged:       requestPaint()

    //
    // --- Paint Routine ---
    //
    onPaint: {
        if (!queryBuckets || queryBuckets.length === 0)
            return

        var ctx = getContext("2d")
        graph.canvasSize = Qt.size(width * dpr, height * dpr)

        ctx.reset()
        ctx.scale(dpr, dpr)
        ctx.clearRect(0, 0, width, height)

        var maxVal = 1
        for (var j = 0; j < queryBuckets.length; j++) {
            var bj = queryBuckets[j]
            var tj = (bj.forwarded || 0) + (bj.cached || 0) +
                     (bj.blocked  || 0) + (bj.other  || 0)
            if (tj > maxVal) maxVal = tj
        }

        if (maxVal <= 0)
            return

        var x = width - barWidth

        for (var i = queryBuckets.length - 1; i >= 0; i--) {
            var b = queryBuckets[i]

            var forwarded = b.forwarded || 0
            var cached    = b.cached    || 0
            var blocked   = b.blocked   || 0
            var other     = b.other     || 0

            var total = forwarded + cached + blocked + other

            var totalH = (total / maxVal) * height

            var fH = total === 0 ? 0 : (forwarded / total) * totalH
            var cH = total === 0 ? 0 : (cached    / total) * totalH
            var bH = total === 0 ? 0 : (blocked   / total) * totalH
            var oH = total === 0 ? 0 : (other     / total) * totalH

            var y = height

            // other
            ctx.fillStyle = "#9E9E9E"
            ctx.fillRect(x, y - oH, barWidth, oH)
            y -= oH

            // blocked
            ctx.fillStyle = "#F44336"
            ctx.fillRect(x, y - bH, barWidth, bH)
            y -= bH

            // cached
            ctx.fillStyle = "#2196F3"
            ctx.fillRect(x, y - cH, barWidth, cH)
            y -= cH

            // forwarded
            ctx.fillStyle = "#4CAF50"
            ctx.fillRect(x, y - fH, barWidth, fH)
            y -= fH

            x -= (barWidth + barGap)
            if (x + barWidth < 0)
                break
        }
    }
}
