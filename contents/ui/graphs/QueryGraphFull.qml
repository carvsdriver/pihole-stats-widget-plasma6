import QtQuick 2.15
import org.kde.kirigami as Kirigami
import "../../code/GraphColors.js" as GraphColors

Canvas {
    id: queryGraph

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

    // --- Y-axis label column width ---
    // Increase if labels are clipped; decrease to give more room to bars.
    property real yAxisWidth: 42

    property real dpr: Screen.devicePixelRatio

    // Scroll position and viewport width from the parent Flickable.
    // When set, maxVal is computed only from the currently visible bars
    // so the Y axis rescales as the user scrolls.
    property real scrollOffset:  0
    property real viewportWidth: width

    onQueryBucketsChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onScrollOffsetChanged: requestPaint()
    onViewportWidthChanged: requestPaint()

    //
    // --- Paint Routine ---
    //
    onPaint: {
        if (!queryBuckets || queryBuckets.length === 0)
            return

        var ctx = getContext("2d")
        queryGraph.canvasSize = Qt.size(width * dpr, height * dpr)

        ctx.reset()
        ctx.scale(dpr, dpr)
        ctx.clearRect(0, 0, width, height)

        //
        // Compute raw max across the currently visible bars only, so the
        // Y axis rescales as the user scrolls.
        //
        var step = barWidth + barGap
        var firstVisible = Math.floor(Math.max(0, scrollOffset - yAxisWidth) / step)
        var lastVisible = Math.min(
            queryBuckets.length - 1,
            Math.floor((scrollOffset + viewportWidth - yAxisWidth) / step)
        )
        if (firstVisible > lastVisible) {
            firstVisible = 0
            lastVisible = queryBuckets.length - 1
        }

        var maxVal = 1
        for (var j = firstVisible; j <= lastVisible; j++) {
            var bj = queryBuckets[j]
            var tj = (bj.forwarded || 0) + (bj.cached || 0) +
                     (bj.blocked  || 0) + (bj.other  || 0)
            if (tj > maxVal) maxVal = tj
        }

        //
        // Round maxVal up to the nearest 100 for the axis ceiling.
        //
        var gridTicks = 4
        var axisMax = Math.max(100, Math.ceil(maxVal / 100) * 100)
        var niceStep = axisMax / gridTicks

        if (axisMax <= 0)
            return

        //
        // Bar area starts after the Y-axis label column.
        //
        var barX0 = yAxisWidth

        ctx.font = Kirigami.Theme.smallFont.pointSize + "pt sans-serif"
        ctx.textAlign = "right"
        ctx.textBaseline = "middle"

        for (var g = 0; g <= gridTicks; g++) {
            var gy = height - (g / gridTicks) * height

            var labelY = Math.min(Math.max(gy, 6), height - 6)

            ctx.strokeStyle = "rgba(255,255,255,0.12)"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(barX0, gy)
            ctx.lineTo(width,  gy)
            ctx.stroke()

            // Y-axis value label (right-aligned, just left of the bar area)
            var val = g * niceStep
            var label = val < 1000
                ? "" + val
                : Math.floor(val / 1000) + "," + ("000" + (val % 1000)).slice(-3)

            ctx.fillStyle = "rgba(255,255,255,0.55)"
            ctx.fillText(label, barX0 - 4, labelY)
        }

        //
        // --- Bars (left → right, oldest → newest) ---
        // Zero-count buckets get a 1px placeholder bar instead of nothing.
        //
        var x = barX0

        for (var i = 0; i < queryBuckets.length; i++) {
            var b = queryBuckets[i]

            var forwarded = b.forwarded || 0
            var cached    = b.cached    || 0
            var blocked   = b.blocked   || 0
            var other     = b.other     || 0
            var total = forwarded + cached + blocked + other

            if (total === 0) {
                ctx.fillStyle = "rgba(255,255,255,0.2)"
                ctx.fillRect(x, height - 2, barWidth, 2)
                x += (barWidth + barGap)
                continue
            }

            var totalH = (total / axisMax) * height
            var fH = (forwarded / total) * totalH
            var cH = (cached    / total) * totalH
            var bH = (blocked   / total) * totalH
            var oH = (other     / total) * totalH

            var y = height

            // other (grey)
            ctx.fillStyle = GraphColors.queryColors.other
            ctx.fillRect(x, y - oH, barWidth, oH)
            y -= oH

            // blocked (red)
            ctx.fillStyle = GraphColors.queryColors.blocked
            ctx.fillRect(x, y - bH, barWidth, bH)
            y -= bH

            // cached (blue)
            ctx.fillStyle = GraphColors.queryColors.cached
            ctx.fillRect(x, y - cH, barWidth, cH)
            y -= cH

            // forwarded (green)
            ctx.fillStyle = GraphColors.queryColors.forwarded
            ctx.fillRect(x, y - fH, barWidth, fH)

            x += (barWidth + barGap)
        }
    }

}