import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras

import "graphs"
import "../code/ClientColors.js" as ClientColors

PlasmaExtras.Representation {
    id: fullView

    // --- Y-axis label column width ---
    // Must match QueryGraphFull.yAxisWidth. Change both together.
    property int yAxisWidth: 42

    // --- Window Width ---
    Layout.preferredWidth: Kirigami.Units.gridUnit * 30  // ≈ 540 px
    Layout.minimumWidth: Kirigami.Units.gridUnit * 10
    Layout.maximumWidth: Kirigami.Units.gridUnit * 200 // ≈ 3600 px — allows horizontal resizing

    // --- Window Height ---
    Layout.preferredHeight: fullView.showingBoth ? 320 : fullView.showingStats ? 210 : 160
    Layout.minimumHeight: fullView.showingBoth ? 200 : fullView.showingStats ? 150 : 104

    collapseMarginsHint: true

    property var rootItem

    //
    // Data from main.qml
    //
    property var queryBucketsFull: []
    property int bucketCount: queryBucketsFull ? queryBucketsFull.length : 0

    property var clientBucketsFull: []
    property int clientBucketCount: clientBucketsFull ? clientBucketsFull.length : 0

    property int barWidth: 4
    property int barGap: 1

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

    function formatLoad(load) {
        if (!load || load.length === 0) return "—"
        var parts = []
        for (var i = 0; i < Math.min(3, load.length); i++)
            parts.push(parseFloat(load[i]).toFixed(2))
        return parts.join(" / ")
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
        let base = plasmoid.configuration.apiurl || ""
        if (!base) return
        base = base.replace(/\/+$/, "")
            .replace(/\/admin\/api\.php$/, "")
            .replace(/\/admin\/api$/, "")
            .replace(/\/api\.php$/, "")
            .replace(/\/api$/, "")
        Qt.openUrlExternally(base + "/admin")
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
            height: 20

            Text {
                id: queryTitleText
                anchors.verticalCenter: parent.verticalCenter
                text:           "Total queries"
                font.pixelSize: 14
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
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Load: " + (fullView.cpuLoad && fullView.cpuLoad.length > 0 ? parseFloat(fullView.cpuLoad[0]).toFixed(2) : "—")
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        ScrollBar {
            id: queryHScrollBar
            anchors.bottom: parent.bottom
            anchors.left:   parent.left
            anchors.right:  parent.right
            orientation:    Qt.Horizontal
            policy:         ScrollBar.AsNeeded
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

            ScrollBar.horizontal: queryHScrollBar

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

            onPositionChanged: function(mouse) {
                var contentMouseX = mouse.x + queryFlickable.contentX
                if (contentMouseX < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                var idx = Math.floor((contentMouseX - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                var buckets = fullView.queryBucketsFull
                if (!buckets || idx < 0 || idx >= buckets.length) { graphTooltip.graphTooltipItems = []; return }
                var b = buckets[idx]
                var forwarded = b.forwarded || 0
                var cached    = b.cached    || 0
                var blocked   = b.blocked   || 0
                var other     = b.other     || 0
                var total     = forwarded + cached + blocked + other
                var pos = mapToItem(fullView, mouse.x, mouse.y)
                graphTooltip.cursorX = pos.x
                graphTooltip.cursorY = pos.y
                if (total === 0) { graphTooltip.graphTooltipItems = [{ text: "No Data", color: "" }]; return }
                graphTooltip.graphTooltipItems = [
                    { text: "Forwarded: " + forwarded, color: "#4CAF50" },
                    { text: "Cached: " + cached, color: "#2196F3" },
                    { text: "Blocked: " + blocked, color: "#F44336" },
                    { text: "Other: " + other, color: "#9E9E9E" },
                    { text: "Total: " + total, color: "" }
                ]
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
            anchors.top:   parent.top
            anchors.left:  parent.left
            anchors.right: parent.right
            height: 20

            Text {
                id: clientTitleText
                anchors.verticalCenter: parent.verticalCenter
                text:           "Queries by client"
                font.pixelSize: 14
                font.bold:      true
                color:          Kirigami.Theme.textColor
            }

            Row {
                anchors.left: clientTitleText.right
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Text {
                    text: fullView.recentQPerMin + " q/min"
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Load: " + (fullView.cpuLoad && fullView.cpuLoad.length > 0 ? parseFloat(fullView.cpuLoad[0]).toFixed(2) : "—")
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        ScrollBar {
            id: clientHScrollBar
            anchors.bottom: parent.bottom
            anchors.left:   parent.left
            anchors.right:  parent.right
            orientation:    Qt.Horizontal
            policy:         ScrollBar.AsNeeded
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

            ScrollBar.horizontal: clientHScrollBar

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

            onPositionChanged: function(mouse) {
                var contentMouseX = mouse.x + clientFlickable.contentX
                if (contentMouseX < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                var idx = Math.floor((contentMouseX - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                var buckets = fullView.clientBucketsFull
                if (!buckets || idx < 0 || idx >= buckets.length) { graphTooltip.graphTooltipItems = []; return }
                var bucket = buckets[idx]
                var entries = []
                for (var id in bucket) { var c = bucket[id] || 0; if (c > 0) entries.push({ id: id, count: c }) }
                entries.sort(function(a, b) { return b.count - a.count })
                var pos = mapToItem(fullView, mouse.x, mouse.y)
                graphTooltip.cursorX = pos.x
                graphTooltip.cursorY = pos.y
                if (entries.length === 0) { graphTooltip.graphTooltipItems = [{ text: "No Data", color: "" }]; return }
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
                                 color: ClientColors.colorForClient(entries[k].id, clientIdx) })
                }
                if (entries.length > maxShow)
                    items.push({ text: "+ " + (entries.length - maxShow) + " more", color: "" })
                graphTooltip.graphTooltipItems = items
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
        ScrollBar {
            id: bothHScrollBar
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            orientation: Qt.Horizontal
            policy: ScrollBar.AsNeeded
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
                    height: 20

                    Text {
                        id: bothQueryTitleText
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Total queries"
                        font.pixelSize: 14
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
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Load: " + (fullView.cpuLoad && fullView.cpuLoad.length > 0 ? parseFloat(fullView.cpuLoad[0]).toFixed(2) : "—")
                            color: Kirigami.Theme.textColor
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                            color: Kirigami.Theme.textColor
                            font.pixelSize: 10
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

                    ScrollBar.horizontal: bothHScrollBar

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

                    onPositionChanged: function(mouse) {
                        var contentMouseX = mouse.x + bothQueryFlickable.contentX
                        if (contentMouseX < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                        var idx = Math.floor((contentMouseX - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                        var buckets = fullView.queryBucketsFull
                        if (!buckets || idx < 0 || idx >= buckets.length) { graphTooltip.graphTooltipItems = []; return }
                        var b = buckets[idx]
                        var forwarded = b.forwarded || 0
                        var cached = b.cached    || 0
                        var blocked = b.blocked   || 0
                        var other = b.other     || 0
                        var total = forwarded + cached + blocked + other
                        var pos = mapToItem(fullView, mouse.x, mouse.y)
                        graphTooltip.cursorX = pos.x
                        graphTooltip.cursorY = pos.y
                        if (total === 0) { graphTooltip.graphTooltipItems = [{ text: "No Data", color: "" }]; return }
                        graphTooltip.graphTooltipItems = [
                            { text: "Forwarded: " + forwarded, color: "#4CAF50" },
                            { text: "Cached: " + cached, color: "#2196F3" },
                            { text: "Blocked: " + blocked, color: "#F44336" },
                            { text: "Other: " + other, color: "#9E9E9E" },
                            { text: "Total: " + total, color: "" }
                        ]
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
                    height: 20

                    Text {
                        id: bothClientTitleText
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Queries by client"
                        font.pixelSize: 14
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
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Load: " + (fullView.cpuLoad && fullView.cpuLoad.length > 0 ? parseFloat(fullView.cpuLoad[0]).toFixed(2) : "—")
                            color: Kirigami.Theme.textColor
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: fullView.sysInfo !== null ? "Mem: " + fullView.memPercent.toFixed(1) + "%" : "Mem: —"
                            color: Kirigami.Theme.textColor
                            font.pixelSize: 10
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

                    onPositionChanged: function(mouse) {
                        var contentMouseX = mouse.x + bothQueryFlickable.contentX
                        if (contentMouseX < fullView.yAxisWidth) { graphTooltip.graphTooltipItems = []; return }
                        var idx = Math.floor((contentMouseX - fullView.yAxisWidth) / (fullView.barWidth + fullView.barGap))
                        var buckets = fullView.clientBucketsFull
                        if (!buckets || idx < 0 || idx >= buckets.length) { graphTooltip.graphTooltipItems = []; return }
                        var bucket = buckets[idx]
                        var entries = []
                        for (var id in bucket) { var c = bucket[id] || 0; if (c > 0) entries.push({ id: id, count: c }) }
                        entries.sort(function(a, b) { return b.count - a.count })
                        var pos = mapToItem(fullView, mouse.x, mouse.y)
                        graphTooltip.cursorX = pos.x
                        graphTooltip.cursorY = pos.y
                        if (entries.length === 0) { graphTooltip.graphTooltipItems = [{ text: "No Data", color: "" }]; return }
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
                                         color: ClientColors.colorForClient(entries[k].id, clientIdx) })
                        }
                        if (entries.length > maxShow)
                            items.push({ text: "+ " + (entries.length - maxShow) + " more", color: "" })
                        graphTooltip.graphTooltipItems = items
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
                font.pixelSize: 14
                font.bold: true
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: blockingDisabledOverlay.countdownText !== ""
                text: blockingDisabledOverlay.countdownText
                color: "#F44336"
                font.pixelSize: 12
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
        anchors.topMargin: 2
        height: 16
        width:  blockingLabel.implicitWidth + 16
        radius: 8
        visible: !fullView.hasError

        color: rootItem && rootItem.piholeBlocking ? "#4CAF50" : "#F44336"
        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
            id: blockingLabel
            anchors.centerIn: parent
            text: rootItem && rootItem.piholeBlocking ? "Blocking Enabled" : "Blocking Disabled"
            color: "white"
            font.pixelSize: 10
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

        color: Qt.rgba(0.08, 0.08, 0.08, 0.88)
        border.color: Qt.rgba(1, 1, 1, 0.18)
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
                        color: "white"
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
