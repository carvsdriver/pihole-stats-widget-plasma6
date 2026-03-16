import QtQuick 2.15
import "../../code/GraphColors.js" as GraphColors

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

    //
    // --- Current-bar animation ---
    //
    property real animatedLastTotal: 0
    property int  _prevBucketCount: 0

    NumberAnimation {
        id: growAnim
        target: graph
        property: "animatedLastTotal"
        duration: 400
        easing.type: Easing.OutCubic
    }

    onQueryBucketsChanged: {
        if (!queryBuckets || queryBuckets.length === 0) {
            growAnim.stop()
            animatedLastTotal = 0
            _prevBucketCount = 0
            requestPaint()
            return
        }

        var last = queryBuckets[queryBuckets.length - 1]
        var newTotal = (last.forwarded || 0) + (last.cached || 0) +
                       (last.blocked  || 0) + (last.other  || 0)

        // New bar appeared — start the grow animation from zero
        if (queryBuckets.length !== _prevBucketCount)
            animatedLastTotal = 0

        _prevBucketCount = queryBuckets.length

        growAnim.stop()
        growAnim.from = animatedLastTotal
        growAnim.to = newTotal
        growAnim.start()

        requestPaint()
    }

    onAnimatedLastTotalChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    //
    // --- Paint Routine ---
    //
    onPaint: {
        var ctx = getContext("2d")
        graph.canvasSize = Qt.size(width * dpr, height * dpr)

        ctx.reset()
        ctx.scale(dpr, dpr)
        ctx.clearRect(0, 0, width, height)

        var step  = barWidth + barGap
        var slots = Math.floor(width / step)
        if (slots <= 0) return

        var lastIdx = queryBuckets ? queryBuckets.length - 1 : -1

        // Max over real data (not animated) so other bars stay stable during animation
        var maxVal = 1
        if (queryBuckets) {
            for (var j = 0; j < queryBuckets.length; j++) {
                var bj = queryBuckets[j]
                var tj = (bj.forwarded || 0) + (bj.cached || 0) +
                         (bj.blocked  || 0) + (bj.other  || 0)
                if (tj > maxVal) maxVal = tj
            }
        }

        var bw = barWidth

        //
        // Fixed-step rendering: bars are always exactly barWidth px wide
        // regardless of canvas width.
        // Slots beyond queryBuckets.length get a 1px placeholder bar.
        // Draw left → right (oldest to newest)
        for (var i = 0; i < slots; i++) {
            var x = i * step
            var b = (queryBuckets && i < queryBuckets.length) ? queryBuckets[i] : null

            var forwarded = b ? (b.forwarded || 0) : 0
            var cached    = b ? (b.cached    || 0) : 0
            var blocked   = b ? (b.blocked   || 0) : 0
            var other     = b ? (b.other     || 0) : 0
            var total = forwarded + cached + blocked + other

            if (i === lastIdx && total > 0) {
                var scale = animatedLastTotal / total
                forwarded *= scale
                cached *= scale
                blocked *= scale
                other *= scale
                total = animatedLastTotal
            }

            if (total === 0) {
                ctx.fillStyle = "rgba(255,255,255,0.2)"
                ctx.fillRect(x, height - 2, bw, 2)
                continue
            }

            var totalH = (total / maxVal) * height
            var fH = (forwarded / total) * totalH
            var cH = (cached    / total) * totalH
            var bH = (blocked   / total) * totalH
            var oH = (other     / total) * totalH

            var y = height

            // other (grey)
            ctx.fillStyle = GraphColors.queryColors.other
            ctx.fillRect(x, y - oH, bw, oH)
            y -= oH

            // blocked (red)
            ctx.fillStyle = GraphColors.queryColors.blocked
            ctx.fillRect(x, y - bH, bw, bH)
            y -= bH

            // cached (blue)
            ctx.fillStyle = GraphColors.queryColors.cached
            ctx.fillRect(x, y - cH, bw, cH)
            y -= cH

            // forwarded (green)
            ctx.fillStyle = GraphColors.queryColors.forwarded
            ctx.fillRect(x, y - fH, bw, fH)
        }
    }
}
