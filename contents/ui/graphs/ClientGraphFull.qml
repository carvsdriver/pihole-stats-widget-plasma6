import QtQuick 2.15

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

    // Scroll position and viewport width from the parent Flickable.
    // When set, maxVal is computed only from the currently visible bars
    // so the Y axis rescales as the user scrolls.
    property real scrollOffset:  0
    property real viewportWidth: width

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
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onScrollOffsetChanged: requestPaint()
    onViewportWidthChanged: requestPaint()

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
        // Compute max bucket total across the currently visible bars only,
        // so the Y axis rescales as the user scrolls.
        //
        var step = barWidth + barGap
        var firstVisible = Math.floor(Math.max(0, scrollOffset - yAxisWidth) / step)
        var lastVisible = Math.min(
            clientBuckets.length - 1,
            Math.floor((scrollOffset + viewportWidth - yAxisWidth) / step)
        )
        if (firstVisible > lastVisible) {
            firstVisible = 0
            lastVisible = clientBuckets.length - 1
        }

        var maxVal = 1
        for (var j = firstVisible; j <= lastVisible; j++) {
            var bj = clientBuckets[j]
            var bt = 0
            for (var cj in bj) bt += bj[cj] || 0
            if (bt > maxVal) maxVal = bt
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
                ctx.fillStyle = "rgba(255,255,255,0.2)"
                ctx.fillRect(x, height - 2, barWidth, 2)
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

}
