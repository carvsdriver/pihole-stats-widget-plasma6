import QtQuick 2.15
import org.kde.kirigami as Kirigami

Item {
    id: axis

    //
    // Inputs from FullView
    //
    property int  bucketCount: 0
    property real barWidth:    4
    property real barGap:      1

    // make sure hour labels stay aligned with bars by giving them the same xOffset
    property real xOffset: 0

    //
    // Pi-hole uses 10-minute buckets → 6 buckets per hour
    //
    readonly property int bucketsPerHour: 6

    height: Kirigami.Units.gridUnit

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.Image
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            ctx.fillStyle = "rgba(255,255,255,0.55)"
            ctx.font = Kirigami.Theme.smallFont.pointSize + "pt sans-serif"
            ctx.textBaseline = "middle"

            if (bucketCount <= 0)
                return

            var bucketPixel = barWidth + barGap

            //
            // Compute the clock hour for bucket 0 (oldest bucket).
            // Each bucket is 10 minutes. bucketCount buckets ago from now
            // is the start of the history window.
            //
            var now       = new Date()
            var startMs   = now.getTime() - (bucketCount * 10 * 60 * 1000)
            var startDate = new Date(startMs)
            var startHour = startDate.getHours()

            //
            // Draw hour labels every even hour, offset by xOffset so they
            // sit under the correct bars (not under the Y-axis column).
            //
            var totalHours = Math.floor(bucketCount / bucketsPerHour)

            for (var h = 0; h <= totalHours; h++) {
                var x = xOffset + h * bucketsPerHour * bucketPixel

                // Keep labels inside the visible area
                if (x < 0 || x > width)
                    continue

                var clockHour = (startHour + h) % 24

                if (clockHour % 2 !== 0)
                    continue

                var label = (clockHour < 10 ? "0" + clockHour : "" + clockHour) + ":00"
                ctx.fillText(label, x, height / 2)
            }
        }

        onWidthChanged:  requestPaint()
        onHeightChanged: requestPaint()
    }

    onBucketCountChanged: canvas.requestPaint()
    onXOffsetChanged:     canvas.requestPaint()
}