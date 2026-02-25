import QtQuick 2.15
import QtQuick.Controls 2.15

Canvas {
    id: clientGraph

    antialiasing: true
    renderTarget: Canvas.Image

    //
    // --- Data ---
    // Each bucket is a flat map: { "192.168.x.x": queryCount, ... }
    //
    property var clientBuckets: []

    //
    // --- Appearance ---
    //
    property real barWidth: 4
    property real barGap: 1

    // --- Y-axis label column width ---
    // Increase if labels are clipped; decrease to give more room to bars.
    property real yAxisWidth: 42

    property real dpr: Screen.devicePixelRatio

    //
    // Palette + hash fallback so each client always maps to the same color.
    // Clients are sorted by total query count so the most active clients
    // always receive the most distinct palette entries.
    //
    readonly property var palette: [
        "#F44336", "#E91E63", "#9C27B0", "#673AB7",
        "#3F51B5", "#2196F3", "#03A9F4", "#00BCD4",
        "#009688", "#4CAF50", "#8BC34A", "#CDDC39",
        "#FFC107", "#FF9800", "#FF5722", "#795548"
    ]

    function hashColor(id) {
        let hash = 0
        for (let i = 0; i < id.length; i++)
            hash = (hash * 31 + id.charCodeAt(i)) & 0xffffffff

        const r = (hash >> 16) & 0xff
        const g = (hash >> 8)  & 0xff
        const b =  hash        & 0xff

        return "rgb(" + r + "," + g + "," + b + ")"
    }

    function colorForClient(id, index) {
        if (index < palette.length)
            return palette[index]
        return hashColor(id)
    }

    onClientBucketsChanged: requestPaint()
    onWidthChanged:         requestPaint()
    onHeightChanged:        requestPaint()

    //
    // --- Paint Routine ---
    //
    onPaint: {
        if (!clientBuckets || clientBuckets.length === 0)
            return

        var ctx = getContext("2d")
        clientGraph.canvasSize = Qt.size(width * dpr, height * dpr)

        ctx.reset()
        ctx.scale(dpr, dpr)
        ctx.clearRect(0, 0, width, height)

        //
        // Build a stable ordered list of all client IDs sorted by total
        // query count descending so the most active clients always receive
        // the same low-index palette color across repaints.
        //
        var totals = {}
        for (var j = 0; j < clientBuckets.length; j++) {
            var bj = clientBuckets[j]
            for (var cj in bj)
                totals[cj] = (totals[cj] || 0) + (bj[cj] || 0)
        }

        var clientIds = Object.keys(totals)
        clientIds.sort(function(a, b) { return totals[b] - totals[a] })

        if (clientIds.length === 0)
            return

        //
        // Compute max bucket total across all buckets for axis scaling.
        //
        var maxVal = 1
        for (var j = 0; j < clientBuckets.length; j++) {
            var bj = clientBuckets[j]
            var bt = 0
            for (var cj in bj) bt += bj[cj] || 0
            if (bt > maxVal) maxVal = bt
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

            var val = g * niceStep
            var label = val < 1000
                ? "" + val
                : Math.floor(val / 1000) + "," + ("000" + (val % 1000)).slice(-3)

            ctx.fillStyle = "rgba(255,255,255,0.55)"
            ctx.fillText(label, barX0 - 4, labelY)
        }

        //
        // --- Bars (left → right, oldest → newest) ---
        // Each bar is stacked with one segment per client, bottom to top.
        // Zero-count buckets get a 1px placeholder bar instead of nothing.
        //
        var x = barX0

        for (var i = 0; i < clientBuckets.length; i++) {
            var bucket = clientBuckets[i]

            var bucketTotal = 0
            for (var k = 0; k < clientIds.length; k++)
                bucketTotal += (bucket[clientIds[k]] || 0)

            if (bucketTotal === 0) {
                // 1px placeholder centered in the bar slot
                ctx.fillStyle = "rgba(255,255,255,0.2)"
                ctx.fillRect(x + Math.floor(barWidth / 2), 0, 1, height)
                x += (barWidth + barGap)
                continue
            }

            var totalH = (bucketTotal / axisMax) * height
            var y = height

            for (var k = 0; k < clientIds.length; k++) {
                var clientId = clientIds[k]
                var count    = bucket[clientId] || 0
                if (count === 0) continue

                var segH = (count / bucketTotal) * totalH
                ctx.fillStyle = colorForClient(clientId, k)
                ctx.fillRect(x, y - segH, barWidth, segH)
                y -= segH
            }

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

            if (!clientBuckets || idx < 0 || idx >= clientBuckets.length) {
                currentTooltip = ""
                return
            }

            var bucket = clientBuckets[idx]

            // Sort clients in this bucket by count descending
            var entries = []
            for (var id in bucket) {
                var c = bucket[id] || 0
                if (c > 0) entries.push({ id: id, count: c })
            }
            entries.sort(function(a, b) { return b.count - a.count })

            if (entries.length === 0) {
                currentTooltip = "No Data"
                return
            }

            var maxShow = 5
            var lines   = []
            for (var k = 0; k < Math.min(entries.length, maxShow); k++)
                lines.push(entries[k].id + ": " + entries[k].count)

            if (entries.length > maxShow)
                lines.push("+ " + (entries.length - maxShow) + " more")

            currentTooltip = lines.join("\n")
        }

        onExited: currentTooltip = ""
    }
}
