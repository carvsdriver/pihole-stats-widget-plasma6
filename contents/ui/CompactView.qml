import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import "graphs"

MouseArea {
    id: compact

    implicitHeight: Kirigami.Units.iconSizes.smallMedium
    implicitWidth: Kirigami.Units.gridUnit * 8

    // Plasmoid root, passed from main.qml
    property var rootItem

    //
    // --- Click to toggle popup ---
    //
    property bool wasExpanded: false
    acceptedButtons: Qt.LeftButton
    onPressed: wasExpanded = rootItem.expanded
    onClicked: rootItem.expanded = !wasExpanded

    //
    // --- Error Overlay ---
    //
    Kirigami.Icon {
        id: errorIcon
        anchors.centerIn: parent
        source: "network-disconnect"
        width: 32
        height: 32

        // Show icon whenever SessionManager reports ANY error
        visible: rootItem.lastError !== ""
    }

    //
    // --- Graph Container ---
    //
    ColumnLayout {
        anchors.fill: parent
        spacing: 4

        // Hide graph when in error state
        opacity: rootItem.lastError === "" ? 1 : 0

        QueryGraph {
            id: queryGraph
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }

    //
    // --- Bucket Update API (compact stream only) ---
    //
    function updateQueryBuckets(queryBucketsCompact) {
        console.log("[CompactView] updateQueryBuckets called with",
                    queryBucketsCompact ? queryBucketsCompact.length : 0,
                    "compact buckets")

        if (!queryBucketsCompact || queryBucketsCompact.length === 0)
            return

        queryGraph.queryBuckets = queryBucketsCompact
        queryGraph.requestPaint()
    }

    Connections {
        target: rootItem

        function onLatestQueryBucketsCompactChanged() {
            if (rootItem.latestQueryBucketsCompact &&
                rootItem.latestQueryBucketsCompact.length > 0 &&
                rootItem.lastError === "") {

                console.log("[CompactView] rootItem.latestQueryBucketsCompact changed → updating")
                updateQueryBuckets(rootItem.latestQueryBucketsCompact)
            }
        }
    }

    //
    // --- Visibility Handling ---
    //
    onVisibleChanged: {
        if (visible &&
            rootItem &&
            rootItem.latestQueryBucketsCompact &&
            rootItem.latestQueryBucketsCompact.length > 0 &&
            rootItem.lastError === "") {

            console.log("[CompactView] Became visible → applying compact buckets")
            updateQueryBuckets(rootItem.latestQueryBucketsCompact)
        }
    }

    //
    // --- Initialization ---
    //
    Component.onCompleted: {
        console.log("[CompactView] Ready, rootItem:", rootItem)

        if (rootItem &&
            rootItem.latestQueryBucketsCompact &&
            rootItem.latestQueryBucketsCompact.length > 0 &&
            rootItem.lastError === "") {

            console.log("[CompactView] Applying buffered compact buckets:",
                        rootItem.latestQueryBucketsCompact.length)

            updateQueryBuckets(rootItem.latestQueryBucketsCompact)
        } else if (rootItem.lastError !== "") {
                console.log("[CompactView] Cannot apply buffered buckets due to error:", rootItem.lastError)
        } else {
            console.log("[CompactView] No buffered compact buckets")
        }
    }
}