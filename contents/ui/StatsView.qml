import QtQuick 2.15
import QtQuick.Layouts 1.15
import "../code/GraphColors.js" as GraphColors

Item {
    id: statsView

    property var rootItem

    //
    // Convenience accessors into the data objects stored in main.qml.
    // All fields are guarded with null checks so the view renders "—"
    // gracefully before the first API response arrives.
    //
    readonly property var summary: rootItem ? rootItem.latestSummary : null
    readonly property var sysInfo: rootItem ? rootItem.latestSystemInfo : null
    readonly property bool blocking: rootItem ? rootItem.piholeBlocking : true

    readonly property int totalQueries: summary && summary.queries ? (summary.queries.total || 0) : 0
    readonly property int blockedQueries: summary && summary.queries ? (summary.queries.blocked || 0) : 0
    readonly property int forwardedQueries: summary && summary.queries ? (summary.queries.forwarded || 0) : 0
    readonly property int cachedQueries: summary && summary.queries ? (summary.queries.cached || 0) : 0
    readonly property int otherQueries: summary && summary.queries ? (summary.queries.other || 0) : 0
    readonly property real percentBlocked: summary && summary.queries ? (summary.queries.percent_blocked || 0) : 0
    readonly property int domainsOnList: summary && summary.gravity ? (summary.gravity.domains_being_blocked || 0) : 0
    readonly property int activeClients: summary && summary.clients ? (summary.clients.active || 0) : 0

    readonly property var cpuLoad: sysInfo && sysInfo.system && sysInfo.system.cpu &&
                                   sysInfo.system.cpu.load ? sysInfo.system.cpu.load.raw : null
    readonly property real memPercent: sysInfo && sysInfo.system && sysInfo.system.memory &&
                                       sysInfo.system.memory.ram ? (sysInfo.system.memory.ram["%used"] || 0) : 0

    readonly property int recentQPerMin: rootItem ? rootItem.recentQueriesPerMin : 0

    // Transforms /stats/query_types response into [{label, val, color}], sorted descending, zeros excluded.
    readonly property var queryTypeItems: {
        var raw = rootItem ? rootItem.latestQueryTypes : null
        if (!raw) return []
        var map = raw.types || {}
        var result = []
        for (var key in map) {
            var val = map[key] || 0
            if (val > 0) result.push({ label: key, val: val })
        }
        result.sort((a, b) => b.val - a.val)
        for (var j = 0; j < result.length; j++)
            result[j].color = GraphColors.donutPalette[j % GraphColors.donutPalette.length]
        return result
    }

    // Transforms /stats/upstreams response into [{label, val, color}], sorted descending, zeros excluded.
    readonly property var upstreamItems: {
        var raw = rootItem ? rootItem.latestUpstreams : null
        if (!raw) return []
        var list = raw.upstreams || []
        var result = []
        for (var i = 0; i < list.length; i++) {
            var count = list[i].count || 0
            if (count === 0) continue
            // name is "label|ip|port"; use label part as display name
            var nameParts = (list[i].name || "").split("|")
            var label = nameParts[0] || (list[i].ip || "?")
            if (list[i].port && list[i].port > 0) label += "#" + list[i].port
            result.push({ label: label, val: count })
        }
        result.sort((a, b) => b.val - a.val)
        for (var j = 0; j < result.length; j++)
            result[j].color = GraphColors.donutPalette[j % GraphColors.donutPalette.length]
        return result
    }

    // Top blocked domains from /stats/top_domains: top 3 entries + "Others" remainder.
    readonly property var topBlockedDomains: {
        var raw = rootItem ? rootItem.latestTopBlockedDomains : null
        if (!raw) return []
        // /stats/top_domains?blocked=true&count=4 returns { "domains": [...], "blocked_queries": N, ... }
        var list = raw.domains || []
        var result = []
        var topSum = 0
        for (var i = 0; i < list.length; i++) {
            var count = list[i].count || 0
            result.push({ label: list[i].domain || "?", val: count })
            topSum += count
        }
        var othersTotal = (raw.blocked_queries || 0) - topSum
        if (othersTotal > 0) result.push({ label: "Others", val: othersTotal })
        return result
    }

    function formatNum(n) {
        var s = Math.round(n).toString()
        return s.replace(/\B(?=(\d{3})+(?!\d))/g, ",")
    }

    function openAdminConsole() {
        let base = rootItem ? (rootItem.plasmoid.configuration.apiurl || "") : ""
        if (!base) return
        base = base.replace(/\/+$/, "")
            .replace(/\/admin\/api\.php$/, "")
            .replace(/\/admin\/api$/, "")
            .replace(/\/api\.php$/, "")
            .replace(/\/api$/, "")
        Qt.openUrlExternally(base + "/admin")
    }

    function formatLoad(load) {
        if (!load || load.length === 0) return "—"
        var parts = []
        for (var i = 0; i < Math.min(3, load.length); i++)
            parts.push(parseFloat(load[i]).toFixed(2))
        return parts.join(" / ")
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: statsView.openAdminConsole()
    }

    // Refreshes system info every second while this view is visible.
    // Stops automatically when the fullview popup closes.
    Timer {
        interval: 500
        repeat: true
        running: statsView.visible
        onTriggered: if (statsView.rootItem) statsView.rootItem.refreshSystemInfo()
    }

    //
    // --- Status bar ---
    //
    Rectangle {
        id: statusBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 24
        color: Qt.rgba(0, 0, 0, 0.28)
        radius: 3

        Row {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 14

            // Active / Disabled indicator
            Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    width: 7
                    height: 7
                    radius: 4
                    color: statsView.blocking ? "#4CAF50" : "#F44336"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: statsView.blocking ? "Active" : "Disabled"
                    color: "white"
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Queries per minute
            Text {
                text: statsView.recentQPerMin + " q/min"
                color: "white"
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
            }

            // CPU load average
            Text {
                text: "Load: " + statsView.formatLoad(statsView.cpuLoad)
                color: "white"
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
            }

            // Memory usage
            Text {
                text: statsView.sysInfo !== null
                      ? "Mem: " + statsView.memPercent.toFixed(1) + "%"
                      : "Mem: —"
                color: "white"
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    //
    // --- Layout: 2×2 stat cards + donut row ---
    //
    Column {
        anchors.top: statusBar.bottom
        anchors.topMargin: 4
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: 4

        //
        // Stat card area: tall top row + short bottom row
        //
        Column {
            width: parent.width
            height: Math.floor(parent.height - parent.spacing - donutRow.height)
            spacing: 4

            // Top row: Total Queries | Queries Blocked — fills remaining height
            Row {
                width: parent.width
                height: parent.height - parent.spacing - bottomRow.height
                spacing: 4

                readonly property int cardW: Math.floor((width - spacing) / 2)

                // Total Queries — teal
                Item {
                    width: parent.cardW
                    height: parent.height

                    Rectangle {
                        anchors.fill: parent
                        color: "#0891B2"
                        radius: 4

                        Item {
                            anchors.fill: parent
                            anchors.margins: 8

                            Column {
                                id: leftCol
                                width: parent.width * 0.52
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    text: "Total Queries"
                                    color: "white"
                                    font.bold: true
                                    font.pixelSize: 10
                                    opacity: 0.75
                                    width: parent.width
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: statsView.formatNum(statsView.totalQueries)
                                    color: "white"
                                    font.pixelSize: 22
                                    font.bold: true
                                    width: parent.width
                                    elide: Text.ElideRight
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 12
                                }
                                Text {
                                    text: statsView.activeClients > 0 ? statsView.activeClients + " active clients" : ""
                                    color: "white"
                                    font.bold: true
                                    font.pixelSize: 10
                                    opacity: 0.75
                                    visible: statsView.activeClients > 0
                                    width: parent.width
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                id: divider
                                width: 1
                                anchors.left: leftCol.right
                                anchors.leftMargin: 8
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                color: Qt.rgba(1, 1, 1, 0.25)
                            }

                            Rectangle {
                                anchors.left: divider.right
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: queryStatsCol.implicitHeight + 12
                                color: Qt.rgba(0, 0, 0, 0.8)
                                radius: 3

                                Column {
                                    id: queryStatsCol
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    spacing: 3

                                    Repeater {
                                        model: [
                                            { label: "Forwarded", val: statsView.forwardedQueries },
                                            { label: "Cached",    val: statsView.cachedQueries    },
                                            { label: "Blocked",   val: statsView.blockedQueries   },
                                            { label: "Other",     val: statsView.otherQueries     }
                                        ]
                                        Item {
                                            width: parent.width
                                            height: queryLabel.implicitHeight
                                            Text {
                                                id: queryLabel
                                                anchors.left: parent.left
                                                anchors.right: queryCount.left
                                                anchors.rightMargin: 3
                                                text: modelData.label + ":"
                                                color: "white"
                                                font.pixelSize: 10
                                                opacity: 0.75
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                id: queryCount
                                                anchors.right: parent.right
                                                text: statsView.formatNum(modelData.val)
                                                color: "white"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Queries Blocked — red
                Item {
                    width: parent.cardW
                    height: parent.height

                    Rectangle {
                        anchors.fill: parent
                        color: "#DC2626"
                        radius: 4

                        Item {
                            anchors.fill: parent
                            anchors.margins: 8

                            Column {
                                id: blockedLeftCol
                                width: parent.width * 0.38
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    text: "Queries Blocked"
                                    color: "white"
                                    font.bold: true
                                    font.pixelSize: 10
                                    opacity: 0.75
                                    width: parent.width
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: statsView.formatNum(statsView.blockedQueries)
                                    color: "white"
                                    font.pixelSize: 22
                                    font.bold: true
                                    width: parent.width
                                    elide: Text.ElideRight
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 12
                                }
                                Text {
                                    text: statsView.percentBlocked.toFixed(1) + "% blocked"
                                    color: "white"
                                    font.bold: true
                                    font.pixelSize: 10
                                    opacity: 0.75
                                    width: parent.width
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                id: blockedDivider
                                width: 1
                                anchors.left: blockedLeftCol.right
                                anchors.leftMargin: 8
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                color: Qt.rgba(1, 1, 1, 0.25)
                            }

                            Rectangle {
                                anchors.left: blockedDivider.right
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: domainStatsCol.implicitHeight + 12
                                color: Qt.rgba(0, 0, 0, 0.8)
                                radius: 3

                                Column {
                                    id: domainStatsCol
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    spacing: 3

                                    Repeater {
                                        model: statsView.topBlockedDomains
                                        Item {
                                            width: parent.width
                                            height: domainLabel.implicitHeight
                                            Text {
                                                id: domainLabel
                                                anchors.left: parent.left
                                                anchors.right: domainCount.left
                                                anchors.rightMargin: 3
                                                text: modelData.label
                                                color: "white"
                                                font.pixelSize: 10
                                                opacity: 0.75
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                id: domainCount
                                                anchors.right: parent.right
                                                text: statsView.formatNum(modelData.val)
                                                color: "white"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            } // end top row

            // Bottom row: small stat cards sized to content
            Row {
                id: bottomRow
                width: parent.width
                height: pctCard.implicitHeight
                spacing: 4

                readonly property int cardW: Math.floor((width - spacing) / 2)

                StatCard {
                    id: pctCard
                    width: parent.cardW
                    height: parent.height
                    cardColor: "#D97706"
                    title: "Percentage Blocked"
                    value: statsView.percentBlocked.toFixed(1) + "%"
                    subtitle: ""
                }

                StatCard {
                    width: parent.cardW
                    height: parent.height
                    cardColor: "#16A34A"
                    title: "Domains on Lists"
                    value: statsView.formatNum(statsView.domainsOnList)
                    subtitle: ""
                }
            } // end bottom row
        } // end stat card Column

        //
        // --- Donut chart row: Query Types + Upstream Servers ---
        //
        Row {
            id: donutRow
            width: parent.width
            height: 130
            spacing: 4

            // Reusable donut card component
            component DonutCard: Rectangle {
                id: card
                property string cardTitle: ""
                property var items: []
                property int hoveredIndex: -1
                property real tooltipX: 0
                property real tooltipY: 0
                radius: 4
                color: Qt.rgba(0, 0, 0, 0.28)
                clip: true

                Text {
                    id: cardTitleText
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 6
                    anchors.leftMargin: 8
                    text: card.cardTitle
                    color: "white"
                    font.pixelSize: 10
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

                    // Donut canvas
                    Canvas {
                        id: donutCanvas
                        width: Math.min(parent.height, parent.width * 0.45)
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter
                        antialiasing: true

                        property var segments: card.items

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
                            var gapRad = 0.03  // ~1.7° gap between slices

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
                                var items = card.items
                                if (!items || items.length === 0) { card.hoveredIndex = -1; return }

                                var cx = donutCanvas.width / 2
                                var cy = donutCanvas.height / 2
                                var outerR = Math.min(cx, cy) - 1
                                var innerR = outerR * 0.55
                                var dx = mouse.x - cx
                                var dy = mouse.y - cy
                                var dist = Math.sqrt(dx * dx + dy * dy)

                                if (dist < innerR || dist > outerR) { card.hoveredIndex = -1; return }

                                var total = 0
                                for (var i = 0; i < items.length; i++) total += items[i].val
                                if (total === 0) { card.hoveredIndex = -1; return }

                                var angle = Math.atan2(dy, dx)
                                var gapRad = 0.03
                                var startA = -Math.PI / 2
                                card.hoveredIndex = -1
                                for (var s = 0; s < items.length; s++) {
                                    var sweep = (items[s].val / total) * 2 * Math.PI - gapRad
                                    if (sweep <= 0) { startA += sweep + gapRad; continue }
                                    var endA = startA + sweep
                                    var a = angle
                                    while (a < startA) a += 2 * Math.PI
                                    if (a <= endA) { card.hoveredIndex = s; break }
                                    startA = endA + gapRad
                                }

                                var mapped = donutCanvas.mapToItem(card, mouse.x, mouse.y)
                                card.tooltipX = mapped.x
                                card.tooltipY = mapped.y
                            }

                            onExited: card.hoveredIndex = -1
                        }
                    }

                    // Legend — one column up to 5 items, two columns beyond that
                    Grid {
                        id: legendGrid
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - donutCanvas.width - parent.spacing
                        columns: card.items.length > 5 ? 2 : 1
                        columnSpacing: 6
                        rowSpacing: 3

                        readonly property int cellW: columns === 2
                            ? Math.floor((width - columnSpacing) / 2)
                            : width

                        Repeater {
                            model: card.items.slice(0, 16)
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
                                    color: "white"
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                }

                // Hover tooltip
                Rectangle {
                    visible: card.hoveredIndex >= 0 && card.hoveredIndex < card.items.length
                    z: 10
                    x: Math.min(Math.max(0, card.tooltipX - width / 2), card.width - width)
                    y: card.tooltipY - height - 6 < 0
                    ? card.tooltipY + 10
                    : card.tooltipY - height - 6
                    width: tooltipRow.implicitWidth + 12
                    height: tooltipRow.implicitHeight + 8
                    color: "#1a1a2e"
                    border.color: Qt.rgba(1, 1, 1, 0.15)
                    border.width: 1
                    radius: 4

                    readonly property var seg: (card.hoveredIndex >= 0 && card.hoveredIndex < card.items.length)
                                            ? card.items[card.hoveredIndex] : null
                    readonly property real pct: {
                        if (!seg) return 0
                        var total = 0
                        for (var i = 0; i < card.items.length; i++) total += card.items[i].val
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
                            color: "white"
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            DonutCard {
                width: Math.floor((parent.width - parent.spacing) / 2)
                height: parent.height
                cardTitle: "Query Types"
                items: statsView.queryTypeItems
            }

            DonutCard {
                width: Math.floor((parent.width - parent.spacing) / 2)
                height: parent.height
                cardTitle: "Upstream Servers"
                items: statsView.upstreamItems
            }
        } // end donut row
    } // end Column
}
