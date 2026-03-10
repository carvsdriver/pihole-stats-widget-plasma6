import QtQuick 2.15
import QtQuick.Layouts 1.15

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

    // Top blocked domains from /stats/top_domains: top 3 entries + "Others" remainder.
    readonly property var topBlockedDomains: {
        var raw = rootItem ? rootItem.latestTopBlockedDomains : null
        if (!raw) return []
        // /stats/top_domains?blocked=true&count=3 returns { "domains": [...], "blocked_queries": N, ... }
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
    // --- 2×2 stat card grid ---
    //
    Grid {
        anchors.top: statusBar.bottom
        anchors.topMargin: 4
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        columns: 2
        columnSpacing: 4
        rowSpacing: 4

        readonly property int cardW: Math.floor((width - columnSpacing) / 2)
        readonly property int cardH: Math.floor((height - rowSpacing) / 2)

        // Total Queries — teal (custom two-column layout)
        Item {
            width: parent.cardW
            height: parent.cardH

            Rectangle {
                anchors.fill: parent
                color: "#0891B2"
                radius: 4

                Item {
                    anchors.fill: parent
                    anchors.margins: 8

                    // Left: title + big number + subtitle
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

                    // Divider
                    Rectangle {
                        id: divider
                        width: 1
                        anchors.left: leftCol.right
                        anchors.leftMargin: 8
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        color: Qt.rgba(1, 1, 1, 0.25)
                    }

                    // Right: breakdown stats — stretches to fill remaining width
                    Rectangle {
                        anchors.left: divider.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        color: Qt.rgba(0, 0, 0, 0.8)
                        radius: 3

                        Column {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 3

                            Repeater {
                                model: [
                                    { label: "Forwarded", val: statsView.forwardedQueries },
                                    { label: "Cached", val: statsView.cachedQueries    },
                                    { label: "Blocked", val: statsView.blockedQueries   },
                                    { label: "Other", val: statsView.otherQueries     }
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

        // Queries Blocked — red (custom two-column layout with top clients)
        Item {
            width: parent.cardW
            height: parent.cardH

            Rectangle {
                anchors.fill: parent
                color: "#DC2626"
                radius: 4

                Item {
                    anchors.fill: parent
                    anchors.margins: 8

                    // Left: title + big number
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

                    // Divider
                    Rectangle {
                        id: blockedDivider
                        width: 1
                        anchors.left: blockedLeftCol.right
                        anchors.leftMargin: 8
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        color: Qt.rgba(1, 1, 1, 0.25)
                    }

                    // Right: top blocked domains — stretches to fill remaining width
                    Rectangle {
                        anchors.left: blockedDivider.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        color: Qt.rgba(0, 0, 0, 0.8)
                        radius: 3

                        Column {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.verticalCenter: parent.verticalCenter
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

        // Percentage Blocked — amber
        StatCard {
            width: parent.cardW
            height: parent.cardH
            cardColor: "#D97706"
            title: "Percentage Blocked"
            value: statsView.percentBlocked.toFixed(1) + "%"
            subtitle: ""
        }

        // Domains on Lists — green
        StatCard {
            width: parent.cardW
            height: parent.cardH
            cardColor: "#16A34A"
            title: "Domains on Lists"
            value: statsView.formatNum(statsView.domainsOnList)
            subtitle: ""
        }
    }
}
