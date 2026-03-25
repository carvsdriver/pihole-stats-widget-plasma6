import QtQuick 2.15
import org.kde.kirigami as Kirigami

Rectangle {
    id: donutGraph

    property string cardTitle: ""
    property var items: []
    property int hoveredIndex: -1
    property real tooltipX: 0
    property real tooltipY: 0

    radius: 4
    color: Kirigami.Theme.alternateBackgroundColor
    clip: true

    Text {
        id: cardTitleText
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 6
        anchors.leftMargin: 8
        text: donutGraph.cardTitle
        color: Kirigami.Theme.textColor
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        font.bold: true
        opacity: 0.75
    }

    Row {
        anchors.top: cardTitleText.bottom
        anchors.topMargin: 4
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 6
        spacing: 8

        Canvas {
            id: donutCanvas
            width: Math.min(parent.height, parent.width * 0.45)
            height: parent.height
            anchors.verticalCenter: parent.verticalCenter
            antialiasing: true

            property var segments: donutGraph.items

            onSegmentsChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()

                if (!segments || segments.length === 0) return

                var total = 0
                for (var i = 0; i < segments.length; i++) total += segments[i].val
                if (total === 0) return

                var cx = width / 2
                var cy = height / 2
                var outerR = Math.min(cx, cy) - 1
                var innerR = outerR * 0.55
                var gapRad = 0.03

                var startAngle = -Math.PI / 2
                for (var s = 0; s < segments.length; s++) {
                    var sweep = (segments[s].val / total) * 2 * Math.PI - gapRad
                    if (sweep <= 0) continue

                    ctx.beginPath()
                    ctx.moveTo(cx + innerR * Math.cos(startAngle),
                               cy + innerR * Math.sin(startAngle))
                    ctx.arc(cx, cy, outerR, startAngle, startAngle + sweep)
                    ctx.arc(cx, cy, innerR, startAngle + sweep, startAngle, true)
                    ctx.closePath()
                    ctx.fillStyle = segments[s].color
                    ctx.fill()

                    startAngle += sweep + gapRad
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true

                onPositionChanged: mouse => {
                    var items = donutGraph.items
                    if (!items || items.length === 0) { donutGraph.hoveredIndex = -1; return }

                    var cx = donutCanvas.width / 2
                    var cy = donutCanvas.height / 2
                    var outerR = Math.min(cx, cy) - 1
                    var innerR = outerR * 0.55
                    var dx = mouse.x - cx
                    var dy = mouse.y - cy
                    var dist = Math.sqrt(dx * dx + dy * dy)

                    if (dist < innerR || dist > outerR) { donutGraph.hoveredIndex = -1; return }

                    var total = 0
                    for (var i = 0; i < items.length; i++) total += items[i].val
                    if (total === 0) { donutGraph.hoveredIndex = -1; return }

                    var angle = Math.atan2(dy, dx)
                    var gapRad = 0.03
                    var startA = -Math.PI / 2
                    donutGraph.hoveredIndex = -1
                    for (var s = 0; s < items.length; s++) {
                        var sweep = (items[s].val / total) * 2 * Math.PI - gapRad
                        if (sweep <= 0) { startA += sweep + gapRad; continue }
                        var endA = startA + sweep
                        var a = angle
                        while (a < startA) a += 2 * Math.PI
                        if (a <= endA) { donutGraph.hoveredIndex = s; break }
                        startA = endA + gapRad
                    }

                    var mapped = donutCanvas.mapToItem(donutGraph, mouse.x, mouse.y)
                    donutGraph.tooltipX = mapped.x
                    donutGraph.tooltipY = mapped.y
                }

                onExited: donutGraph.hoveredIndex = -1
            }
        }

        // Legend — one column up to 5 items, two columns beyond that
        Grid {
            id: legendGrid
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - donutCanvas.width - parent.spacing
            columns: donutGraph.items.length > 5 ? 2 : 1
            columnSpacing: 6
            rowSpacing: 3

            readonly property int cellW: columns === 2
                ? Math.floor((width - columnSpacing) / 2)
                : width

            Repeater {
                model: donutGraph.items.slice(0, 16)
                Row {
                    spacing: 4
                    width: legendGrid.cellW

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 2
                        color: modelData.color
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        width: parent.width - 8 - parent.spacing
                        text: modelData.label
                        color: Kirigami.Theme.textColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    // Hover tooltip
    Rectangle {
        visible: donutGraph.hoveredIndex >= 0 && donutGraph.hoveredIndex < donutGraph.items.length
        z: 10
        x: Math.min(Math.max(0, donutGraph.tooltipX - width / 2), donutGraph.width - width)
        y: donutGraph.tooltipY - height - 6 < 0
           ? donutGraph.tooltipY + 10
           : donutGraph.tooltipY - height - 6
        width: tooltipRow.implicitWidth + 12
        height: tooltipRow.implicitHeight + 8
        color: Kirigami.Theme.tooltipBackgroundColor
        border.color: Kirigami.Theme.separatorColor
        border.width: 1
        radius: 4

        readonly property var seg: (donutGraph.hoveredIndex >= 0 && donutGraph.hoveredIndex < donutGraph.items.length)
                                   ? donutGraph.items[donutGraph.hoveredIndex] : null
        readonly property real pct: {
            if (!seg) return 0
            var total = 0
            for (var i = 0; i < donutGraph.items.length; i++) total += donutGraph.items[i].val
            return total > 0 ? (seg.val / total * 100) : 0
        }

        Row {
            id: tooltipRow
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                width: 8
                height: 8
                radius: 2
                color: parent.parent.seg ? parent.parent.seg.color : "transparent"
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: parent.parent.seg
                      ? (parent.parent.seg.label + ": " + parent.parent.pct.toFixed(1) + "%")
                      : ""
                color: Kirigami.Theme.tooltipTextColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
