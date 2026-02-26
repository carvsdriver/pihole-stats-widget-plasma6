import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras

import "graphs"

PlasmaExtras.Representation {
    id: fullView

    // --- Y-axis label column width ---
    // Must match QueryGraphFull.yAxisWidth. Change both together.
    property int yAxisWidth: 42

    // --- Window Width ---
    // Preferred width shows roughly half the history at a time; the scrollbar
    // reveals the rest.  Natural full width = yAxisWidth + 144 × 5 = 762 px.
    Layout.preferredWidth: Kirigami.Units.gridUnit * 30  // ≈ 540 px
    Layout.minimumWidth:   Kirigami.Units.gridUnit * 10  // floor before data loads

    // --- Window Height ---
    // preferredHeight sets the default popup size; no maximumHeight so the
    // user can drag it taller.  Graph canvas fills all available space
    // dynamically via Flickable.contentHeight.
    //
    // Minimum height breakdown (px):
    //   title (header) ........  20
    //   gap below title ........   6
    //   graph canvas (min) .....  46
    //   time axis (footer) .....  20
    //   horizontal scrollbar ...  12
    //                           ----
    //                            104
    Layout.preferredHeight: 160
    Layout.minimumHeight:   104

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
    // (y-axis column + one slot per bucket)
    readonly property int contentNaturalWidth:
        yAxisWidth + bucketCount * (barWidth + barGap)

    //
    // Scroll each graph to show the most recent (right-most) data.
    // Called via Qt.callLater so bindings have settled before we read sizes.
    //
    function scrollQueryToEnd() {
        queryFlickable.contentX =
            Math.max(0, queryFlickable.contentWidth - queryFlickable.width)
    }

    function scrollClientToEnd() {
        clientFlickable.contentX =
            Math.max(0, clientFlickable.contentWidth - clientFlickable.width)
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
        Qt.callLater(scrollQueryToEnd)
    }

    function updateClientBucketsFull(buckets) {
        clientBucketsFull = buckets
        clientGraph.requestPaint()
        Qt.callLater(scrollClientToEnd)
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
    readonly property bool hasError:      rootItem ? rootItem.lastError  !== "" : false
    readonly property bool showingQuery:  rootItem ? rootItem.activeGraph === "query"  : true
    readonly property bool showingClient: rootItem ? rootItem.activeGraph === "client" : false

    //
    // --- Query graph view ---
    //
    // Layout (top → bottom):
    //   queryTitleBar  — fixed 20 px title strip
    //   queryFlickable — graph canvas, fills remaining space
    //   timeAxis       — fixed 20 px time labels
    //   queryHScrollBar — horizontal scrollbar, shown as needed
    //
    // queryHScrollBar and timeAxis are plain siblings of queryFlickable so
    // the anchor chain is strictly top-down with no circular dependencies.
    // Two mutually-exclusive Bindings keep the scrollbar and flickable in sync.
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
                anchors.verticalCenter: parent.verticalCenter
                text:           "Total queries"
                font.pixelSize: 14
                font.bold:      true
                color:          Kirigami.Theme.textColor
            }
        }

        ScrollBar {
            id: queryHScrollBar
            anchors.bottom: parent.bottom
            anchors.left:   parent.left
            anchors.right:  parent.right
            orientation:    Qt.Horizontal
            size:           queryFlickable.visibleArea.widthRatio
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

            contentWidth:  fullView.contentNaturalWidth
            contentHeight: queryFlickable.height
            flickableDirection: Flickable.HorizontalFlick

            Item {
                width:  queryFlickable.contentWidth
                height: queryFlickable.height

                QueryGraphFull {
                    id: queryGraph
                    anchors.fill: parent
                    yAxisWidth:   fullView.yAxisWidth
                    queryBuckets: fullView.queryBucketsFull
                    barWidth:     fullView.barWidth
                    barGap:       fullView.barGap
                }
            }
        }

        // Covers only the graph canvas — not the title bar, time axis, or scrollbar.
        MouseArea {
            anchors.fill: queryFlickable
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: fullView.openAdminConsole()
        }

        // Flickable → scrollbar: track scroll position when not dragging
        Binding {
            target:   queryHScrollBar
            property: "position"
            when:     !queryHScrollBar.pressed
            value:    queryFlickable.visibleArea.xPosition
        }
        // Scrollbar → flickable: drive contentX when user drags the bar
        Binding {
            target:   queryFlickable
            property: "contentX"
            when:     queryHScrollBar.pressed
            value:    queryHScrollBar.position * queryFlickable.contentWidth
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
                anchors.verticalCenter: parent.verticalCenter
                text:           "Queries by client"
                font.pixelSize: 14
                font.bold:      true
                color:          Kirigami.Theme.textColor
            }
        }

        ScrollBar {
            id: clientHScrollBar
            anchors.bottom: parent.bottom
            anchors.left:   parent.left
            anchors.right:  parent.right
            orientation:    Qt.Horizontal
            size:           clientFlickable.visibleArea.widthRatio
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

            contentWidth:  fullView.contentNaturalWidth
            contentHeight: clientFlickable.height
            flickableDirection: Flickable.HorizontalFlick

            Item {
                width:  clientFlickable.contentWidth
                height: clientFlickable.height

                ClientGraphFull {
                    id: clientGraph
                    anchors.fill:  parent
                    yAxisWidth:    fullView.yAxisWidth
                    clientBuckets: fullView.clientBucketsFull
                    barWidth:      fullView.barWidth
                    barGap:        fullView.barGap
                }
            }
        }

        // Covers only the graph canvas — not the title bar, time axis, or scrollbar.
        MouseArea {
            anchors.fill: clientFlickable
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: fullView.openAdminConsole()
        }

        Binding {
            target:   clientHScrollBar
            property: "position"
            when:     !clientHScrollBar.pressed
            value:    clientFlickable.visibleArea.xPosition
        }
        Binding {
            target:   clientFlickable
            property: "contentX"
            when:     clientHScrollBar.pressed
            value:    clientHScrollBar.position * clientFlickable.contentWidth
        }
    }


    //
    // --- Pi-hole blocking toggle button ---
    // Button in the top-right corner.
    // Green = blocking active; red = temporarily disabled.
    // Click disables for 60s, or re-enables immediately if already disabled.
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
            text:           rootItem && rootItem.piholeBlocking ? "Enable Blocking" : "Disable Blocking"
            color:          "white"
            font.pixelSize: 10
            font.bold:      true
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape:  Qt.PointingHandCursor
            onClicked:    if (rootItem) rootItem.toggleBlocking()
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
}
