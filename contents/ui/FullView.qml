import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras

import "graphs"

PlasmaExtras.Representation {
    id: fullView

    Layout.preferredWidth: Kirigami.Units.gridUnit * 25
    Layout.preferredHeight: Kirigami.Units.gridUnit * 20
    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumHeight: Kirigami.Units.gridUnit * 20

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
        spacing: 10

        //
        // --- Title ---
        //
        Text {
            text: "Total queries"
            font.pixelSize: 16
            font.bold: true
            color: Kirigami.Theme.textColor
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenter: parent.horizontalCenter
        }

        //
        // --- Legend ---
        //
        Row {
            spacing: 12
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: [
                    { color: "#4CAF50", label: "Forwarded" },
                    { color: "#2196F3", label: "Cached" },
                    { color: "#F44336", label: "Blocked" },
                    { color: "#9E9E9E", label: "Other" }
                ]

                delegate: Row {
                    spacing: 4
                    Rectangle {
                        width: 12; height: 12
                        color: modelData.color
                    }
                    Text {
                        text: modelData.label
                        color: Kirigami.Theme.textColor
                        font.pixelSize: 12
                    }
                }
            }
        }

        //
        // --- Scrollable Graph Area ---
        //
        ScrollView {
            id: scrollArea
            clip: true
            width: parent.width

            // Leave room for title + legend + axis
            height: parent.height - 80

            Rectangle {
                id: graphContainer
                color: "transparent"

                //
                // Width grows with bucket count
                //
                width: bucketCount * (barWidth + barGap)
                height: scrollArea.height

                QueryGraphFull {
                    id: graph
                    anchors.fill: parent
                    queryBuckets: fullView.queryBucketsFull
                    barWidth: fullView.barWidth
                    barGap: fullView.barGap
                }
            }
        }

        //
        // --- Time Axis ---
        //
        TimeAxis {
            id: timeAxis
            width: parent.width
            bucketCount: fullView.bucketCount
            barWidth: fullView.barWidth
            barGap: fullView.barGap
        }
    }
}
