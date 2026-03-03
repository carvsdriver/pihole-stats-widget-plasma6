import QtQuick 2.15

Canvas {
    id: graph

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
    property real barGap:   1

    property real dpr: Screen.devicePixelRatio

    // Full bucket dataset used only for computing client color rankings.
    // Defaults to clientBuckets so the graph works standalone, but should
    // be set to the full history so compact and full views share the same
    // palette assignment for each client.
    property var rankingBuckets: clientBuckets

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

    //
    // --- Current-bar animation ---
    //
    property real animatedLastTotal: 0
    property int _prevBucketCount: 0

    NumberAnimation {
        id: growAnim
        target: graph
        property: "animatedLastTotal"
        duration: 400
        easing.type: Easing.OutCubic
    }

    onClientBucketsChanged: {
        if (!clientBuckets || clientBuckets.length === 0) {
            growAnim.stop()
            animatedLastTotal = 0
            _prevBucketCount = 0
            requestPaint()
            return
        }

        var last = clientBuckets[clientBuckets.length - 1]
        var newTotal = 0
        for (var k in last) newTotal += (last[k] || 0)

        if (clientBuckets.length !== _prevBucketCount)
            animatedLastTotal = 0

        _prevBucketCount = clientBuckets.length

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

        var lastIdx = clientBuckets ? clientBuckets.length - 1 : -1

        //
        // Build a stable ordered list of all client IDs sorted by total
        // query count descending. This ensures the most active clients
        // always receive the same low-index palette color across repaints.
        // ... this is the 'maybe' part of assigning colors.
        //
        var totals = {}
        var rb = rankingBuckets || clientBuckets
        if (rb) {
            for (var j = 0; j < rb.length; j++) {
                var bj = rb[j]
                for (var cj in bj)
                    totals[cj] = (totals[cj] || 0) + (bj[cj] || 0)
            }
        }

        var clientIds = Object.keys(totals)
        clientIds.sort(function(a, b) { return totals[b] - totals[a] })

        //
        // Compute max bucket total from real data (not animated) so other bars
        // stay stable during the current-bar grow animation.
        //
        var maxVal = 1
        if (clientBuckets) {
            for (var j = 0; j < clientBuckets.length; j++) {
                var bj = clientBuckets[j]
                var bt = 0
                for (var cj in bj) bt += bj[cj] || 0
                if (bt > maxVal) maxVal = bt
            }
        }

        var bw = barWidth

        // Draw left → right (oldest to newest).
        // Slots beyond clientBuckets.length get a 1px placeholder bar.
        for (var i = 0; i < slots; i++) {
            var x = i * step
            var bucket = (clientBuckets && i < clientBuckets.length) ? clientBuckets[i] : null

            var bucketTotal = 0
            if (bucket) {
                for (var k = 0; k < clientIds.length; k++)
                    bucketTotal += (bucket[clientIds[k]] || 0)
            }

            var drawTotal = bucketTotal
            var scale = 1.0
            if (i === lastIdx && bucketTotal > 0) {
                scale = animatedLastTotal / bucketTotal
                drawTotal = animatedLastTotal
            }

            if (drawTotal === 0) {
                ctx.fillStyle = "rgba(255,255,255,0.2)"
                ctx.fillRect(x, height - 2, bw, 2)
                continue
            }

            var totalH = (drawTotal / maxVal) * height
            var y = height

            // Stack one segment per client, bottom to top
            for (var k = 0; k < clientIds.length; k++) {
                var clientId = clientIds[k]
                var count = (bucket[clientId] || 0) * scale
                if (count === 0) continue

                var segH = (count / drawTotal) * totalH

                ctx.fillStyle = colorForClient(clientId, k)
                ctx.fillRect(x, y - segH, bw, segH)
                y -= segH
            }
        }
    }
}
