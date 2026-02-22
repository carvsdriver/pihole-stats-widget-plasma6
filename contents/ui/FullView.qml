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
    // Expands to fit all history bars (no horizontal scrolling).
    // yAxisWidth + 144 bars × (barWidth + barGap) = 42 + 720 = 762 px at defaults.
    Layout.preferredWidth: Math.max(yAxisWidth + bucketCount * (barWidth + barGap),
                                    Kirigami.Units.gridUnit * 15)
    Layout.minimumWidth:   Kirigami.Units.gridUnit * 10  // floor before data loads

    // --- Window Height ---
    Layout.preferredHeight: 150
    Layout.minimumHeight:   150
    Layout.maximumHeight:   150

    collapseMarginsHint: true

    property var rootItem

    //
    // Data from main.qml
    //
    property var queryBucketsFull: []
    property int bucketCount: queryBucketsFull ? queryBucketsFull.length : 0

    property int barWidth: 4
    property int barGap: 1

    //
    // Public API for main.qml
    //
    function updateQueryBucketsFull(buckets) {
        console.log("[FullView] updateQueryBucketsFull called with",
                buckets ? buckets.length : 0, "full buckets")
        queryBucketsFull = buckets
        graph.requestPaint()
    }

    Connections {
        target: rootItem

        function onLatestQueryBucketsFullChanged() {
            if (rootItem.latestQueryBucketsFull &&
                rootItem.latestQueryBucketsFull.length > 0) {

                console.log("[FullView] rootItem.latestQueryBucketsFull changed → updating")
                updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
            }
        }
    }

    onVisibleChanged: {
        if (visible &&
            rootItem &&
            rootItem.latestQueryBucketsFull &&
            rootItem.latestQueryBucketsFull.length > 0) {

            console.log("[FullView] Became visible → applying full buckets")
            updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
        }
    }

    Component.onCompleted: {
        if (rootItem &&
            rootItem.latestQueryBucketsFull &&
            rootItem.latestQueryBucketsFull.length > 0) {

            console.log("[FullView] Applying buffered full buckets:",
                        rootItem.latestQueryBucketsFull.length)
            updateQueryBucketsFull(rootItem.latestQueryBucketsFull)
        }
    }

    Column {
        anchors.fill: parent
        spacing: 6

        //
        // --- Title ---
        // Fixed height so graph height arithmetic stays predictable.
        Item {
            width:  parent.width
            height: 20

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text:           "Total queries"
                font.pixelSize: 14
                font.bold:      true
                color:          Kirigami.Theme.textColor
            }
        }
        

        QueryGraphFull {
            id: graph
            width:      parent.width          // --- graph canvas width ---
            height:     parent.height - 52    // --- graph canvas height (window − overhead) ---
            yAxisWidth: fullView.yAxisWidth
            queryBuckets: fullView.queryBucketsFull
            barWidth: fullView.barWidth
            barGap:   fullView.barGap
        }

        //
        // --- Time Axis ---
        //
        TimeAxis {
            id: timeAxis
            width:       parent.width
            xOffset:     fullView.yAxisWidth   // --- align labels with bar area ---
            bucketCount: fullView.bucketCount
            barWidth:    fullView.barWidth
            barGap:      fullView.barGap
        }
    }
}
