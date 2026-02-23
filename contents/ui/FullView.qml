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
    Layout.preferredHeight: 160
    Layout.minimumHeight:   160
    Layout.maximumHeight:   160

    collapseMarginsHint: true

    property var rootItem

    //
    // Data from main.qml
    //
    property var queryBucketsFull: []
    property int bucketCount: queryBucketsFull ? queryBucketsFull.length : 0

    property int barWidth: 4
    property int barGap: 1

    // Natural pixel width of the full graph content
    // (y-axis column + one slot per bucket)
    readonly property int contentNaturalWidth:
        yAxisWidth + bucketCount * (barWidth + barGap)

    //
    // Scroll the graph to show the most recent (right-most) data.
    // Called via Qt.callLater so bindings have settled before we read sizes.
    //
    function scrollToEnd() {
        var fl = graphScrollView.contentItem
        if (fl) fl.contentX = Math.max(0, fl.contentWidth - fl.width)
    }

    //
    // Public API for main.qml
    //
    function updateQueryBucketsFull(buckets) {
        queryBucketsFull = buckets
        graph.requestPaint()
        Qt.callLater(scrollToEnd)
    }

    Connections {
        target: rootItem

        function onLatestQueryBucketsFullChanged() {
            if (rootItem.latestQueryBucketsFull &&
                rootItem.latestQueryBucketsFull.length > 0) {

                updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
            }
        }
    }

    onVisibleChanged: {
        if (visible &&
            rootItem &&
            rootItem.latestQueryBucketsFull &&
            rootItem.latestQueryBucketsFull.length > 0) {

            updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
        }
    }

    Component.onCompleted: {
        if (rootItem &&
            rootItem.latestQueryBucketsFull &&
            rootItem.latestQueryBucketsFull.length > 0) {

            updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
        }
    }

    // Convenience: no error and a specific graph is active
    readonly property bool hasError:      rootItem ? rootItem.lastError  !== "" : false
    readonly property bool showingQuery:  rootItem ? rootItem.activeGraph === "query"  : true
    readonly property bool showingClient: rootItem ? rootItem.activeGraph === "client" : false

    //
    // --- Query graph view ---
    //
    Item {
        id: queryView
        anchors.fill: parent
        visible: !fullView.hasError && fullView.showingQuery

        // --- Title ---
        // Fixed 20 px strip; kept outside the ScrollView so it never scrolls.
        Item {
            id: titleBar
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

        // --- Scrollable graph + time axis ---
        // Both scroll together so hour labels stay aligned with bars.
        // The scrollbar appears only when content is wider than the popup.
        ScrollView {
            id: graphScrollView
            anchors.top:       titleBar.bottom
            anchors.topMargin: 6
            anchors.left:      parent.left
            anchors.right:     parent.right
            anchors.bottom:    parent.bottom
            clip: true

            ScrollBar.horizontal.policy: ScrollBar.AsNeeded
            ScrollBar.vertical.policy:   ScrollBar.AlwaysOff

            // Tell the Flickable how wide the full content really is
            contentWidth:  fullView.contentNaturalWidth
            contentHeight: graphScrollView.height

            Item {
                width:  graphScrollView.contentWidth
                height: graphScrollView.height

                QueryGraphFull {
                    id: graph
                    anchors.top:          parent.top
                    anchors.left:         parent.left
                    anchors.right:        parent.right
                    anchors.bottom:       timeAxis.top
                    anchors.bottomMargin: 6
                    yAxisWidth:   fullView.yAxisWidth
                    queryBuckets: fullView.queryBucketsFull
                    barWidth:     fullView.barWidth
                    barGap:       fullView.barGap
                }

                // height: 20 is defined in TimeAxis.qml itself
                TimeAxis {
                    id: timeAxis
                    anchors.bottom: parent.bottom
                    anchors.left:   parent.left
                    anchors.right:  parent.right
                    xOffset:     fullView.yAxisWidth
                    bucketCount: fullView.bucketCount
                    barWidth:    fullView.barWidth
                    barGap:      fullView.barGap
                }
            }
        }
    }

    //
    // --- Client graph placeholder ---
    //
    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        visible: !fullView.hasError && fullView.showingClient
        icon.name: "office-chart-bar"
        text: "Client graph"
        explanation: "Coming soon"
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