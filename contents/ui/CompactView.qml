import QtQuick 2.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import "graphs"

MouseArea {
    id: compact

    clip: true
    implicitHeight: Kirigami.Units.iconSizes.smallMedium

    //
    // --- Compact graph dimensions (single source of truth) ---
    // Each graph slot: bars × (barWidth + barGap) = 6 × 5 = 30 px
    // Total widget:    2 × 30 + graphRow.spacing (2)   = 62 px
    //
    readonly property int compactBars:     6   // buckets shown in compact view
    readonly property int compactBarWidth: 4   // px per bar (logical pixels)
    readonly property int compactBarGap:   1   // px gap between bars

    implicitWidth: 2 * compactBars * (compactBarWidth + compactBarGap) + 2

    // Plasmoid root, passed from main.qml
    property var rootItem

    //
    // --- Click to toggle popup ---
    // Clicking the left graph (QueryGraph) opens the query full view.
    // Clicking the right graph (ClientGraph) opens the client full view.
    //
    property bool wasExpanded: false
    acceptedButtons: Qt.LeftButton
    onPressed: wasExpanded = rootItem.expanded
    onClicked: function(mouse) {
        // Divide at the horizontal midpoint: left half = query, right half = client
        rootItem.activeGraph = (mouse.x < compact.width / 2) ? "query" : "client"
        rootItem.expanded = !wasExpanded
    }

    //
    // --- Setup-required overlay ---
    // Shown whenever the widget has never been configured.
    // Takes priority over the network-error icon (only one is visible at a time).
    //
    Kirigami.Icon {
        anchors.centerIn: parent
        source: "configure"
        width: 32
        height: 32
        visible: !rootItem.widgetConfigured
    }

    //
    // --- Network / auth error overlay ---
    // Shown only after the widget has been configured, so it never competes
    // with the setup-required icon.
    //
    Kirigami.Icon {
        anchors.centerIn: parent
        source: "network-disconnect"
        width: 32
        height: 32
        visible: rootItem.widgetConfigured && rootItem.lastError !== ""
    }

    //
    // --- Graph Row: QueryGraph (left) | ClientGraph (right) ---
    //
    // Each graph takes exactly half the available width so both are always
    // visible regardless of the panel slot size.  The paint routines use a
    // fixed step (barWidth + barGap) so bars are always exactly compactBarWidth
    // px wide; any extra canvas space beyond 6 bars is left as empty background.
    //
    Row {
        id: graphRow
        anchors.fill: parent
        spacing: 2

        // Hide both graphs when not configured or in error state
        opacity: rootItem.widgetConfigured && rootItem.lastError === "" ? 1 : 0

        QueryGraph {
            id: queryGraph
            width:    Math.floor((parent.width - parent.spacing) / 2)
            height:   parent.height
            barWidth: compact.compactBarWidth
            barGap:   compact.compactBarGap
        }

        ClientGraph {
            id: clientGraph
            width:    Math.floor((parent.width - parent.spacing) / 2)
            height:   parent.height
            barWidth: compact.compactBarWidth
            barGap:   compact.compactBarGap
        }
    }

    //
    // --- Query Bucket Update API (compact stream only) ---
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

    //
    // --- Client Bucket Update API (compact stream only) ---
    //
    function updateClientBuckets(clientBucketsCompact) {
        console.log("[CompactView] updateClientBuckets called with",
                    clientBucketsCompact ? clientBucketsCompact.length : 0,
                    "compact buckets")

        if (!clientBucketsCompact || clientBucketsCompact.length === 0)
            return

        clientGraph.clientBuckets = clientBucketsCompact
        clientGraph.requestPaint()
    }

    Connections {
        target: rootItem

        function onLatestQueryBucketsCompactChanged() {
            if (rootItem.latestQueryBucketsCompact &&
                rootItem.latestQueryBucketsCompact.length > 0 &&
                rootItem.lastError === "") {

                updateQueryBuckets(rootItem.latestQueryBucketsCompact)
            }
        }

        function onLatestClientBucketsCompactChanged() {
            if (rootItem.latestClientBucketsCompact &&
                rootItem.latestClientBucketsCompact.length > 0 &&
                rootItem.lastError === "") {

                updateClientBuckets(rootItem.latestClientBucketsCompact)
            }
        }
    }

    //
    // --- Visibility Handling ---
    //
    onVisibleChanged: {
        if (visible && rootItem && rootItem.lastError === "") {

            if (rootItem.latestQueryBucketsCompact && rootItem.latestQueryBucketsCompact.length > 0) {
                updateQueryBuckets(rootItem.latestQueryBucketsCompact)
            }

            if (rootItem.latestClientBucketsCompact && rootItem.latestClientBucketsCompact.length > 0) {
                updateClientBuckets(rootItem.latestClientBucketsCompact)
            }
        }
    }

    //
    // --- Initialization ---
    //
    Component.onCompleted: {
        console.log("[CompactView] Ready, rootItem:", rootItem)

        if (rootItem && rootItem.lastError === "") {
            if (rootItem.latestQueryBucketsCompact && rootItem.latestQueryBucketsCompact.length > 0) {
                updateQueryBuckets(rootItem.latestQueryBucketsCompact)
            }

            if (rootItem.latestClientBucketsCompact && rootItem.latestClientBucketsCompact.length > 0) {
                updateClientBuckets(rootItem.latestClientBucketsCompact)
            }
        } else if (rootItem.lastError !== "") {
            console.log("[CompactView] Cannot apply buffered buckets due to error:", rootItem.lastError)
        }
    }
}
