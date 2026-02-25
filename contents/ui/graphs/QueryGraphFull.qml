import QtQuick 2.15
import QtQuick.Controls 2.15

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
        queryGraph.canvasSize = Qt.size(width * dpr, height * dpr)

        ctx.reset()
        ctx.scale(dpr, dpr)
        ctx.clearRect(0, 0, width, height)

        //
        // Compute raw max across all buckets.
        //
        var maxVal = 1
        for (var j = 0; j < queryBuckets.length; j++) {
            var bj = queryBuckets[j]
            var tj = (bj.forwarded || 0) + (bj.cached || 0) +
                     (bj.blocked  || 0) + (bj.other  || 0)
            if (tj > maxVal) maxVal = tj
        }

        //
        // Round maxVal up to a "nice" axis ceiling so grid lines land on
        // round numbers (e.g. 0 / 400 / 800 / 1,200 / 1,600).
        //
        var gridTicks = 4
        var rawStep   = maxVal / gridTicks
        var mag       = Math.pow(10,
                            Math.floor(Math.log(Math.max(rawStep, 1)) / Math.LN10))
        var niceStep  = Math.ceil(rawStep / mag) * mag
        var axisMax   = niceStep * gridTicks

        if (axisMax <= 0)
            return

        //
        // Bar area starts after the Y-axis label column.
        //
        var barX0 = yAxisWidth

        ctx.font         = "10px sans-serif"
        ctx.textAlign    = "right"
        ctx.textBaseline = "middle"

        for (var g = 0; g <= gridTicks; g++) {
            var gy = height - (g / gridTicks) * height

            var labelY = Math.min(Math.max(gy, 6), height - 6)

            ctx.strokeStyle = "rgba(255,255,255,0.12)"
            ctx.lineWidth   = 1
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
                // 1px placeholder centered in the bar slot
                ctx.fillStyle = "rgba(255,255,255,0.2)"
                ctx.fillRect(x + Math.floor(barWidth / 2), 0, 1, height)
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
            ctx.fillStyle = "#9E9E9E"
            ctx.fillRect(x, y - oH, barWidth, oH)
            y -= oH

            // blocked (red)
            ctx.fillStyle = "#F44336"
            ctx.fillRect(x, y - bH, barWidth, bH)
            y -= bH

            // cached (blue)
            ctx.fillStyle = "#2196F3"
            ctx.fillRect(x, y - cH, barWidth, cH)
            y -= cH

            // forwarded (green)
            ctx.fillStyle = "#4CAF50"
            ctx.fillRect(x, y - fH, barWidth, fH)

            x += (barWidth + barGap)
        }
    }

    //
    // --- Hover Tooltip ---
    //
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        property string currentTooltip: ""

        ToolTip.visible: containsMouse && currentTooltip !== ""
        ToolTip.delay:   300
        ToolTip.text:    currentTooltip

        onPositionChanged: function(mouse) {
            if (mouse.x < yAxisWidth) {
                currentTooltip = ""
                return
            }

            var step = barWidth + barGap
            var idx  = Math.floor((mouse.x - yAxisWidth) / step)

            if (!queryBuckets || idx < 0 || idx >= queryBuckets.length) {
                currentTooltip = ""
                return
            }

            var b         = queryBuckets[idx]
            var forwarded = b.forwarded || 0
            var cached    = b.cached    || 0
            var blocked   = b.blocked   || 0
            var other     = b.other     || 0
            var total     = forwarded + cached + blocked + other

            if (total === 0) {
                currentTooltip = "No Data"
                return
            }

            currentTooltip = "Forwarded: " + forwarded +
                             "\nCached: "   + cached    +
                             "\nBlocked: "  + blocked   +
                             "\nOther: "    + other     +
                             "\nTotal: "    + total
        }

        onExited: currentTooltip = ""
    }
}