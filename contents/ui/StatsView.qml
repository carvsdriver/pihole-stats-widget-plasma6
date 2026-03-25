import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import "../code/GraphColors.js" as GraphColors
import "../code/Utils.js" as Utils
import "graphs"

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

    function formatNum(n) { return Utils.formatNum(n) }
    function formatLoad(load) { return Utils.formatLoad(load) }
    function openAdminConsole() {
        var url = rootItem ? (rootItem.plasmoid.configuration.apiurl || "") : ""
        var dest = Utils.adminUrl(url)
        if (dest) Qt.openUrlExternally(dest)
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
        height: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing
        color: Kirigami.Theme.alternateBackgroundColor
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
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Queries per minute
            Text {
                text: statsView.recentQPerMin + " q/min"
                color: Kirigami.Theme.textColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                anchors.verticalCenter: parent.verticalCenter
            }

            // CPU load average
            Text {
                text: "Load: " + statsView.formatLoad(statsView.cpuLoad)
                color: Kirigami.Theme.textColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                anchors.verticalCenter: parent.verticalCenter
            }

            // Memory usage
            Text {
                text: statsView.sysInfo !== null
                      ? "Mem: " + statsView.memPercent.toFixed(1) + "%"
                      : "Mem: —"
                color: Kirigami.Theme.textColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: 0.75
                                    width: parent.width
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: statsView.formatNum(statsView.totalQueries)
                                    color: "white"
                                    font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 2)
                                    font.bold: true
                                    width: parent.width
                                    elide: Text.ElideRight
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPointSize: Kirigami.Theme.defaultFont.pointSize
                                }
                                Text {
                                    text: statsView.activeClients > 0 ? statsView.activeClients + " active clients" : ""
                                    color: "white"
                                    font.bold: true
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                opacity: 0.75
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                id: queryCount
                                                anchors.right: parent.right
                                                text: statsView.formatNum(modelData.val)
                                                color: "white"
                                                font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: 0.75
                                    width: parent.width
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: statsView.formatNum(statsView.blockedQueries)
                                    color: "white"
                                    font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 2)
                                    font.bold: true
                                    width: parent.width
                                    elide: Text.ElideRight
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPointSize: Kirigami.Theme.defaultFont.pointSize
                                }
                                Text {
                                    text: statsView.percentBlocked.toFixed(1) + "% blocked"
                                    color: "white"
                                    font.bold: true
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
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
                                            id: domainRow
                                            width: parent.width
                                            height: domainLabel.implicitHeight

                                            Text {
                                                id: domainLabel
                                                anchors.left: parent.left
                                                anchors.right: domainCount.left
                                                anchors.rightMargin: 3
                                                text: modelData.label
                                                color: "white"
                                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                opacity: 0.75
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                id: domainCount
                                                anchors.right: parent.right
                                                text: statsView.formatNum(modelData.val)
                                                color: "white"
                                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onEntered: {
                                                    domainTooltip.tooltipText = modelData.label + "\n" + statsView.formatNum(modelData.val) + " blocked"
                                                    var pos = domainRow.mapToItem(statsView, 0, domainRow.height + 2)
                                                    domainTooltip.x = Math.min(pos.x, statsView.width - domainTooltip.width - 4)
                                                    domainTooltip.y = pos.y
                                                    domainTooltip.visible = true
                                                }
                                                onExited: domainTooltip.visible = false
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
            height: Kirigami.Units.gridUnit * 7
            spacing: 4

            DonutGraph {
                width: Math.floor((parent.width - parent.spacing) / 2)
                height: parent.height
                cardTitle: "Query Types"
                items: statsView.queryTypeItems
            }

            DonutGraph {
                width: Math.floor((parent.width - parent.spacing) / 2)
                height: parent.height
                cardTitle: "Upstream Servers"
                items: statsView.upstreamItems
            }
        } // end donut row
    } // end Column

    // Domain tooltip — floats above all content
    Rectangle {
        id: domainTooltip
        visible: false
        z: 100
        property string tooltipText: ""
        width: ttLabel.implicitWidth + 16
        height: ttLabel.implicitHeight + 10
        color: Kirigami.Theme.tooltipBackgroundColor
        border.color: Kirigami.Theme.separatorColor
        border.width: 1
        radius: 4

        Text {
            id: ttLabel
            anchors.centerIn: parent
            text: domainTooltip.tooltipText
            color: Kirigami.Theme.tooltipTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }
}
