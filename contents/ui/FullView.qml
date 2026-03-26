import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras

import "graphs"
import "../code/GraphColors.js" as GraphColors
import "../code/Utils.js" as Utils

PlasmaExtras.Representation {
    id: fullView

    // --- Y-axis label column width ---
    // Must match QueryGraphFull.yAxisWidth. Change both together.
    readonly property int yAxisWidth: Math.round(Kirigami.Units.gridUnit * 2.5)

    // --- Window Width ---
    Layout.preferredWidth: Kirigami.Units.gridUnit * 30  // ≈ 540 px
    Layout.minimumWidth: Kirigami.Units.gridUnit * 30    // ≈ 540 px — stats view requires this
    Layout.maximumWidth: Kirigami.Units.gridUnit * 200 // ≈ 3600 px — allows horizontal resizing

    // --- Window Height ---
    // Graph view (single or both) and stats view have independent preferred/minimum heights.
    Layout.preferredHeight: fullView.showingStats ? Kirigami.Units.gridUnit * 18 : fullView.showingBoth ? Kirigami.Units.gridUnit * 12 : Kirigami.Units.gridUnit * 9
    Layout.minimumHeight: fullView.showingStats ? Kirigami.Units.gridUnit * 18 : fullView.showingBoth ? Kirigami.Units.gridUnit * 12 : Kirigami.Units.gridUnit * 9

    collapseMarginsHint: true

    property var rootItem

    //
    // Data from main.qml
    //
    property var queryBucketsFull: []
    property int bucketCount: queryBucketsFull ? queryBucketsFull.length : 0

    property var clientBucketsFull: []
    property int clientBucketCount: clientBucketsFull ? clientBucketsFull.length : 0

    property int barWidth: Kirigami.Units.smallSpacing
    property int barGap: Math.max(1, Math.round(Kirigami.Units.smallSpacing / 4))

    // Natural pixel width of the full graph content
    readonly property int contentNaturalWidth:
        yAxisWidth + bucketCount * (barWidth + barGap)

    // System stats for the title bar status row
    readonly property var sysInfo: rootItem ? rootItem.latestSystemInfo : null
    readonly property var cpuLoad: sysInfo && sysInfo.system && sysInfo.system.cpu &&
                                   sysInfo.system.cpu.load ? sysInfo.system.cpu.load.raw : null
    readonly property real memPercent: sysInfo && sysInfo.system && sysInfo.system.memory &&
                                       sysInfo.system.memory.ram ? (sysInfo.system.memory.ram["%used"] || 0) : 0
    readonly property int recentQPerMin: rootItem ? rootItem.recentQueriesPerMin : 0
    readonly property bool piholeBlocking: rootItem ? rootItem.piholeBlocking : true

    function formatLoad(load) { return Utils.formatLoad(load) }

    function buildQueryTooltipItems(buckets, idx) {
        if (!buckets || idx < 0 || idx >= buckets.length) return []
        var b = buckets[idx]
        var f = b.forwarded || 0, c = b.cached || 0, bl = b.blocked || 0, o = b.other || 0
        var total = f + c + bl + o
        if (total === 0) return [{ text: "No Data", color: "" }]
        return [
            { text: "Forwarded: " + f, color: GraphColors.queryColors.forwarded },
            { text: "Cached: " + c, color: GraphColors.queryColors.cached },
            { text: "Blocked: " + bl, color: GraphColors.queryColors.blocked },
            { text: "Other: " + o, color: GraphColors.queryColors.other },
            { text: "Total: " + total, color: "" }
        ]
    }

    function buildClientTooltipItems(buckets, idx) {
        if (!buckets || idx < 0 || idx >= buckets.length) return []
        var bucket = buckets[idx]
        var entries = []
        for (var id in bucket) { var c = bucket[id] || 0; if (c > 0) entries.push({ id: id, count: c }) }
        if (entries.length === 0) return [{ text: "No Data", color: "" }]
        entries.sort(function(a, b) { return b.count - a.count })
        var totals = {}
        for (var bi = 0; bi < buckets.length; bi++) {
            var bkt = buckets[bi]
            for (var cid in bkt) totals[cid] = (totals[cid] || 0) + (bkt[cid] || 0)
        }
        var sortedIds = Object.keys(totals).sort(function(a, b) { return totals[b] - totals[a] })
        var maxShow = 5
        var items = []
        for (var k = 0; k < Math.min(entries.length, maxShow); k++) {
            var clientIdx = sortedIds.indexOf(entries[k].id)
            items.push({ text: entries[k].id + ": " + entries[k].count,
                         color: GraphColors.colorForClient(entries[k].id, clientIdx) })
        }
        if (entries.length > maxShow)
            items.push({ text: "+ " + (entries.length - maxShow) + " more", color: "" })
        return items
    }

    // half-second system info refresh while a graph view is open.
    // StatsView has its own timer so exclude it here.
    Timer {
        interval: 500
        repeat: true
        running: fullView.visible && !fullView.showingStats
        onTriggered: if (fullView.rootItem) fullView.rootItem.refreshSystemInfo()
    }

    function openAdminConsole() {
        var dest = Utils.adminUrl(plasmoid.configuration.apiurl || "")
        if (dest) Qt.openUrlExternally(dest)
    }

    //
    // Public API for main.qml
    //
    function updateQueryBucketsFull(buckets) {
        queryBucketsFull = buckets
        queryGraph.requestPaint()
    }

    function updateClientBucketsFull(buckets) {
        clientBucketsFull = buckets
        clientGraph.requestPaint()
    }

    Connections {
        target: rootItem

        function onLatestQueryBucketsFullChanged() {
            if (rootItem.latestQueryBucketsFull &&
                rootItem.latestQueryBucketsFull.length > 0) {

                updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
            }
        }

        function onLatestClientBucketsFullChanged() {
            if (rootItem.latestClientBucketsFull &&
                rootItem.latestClientBucketsFull.length > 0) {

                updateClientBucketsFull(rootItem.latestClientBucketsFull)
            }
        }
    }

    onVisibleChanged: {
        if (visible && rootItem) {
            if (rootItem.latestQueryBucketsFull &&
                rootItem.latestQueryBucketsFull.length > 0) {

                updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
            }

            if (rootItem.latestClientBucketsFull &&
                rootItem.latestClientBucketsFull.length > 0) {

                updateClientBucketsFull(rootItem.latestClientBucketsFull)
            }
        }
    }

    Component.onCompleted: {
        if (rootItem) {
            if(rootItem.latestQueryBucketsFull && rootItem.latestQueryBucketsFull.length > 0) {
                updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
            }

            if(rootItem.latestClientBucketsFull && rootItem.latestClientBucketsFull.length > 0) {
                updateClientBucketsFull(rootItem.latestClientBucketsFull)
            }
        }
    }

    // Convenience: no error and a specific graph is active
    readonly property bool hasError: rootItem ? rootItem.lastError !== "" : false
    readonly property bool showingQuery: rootItem ? rootItem.activeGraph === "query"  : true
    readonly property bool showingClient: rootItem ? rootItem.activeGraph === "client" : false
    readonly property bool showingBoth: rootItem ? rootItem.activeGraph === "both"   : false
    readonly property bool showingStats: rootItem ? rootItem.activeGraph === "stats"  : false

    //
    // --- Query graph view ---
    //
    Item {
        id: queryView
        anchors.fill: parent
        visible: !fullView.hasError && fullView.showingQuery

        Item {
            id: queryTitleBar
            anchors.top:   parent.top
            anchors.left:  parent.left
            anchors.right: parent.right
            height: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing

            Text {
                id: queryTitleText
                anchors.verticalCenter: parent.verticalCenter
                text:           "Total queries"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.bold:      true
                color:          Kirigami.Theme.textColor
            }

            Row {
                anchors.left: queryTitleText.right
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Text {
                    text: fullView.recentQPerMin + " q/min"
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Load: " + fullView.formatLoad(fullView.cpuLoad)
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        Item {
            id: queryHScrollBar
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: Kirigami.Units.smallSpacing * 2
            visible: queryFlickable.contentWidth > queryFlickable.width

            Rectangle { anchors.fill: parent; radius: height/2; color: Kirigami.Theme.textColor; opacity: 0.15 }

            Rectangle {
                id: queryScrollHandle
                readonly property real contentMax: Math.max(1, queryFlickable.contentWidth - queryFlickable.width)
                x: (queryFlickable.contentX / contentMax) * (parent.width - width)
                width: Math.max(Kirigami.Units.gridUnit * 2,
                                (queryFlickable.width / Math.max(1, queryFlickable.contentWidth)) * parent.width)
                height: parent.height; radius: height/2
                color: Kirigami.Theme.textColor; opacity: queryScrollDrag.pressed ? 0.7 : 0.45
            }
            MouseArea {
                id: queryScrollDrag; anchors.fill: parent
                property real _sx: 0; property real _scx: 0
                onPressed: function(m) { _sx = m.x; _scx = queryFlickable.contentX }
                onPositionChanged: function(m) {
                    if (!pressed) return
                    var tw = parent.width - queryScrollHandle.width; if (tw <= 0) return
                    queryFlickable.contentX = Math.max(0, Math.min(queryScrollHandle.contentMax,
                        _scx + (m.x - _sx) / tw * queryScrollHandle.contentMax))
                }
            }
        }

        TimeAxis {
            id: timeAxis
            anchors.bottom: queryHScrollBar.top
            anchors.left:   parent.left
            anchors.right:  parent.right
            xOffset:     fullView.yAxisWidth - queryFlickable.contentX
            bucketCount: fullView.bucketCount
            barWidth:    fullView.barWidth
            barGap:      fullView.barGap
        }

        Flickable {
            id: queryFlickable
            anchors.top:       queryTitleBar.bottom
            anchors.topMargin: 6
            anchors.left:      parent.left
            anchors.right:     parent.right
            anchors.bottom:    timeAxis.top
            clip: true

            contentWidth: fullView.contentNaturalWidth
            contentHeight: queryFlickable.height
            flickableDirection: Flickable.HorizontalFlick

            Item {
                width:  queryFlickable.contentWidth
                height: queryFlickable.height

                QueryGraphFull {
                    id: queryGraph
                    anchors.fill: parent
                    yAxisWidth: fullView.yAxisWidth
                    queryBuckets: fullView.queryBucketsFull
                    barWidth: fullView.barWidth
                    barGap: fullView.barGap
                    scrollOffset: queryFlickable.contentX
                    viewportWidth: queryFlickable.width
                }
            }

        }

        MouseArea {
            anchors.fill: queryFlickable
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fullView.openAdminConsole()
            onWheel: function(wheel) {
                var delta = wheel.angleDelta.x !== 0 ? wheel.angleDelta.x : -wheel.angleDelta.y
                queryFlickable.contentX = Math.max(0,
                    Math.min(queryFlickable.contentWidth - queryFlickable.width,
                             queryFlickable.contentX - delta))
            }
            onPositionChanged: function(mouse) {
                var cx = mouse.x + queryFlickable.contentX
                if (cx < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                var idx = Math.floor((cx - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                var pos = mapToItem(fullView, mouse.x, mouse.y)
                graphTooltip.cursorX = pos.x
                graphTooltip.cursorY = pos.y
                graphTooltip.graphTooltipItems = fullView.buildQueryTooltipItems(fullView.queryBucketsFull, idx)
            }
            onExited: graphTooltip.graphTooltipItems = []
        }
    }

    //
    // --- Client graph view ---
    //
    Item {
        id: clientView
        anchors.fill: parent
        visible: !fullView.hasError && fullView.showingClient

        Item {
            id: clientTitleBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing

            Text {
                id: clientTitleText
                anchors.verticalCenter: parent.verticalCenter
                text: "Queries by client"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.bold: true
                color: Kirigami.Theme.textColor
            }

            Row {
                anchors.left: clientTitleText.right
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Text {
                    text: fullView.recentQPerMin + " q/min"
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Load: " + fullView.formatLoad(fullView.cpuLoad)
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        Item {
            id: clientHScrollBar
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: Kirigami.Units.smallSpacing * 2
            visible: clientFlickable.contentWidth > clientFlickable.width

            Rectangle { anchors.fill: parent; radius: height/2; color: Kirigami.Theme.textColor; opacity: 0.15 }

            Rectangle {
                id: clientScrollHandle
                readonly property real contentMax: Math.max(1, clientFlickable.contentWidth - clientFlickable.width)
                x: (clientFlickable.contentX / contentMax) * (parent.width - width)
                width: Math.max(Kirigami.Units.gridUnit * 2,
                                (clientFlickable.width / Math.max(1, clientFlickable.contentWidth)) * parent.width)
                height: parent.height; radius: height/2
                color: Kirigami.Theme.textColor; opacity: clientScrollDrag.pressed ? 0.7 : 0.45
            }
            MouseArea {
                id: clientScrollDrag; anchors.fill: parent
                property real _sx: 0; property real _scx: 0
                onPressed: function(m) { _sx = m.x; _scx = clientFlickable.contentX }
                onPositionChanged: function(m) {
                    if (!pressed) return
                    var tw = parent.width - clientScrollHandle.width; if (tw <= 0) return
                    clientFlickable.contentX = Math.max(0, Math.min(clientScrollHandle.contentMax,
                        _scx + (m.x - _sx) / tw * clientScrollHandle.contentMax))
                }
            }
        }

        TimeAxis {
            id: timeAxisClient
            anchors.bottom: clientHScrollBar.top
            anchors.left:   parent.left
            anchors.right:  parent.right
            xOffset:     fullView.yAxisWidth - clientFlickable.contentX
            bucketCount: fullView.clientBucketCount
            barWidth:    fullView.barWidth
            barGap:      fullView.barGap
        }

        Flickable {
            id: clientFlickable
            anchors.top:       clientTitleBar.bottom
            anchors.topMargin: 6
            anchors.left:      parent.left
            anchors.right:     parent.right
            anchors.bottom:    timeAxisClient.top
            clip: true

            contentWidth: fullView.contentNaturalWidth
            contentHeight: clientFlickable.height
            flickableDirection: Flickable.HorizontalFlick

            Item {
                width:  clientFlickable.contentWidth
                height: clientFlickable.height

                ClientGraphFull {
                    id: clientGraph
                    anchors.fill: parent
                    yAxisWidth: fullView.yAxisWidth
                    clientBuckets: fullView.clientBucketsFull
                    barWidth: fullView.barWidth
                    barGap: fullView.barGap
                    scrollOffset: clientFlickable.contentX
                    viewportWidth: clientFlickable.width
                }
            }

        }

        MouseArea {
            anchors.fill: clientFlickable
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fullView.openAdminConsole()
            onWheel: function(wheel) {
                var delta = wheel.angleDelta.x !== 0 ? wheel.angleDelta.x : -wheel.angleDelta.y
                clientFlickable.contentX = Math.max(0,
                    Math.min(clientFlickable.contentWidth - clientFlickable.width,
                             clientFlickable.contentX - delta))
            }
            onPositionChanged: function(mouse) {
                var cx = mouse.x + clientFlickable.contentX
                if (cx < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                var idx = Math.floor((cx - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                var pos = mapToItem(fullView, mouse.x, mouse.y)
                graphTooltip.cursorX = pos.x
                graphTooltip.cursorY = pos.y
                graphTooltip.graphTooltipItems = fullView.buildClientTooltipItems(fullView.clientBucketsFull, idx)
            }
            onExited: graphTooltip.graphTooltipItems = []
        }
    }

    //
    // --- Both graphs view (stacked: query on top, client on bottom) ---
    //
    // bothClientFlickable is non-interactive; its contentX is bound to
    // bothQueryFlickable so both halves always scroll together.
    //
    Item {
        id: bothView
        anchors.fill: parent
        visible: !fullView.hasError && fullView.showingBoth

        // Shared horizontal scrollbar at the very bottom
        Item {
            id: bothHScrollBar
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: Kirigami.Units.smallSpacing * 2
            visible: bothQueryFlickable.contentWidth > bothQueryFlickable.width

            Rectangle { anchors.fill: parent; radius: height/2; color: Kirigami.Theme.textColor; opacity: 0.15 }

            Rectangle {
                id: bothScrollHandle
                readonly property real contentMax: Math.max(1, bothQueryFlickable.contentWidth - bothQueryFlickable.width)
                x: (bothQueryFlickable.contentX / contentMax) * (parent.width - width)
                width: Math.max(Kirigami.Units.gridUnit * 2,
                                (bothQueryFlickable.width / Math.max(1, bothQueryFlickable.contentWidth)) * parent.width)
                height: parent.height; radius: height/2
                color: Kirigami.Theme.textColor; opacity: bothScrollDrag.pressed ? 0.7 : 0.45
            }
            MouseArea {
                id: bothScrollDrag; anchors.fill: parent
                property real _sx: 0; property real _scx: 0
                onPressed: function(m) { _sx = m.x; _scx = bothQueryFlickable.contentX }
                onPositionChanged: function(m) {
                    if (!pressed) return
                    var tw = parent.width - bothScrollHandle.width; if (tw <= 0) return
                    bothQueryFlickable.contentX = Math.max(0, Math.min(bothScrollHandle.contentMax,
                        _scx + (m.x - _sx) / tw * bothScrollHandle.contentMax))
                }
            }
        }

        // Shared time axis sits above the scrollbar
        TimeAxis {
            id: bothTimeAxis
            anchors.bottom: bothHScrollBar.top
            anchors.left: parent.left
            anchors.right: parent.right
            xOffset: fullView.yAxisWidth - bothQueryFlickable.contentX
            bucketCount: fullView.bucketCount
            barWidth: fullView.barWidth
            barGap: fullView.barGap
        }

        // Content area above time axis — split 50/50 between the two graphs
        Item {
            id: bothContent
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: bothTimeAxis.top

            // Top half: query graph
            Item {
                id: bothQuerySection
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.floor(parent.height / 2) - 1   // -1 for separator

                Item {
                    id: bothQueryTitleBar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing

                    Text {
                        id: bothQueryTitleText
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Total queries"
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize
                        font.bold: true
                        color: Kirigami.Theme.textColor
                    }

                    Row {
                        anchors.left: bothQueryTitleText.right
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Text {
                            text: fullView.recentQPerMin + " q/min"
                            color: Kirigami.Theme.textColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Load: " + fullView.formatLoad(fullView.cpuLoad)
                            color: Kirigami.Theme.textColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                            color: Kirigami.Theme.textColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                Flickable {
                    id: bothQueryFlickable
                    anchors.top: bothQueryTitleBar.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    clip: true

                    contentWidth: fullView.contentNaturalWidth
                    contentHeight: bothQueryFlickable.height
                    flickableDirection: Flickable.HorizontalFlick

                    Item {
                        width: bothQueryFlickable.contentWidth
                        height: bothQueryFlickable.height

                        QueryGraphFull {
                            id: bothQueryGraph
                            anchors.fill: parent
                            yAxisWidth: fullView.yAxisWidth
                            queryBuckets: fullView.queryBucketsFull
                            barWidth: fullView.barWidth
                            barGap: fullView.barGap
                            scrollOffset: bothQueryFlickable.contentX
                            viewportWidth: bothQueryFlickable.width
                        }
                    }

                }

                MouseArea {
                    anchors.fill: bothQueryFlickable
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: fullView.openAdminConsole()
                    onWheel: function(wheel) {
                        var delta = wheel.angleDelta.x !== 0 ? wheel.angleDelta.x : -wheel.angleDelta.y
                        bothQueryFlickable.contentX = Math.max(0,
                            Math.min(bothQueryFlickable.contentWidth - bothQueryFlickable.width,
                                     bothQueryFlickable.contentX - delta))
                    }
                    onPositionChanged: function(mouse) {
                        var cx = mouse.x + bothQueryFlickable.contentX
                        if (cx < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                        var idx = Math.floor((cx - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                        var pos = mapToItem(fullView, mouse.x, mouse.y)
                        graphTooltip.cursorX = pos.x
                        graphTooltip.cursorY = pos.y
                        graphTooltip.graphTooltipItems = fullView.buildQueryTooltipItems(fullView.queryBucketsFull, idx)
                    }
                    onExited: graphTooltip.graphTooltipItems = []
                }
            }

            // 2 px separator 
            Rectangle {
                id: bothSeparator
                anchors.top: bothQuerySection.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: Kirigami.Theme.separatorColor
            }

            // Bottom half: client graph
            Item {
                id: bothClientSection
                anchors.top: bothSeparator.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom

                Item {
                    id: bothClientTitleBar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing

                    Text {
                        id: bothClientTitleText
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Queries by client"
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize
                        font.bold: true
                        color: Kirigami.Theme.textColor
                    }

                    Row {
                        anchors.left: bothClientTitleText.right
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Text {
                            text: fullView.recentQPerMin + " q/min"
                            color: Kirigami.Theme.textColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Load: " + fullView.formatLoad(fullView.cpuLoad)
                            color: Kirigami.Theme.textColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                            color: Kirigami.Theme.textColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                Flickable {
                    id: bothClientFlickable
                    anchors.top: bothClientTitleBar.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    clip: true
                    interactive: false   // always driven by bothQueryFlickable via Binding

                    contentWidth: fullView.contentNaturalWidth
                    contentHeight: bothClientFlickable.height
                    flickableDirection: Flickable.HorizontalFlick

                    Item {
                        width: bothClientFlickable.contentWidth
                        height: bothClientFlickable.height

                        ClientGraphFull {
                            id: bothClientGraph
                            anchors.fill: parent
                            yAxisWidth: fullView.yAxisWidth
                            clientBuckets: fullView.clientBucketsFull
                            barWidth: fullView.barWidth
                            barGap: fullView.barGap
                            scrollOffset: bothQueryFlickable.contentX
                            viewportWidth: bothClientFlickable.width
                        }
                    }

                }

                MouseArea {
                    anchors.fill: bothClientFlickable
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: fullView.openAdminConsole()
                    onWheel: function(wheel) {
                        var delta = wheel.angleDelta.x !== 0 ? wheel.angleDelta.x : -wheel.angleDelta.y
                        bothQueryFlickable.contentX = Math.max(0,
                            Math.min(bothQueryFlickable.contentWidth - bothQueryFlickable.width,
                                     bothQueryFlickable.contentX - delta))
                    }
                    onPositionChanged: function(mouse) {
                        var cx = mouse.x + bothQueryFlickable.contentX
                        if (cx < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                        var idx = Math.floor((cx - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                        var pos = mapToItem(fullView, mouse.x, mouse.y)
                        graphTooltip.cursorX = pos.x
                        graphTooltip.cursorY = pos.y
                        graphTooltip.graphTooltipItems = fullView.buildClientTooltipItems(fullView.clientBucketsFull, idx)
                    }
                    onExited: graphTooltip.graphTooltipItems = []
                }
            }
        }

        // Client flickable always mirrors query scroll position
        Binding {
            target: bothClientFlickable
            property: "contentX"
            value: bothQueryFlickable.contentX
        }
    }

    //
    // --- Stats dashboard view ---
    //
    StatsView {
        anchors.fill: parent
        visible: !fullView.hasError && fullView.showingStats
        rootItem: fullView.rootItem
    }

    //
    // --- Blocking disabled overlay ---
    // Covers the graph area (z:5, below blockingToggle at z:10) when Pi-hole
    // blocking is off. Shows a countdown when a timed disable is in effect.
    //
    Rectangle {
        id: blockingDisabledOverlay
        anchors.fill: parent
        z: 5
        visible: !fullView.hasError && rootItem && !rootItem.piholeBlocking
        color: Qt.rgba(0, 0, 0, 0.8)

        property int countdownTick: 0

        property int secondsRemaining: {
            if (!rootItem || rootItem.blockingDisableSeconds <= 0) return -1
            var _tick = countdownTick   // forces re-evaluation on each Timer tick
            return Math.max(0, Math.round(
                rootItem.blockingDisableSeconds -
                (Date.now() / 1000 - rootItem.blockingDisabledAt)
            ))
        }

        property string countdownText: {
            if (secondsRemaining < 0) return ""
            var m = Math.floor(secondsRemaining / 60)
            var s = secondsRemaining % 60
            return "Re-enabling in " +
                   (m > 0 ? m + ":" + (s < 10 ? "0" : "") + s : s + "s")
        }

        Timer {
            interval: 1000
            repeat: true
            running: blockingDisabledOverlay.visible &&
                     rootItem && rootItem.blockingDisableSeconds > 0
            onTriggered: blockingDisabledOverlay.countdownTick++
        }

        Column {
            anchors.centerIn: parent
            spacing: 6

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Blocking Disabled"
                color: "white"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.bold: true
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: blockingDisabledOverlay.countdownText !== ""
                text: blockingDisabledOverlay.countdownText
                color: "#F44336"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
            }
        }
    }

    //
    // --- Pi-hole blocking toggle button ---
    //
    Rectangle {
        id: blockingToggle
        z: 10
        anchors.top:       parent.top
        anchors.right:     parent.right
        anchors.topMargin: fullView.showingStats ? 4 : 2
        height: Kirigami.Units.gridUnit - Kirigami.Units.smallSpacing
        width: blockingLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
        radius: height / 2
        visible: !fullView.hasError

        color: rootItem && rootItem.piholeBlocking ? "#4CAF50" : "#F44336"
        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
            id: blockingLabel
            anchors.centerIn: parent
            text: rootItem && rootItem.piholeBlocking ? "Blocking Enabled" : "Blocking Disabled"
            color: "white"
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (rootItem) rootItem.toggleBlocking()
        }
    }

    //
    // --- Setup required (first run, not yet configured) ---
    //
    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        visible: fullView.hasError && (rootItem ? rootItem.lastErrorDetail === "not_configured" : false)
        icon.name: "configure"
        text: i18n("Setup required")
        explanation: i18n("Right-click the widget and choose Configure to enter your Pi-hole API URL and password.")
    }

    //
    // --- Error state ---
    //
    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        visible: fullView.hasError && (rootItem ? rootItem.lastErrorDetail !== "not_configured" : false)
        icon.name: "network-disconnect"
        text: i18n("Unable to connect")
        explanation: rootItem ? rootItem.lastErrorDetail : ""
    }

    //
    // --- Graph hover tooltip ---
    // Custom overlay positioned in popup coordinate space to avoid Qt ToolTip
    // clipping bugs within Plasma popup windows.
    //
    // graphTooltipItems: array of { text: string, color: string }
    // An empty color string suppresses the swatch for that row (e.g. "Total").
    //
    Rectangle {
        id: graphTooltip
        z: 200
        visible: graphTooltipItems.length > 0

        property var graphTooltipItems: []
        property real cursorX: 0
        property real cursorY: 0

        width: tooltipColumn.implicitWidth + 16
        height: tooltipColumn.implicitHeight + 12

        // Appear above the cursor; fall back to below if too close to the top
        x: Math.min(Math.max(2, cursorX + 14), parent.width - width - 2)
        y: {
            var above = cursorY - height - 8
            return above >= 24
                ? above
                : Math.min(cursorY + 16, parent.height - height - 2)
        }

        color: Kirigami.Theme.tooltipBackgroundColor
        border.color: Kirigami.Theme.separatorColor
        border.width: 1
        radius: 4

        Column {
            id: tooltipColumn
            x: 8
            y: 6
            spacing: 3

            Repeater {
                model: graphTooltip.graphTooltipItems
                Row {
                    spacing: 5
                    Rectangle {
                        width: 4
                        height: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: modelData.color !== "" ? modelData.color : "transparent"
                    }
                    Text {
                        text: modelData.text
                        color: Kirigami.Theme.tooltipTextColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }
                }
            }
        }
    }
}
