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

    property real maxValue: 1
    property real minScaleFactor: 0.15
    property real dpr: Screen.devicePixelRatio

    //
    // --- React to Data Changes ---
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

    Component.onCompleted: {
        console.log("[QueryGraph] Loaded, has queryBuckets:",
                    graph.hasOwnProperty("queryBuckets"))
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

        console.log("[QueryGraph] paint() buckets:", JSON.stringify(queryBuckets))
        console.log("[QueryGraph] paint() maxValue:", maxValue)
        console.log("[QueryGraph] paint() width/height:", width, height)

        graph.canvasSize = Qt.size(width * dpr, height * dpr)

        ctx.reset()
        ctx.scale(dpr, dpr)
        ctx.clearRect(0, 0, width, height)

        if (maxValue <= 0)
            return

        var x = width - barWidth

        for (var i = queryBuckets.length - 1; i >= 0; i--) {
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

            console.log("[QueryGraph] bar", i,
                        "f/c/b/o =", forwarded, cached, blocked, other,
                        "total =", total,
                        "totalH =", totalH)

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
