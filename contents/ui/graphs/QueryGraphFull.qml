import QtQuick 2.15

Canvas {
    id: graph

    antialiasing: true
    renderTarget: Canvas.Image

    //
    // --- Data ---
    //
    property var queryBuckets: []

    //
    // --- Appearance ---
    //
    property real barWidth: 4
    property real barGap: 1

    property real maxValue: 1
    property real minScaleFactor: 0.15
    property real dpr: Screen.devicePixelRatio

    //
    // --- Recompute maxValue when data changes ---
    //
    onQueryBucketsChanged: {
        if (!queryBuckets || queryBuckets.length === 0) {
            maxValue = 1
            requestPaint()
            return
        }

        var maxTotal = 1
        for (var i = 0; i < queryBuckets.length; i++) {
            var b = queryBuckets[i]
            var total = (b.forwarded || 0) +
                        (b.cached || 0) +
                        (b.blocked || 0) +
                        (b.other || 0)
            if (total > maxTotal)
                maxTotal = total
        }

        maxValue = maxTotal
        requestPaint()
    }

    onMaxValueChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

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

        if (maxValue <= 0)
            return

        //
        // FullView draws left → right
        //
        var x = 0

        for (var i = 0; i < queryBuckets.length; i++) {
            var b = queryBuckets[i]

            var forwarded = b.forwarded || 0
            var cached    = b.cached    || 0
            var blocked   = b.blocked   || 0
            var other     = b.other     || 0

            var total = forwarded + cached + blocked + other

            var totalH = (total === 0)
                ? 2
                : Math.max((total / maxValue) * height, height * minScaleFactor)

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

            x += (barWidth + barGap)
        }
    }
}