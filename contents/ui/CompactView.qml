import QtQuick 2.15
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import "graphs"

MouseArea {
    id: compact

    clip: true

    //
    // --- Compact graph dimensions (single source of truth) ---
    // Each graph slot: bars × (barWidth + barGap) = 6 × 5 = 30 px
    // Horizontal total: graphCount × 30 + (graphCount > 1 ? 2 : 0)
    // Vertical total: same formula for height
    //
    readonly property int compactBars: 6   // buckets shown in compact view
    readonly property int compactBarWidth: 4   // px per bar (logical pixels)
    readonly property int compactBarGap: 1   // px gap between bars

    readonly property bool isVertical:
        plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Which graphs / modes are enabled in config
    readonly property bool showQueryGraph: plasmoid.configuration.showQueryGraph
    readonly property bool showClientGraph: plasmoid.configuration.showClientGraph
    readonly property bool showFullView: plasmoid.configuration.showFullView
    readonly property bool compactShowIcon: plasmoid.configuration.compactShowIcon
    readonly property bool showBoth: showQueryGraph && showClientGraph
    readonly property int graphCount:
        (showQueryGraph ? 1 : 0) + (showClientGraph ? 1 : 0)

    // Horizontal: wide widget, panel-height tall
    // Vertical:   panel-width wide, stacked graphs tall
    readonly property int slotPx: compactBars * (compactBarWidth + compactBarGap)

    implicitWidth: isVertical
        ? slotPx
        : graphCount * slotPx + (showBoth ? 2 : 0)

    implicitHeight: isVertical
        ? graphCount * slotPx + (showBoth ? 2 : 0)
        : Kirigami.Units.iconSizes.smallMedium

    // Plasmoid root, passed from main.qml
    property var rootItem

    //
    // --- Admin console helper ---
    // Strips the /api suffix from the configured URL and opens /admin.
    // Mirrors the same function in FullView.qml.
    //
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
    // --- Click handler ---
    // Icon mode:       always opens the full view with both graphs stacked
    //                  (or admin console if showFullView is off).
    // Graph mode:      routes left/right (or top/bottom) click to the
    //                  appropriate single graph, or admin console.
    //
    property bool wasExpanded: false
    acceptedButtons: Qt.LeftButton
    onPressed: wasExpanded = rootItem.expanded
    onClicked: function(mouse) {
        if (!compact.showFullView) {
            openAdminConsole()
            return
        }

        if (plasmoid.configuration.fullviewMode === 1) {
            // Stats dashboard mode: always open the stats view
            rootItem.activeGraph = "stats"
        } else if (compact.compactShowIcon) {
            // Icon mode: always show both graphs in the popup
            rootItem.activeGraph = "both"
        } else if (compact.showBoth) {
            // Horizontal: left half = query, right half = client
            // Vertical: top half  = query, bottom half = client
            rootItem.activeGraph = isVertical
                ? ((mouse.y < compact.height / 2) ? "query" : "client")
                : ((mouse.x < compact.width / 2) ? "query" : "client")
        } else {
            rootItem.activeGraph = compact.showQueryGraph ? "query" : "client"
        }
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
    // --- Icon-mode overlay ---
    // Shown when the user has chosen to display an icon instead of mini-graphs.
    // Hidden by the configure/error icons above (those have higher stacking order).
    //

    Kirigami.Icon {
        anchors.centerIn: parent
        source: Qt.resolvedUrl("../icons/hicolor/256x256/apps/pihole-widget-kde.png")
        width: 32
        height: 32

        visible: compact.compactShowIcon &&
                 rootItem.widgetConfigured &&
                 rootItem.lastError === ""
    }

    // Red diagonal slash over the icon when blocking is disabled (icon mode only)
    Canvas {
        anchors.centerIn: parent
        width: 32; height: 32
        visible: compact.compactShowIcon &&
                 rootItem && rootItem.widgetConfigured &&
                 rootItem.lastError === "" &&
                 !rootItem.piholeBlocking
        Component.onCompleted: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = "#F44336"
            ctx.lineWidth   = 3
            ctx.lineCap     = "round"
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(width, height)
            ctx.stroke()
        }
    }

    //
    // --- Graph layout: side-by-side (horizontal panel) or stacked (vertical panel) ---
    //
    // Horizontal: QueryGraph (left) | ClientGraph (right)
    // Vertical:   QueryGraph (top)  / ClientGraph (bottom)
    //
    // Grid with columns=2 gives side-by-side; columns=1 gives a vertical stack.
    // The entire Grid is hidden in icon mode.
    //
    Grid {
        id: graphRow
        anchors.fill: parent
        spacing: compact.showBoth ? 2 : 0
        columns: (compact.isVertical || !compact.showBoth) ? 1 : 2

        // Hidden in icon mode or when not configured / in error state
        opacity: !compact.compactShowIcon &&
                 rootItem.widgetConfigured &&
                 rootItem.lastError === "" ? 1 : 0

        QueryGraph {
            id: queryGraph
            visible: compact.showQueryGraph
            width: compact.isVertical
                ? parent.width
                : compact.showBoth
                    ? Math.floor((parent.width - graphRow.spacing) / 2)
                    : parent.width
            height: compact.isVertical
                ? compact.showBoth
                    ? Math.floor((parent.height - graphRow.spacing) / 2)
                    : parent.height
                : parent.height
            barWidth: compact.compactBarWidth
            barGap: compact.compactBarGap
        }

        ClientGraph {
            id: clientGraph
            visible: compact.showClientGraph
            rankingBuckets: rootItem ? rootItem.latestClientBucketsFull : null
            width: compact.isVertical
                ? parent.width
                : compact.showBoth
                    ? Math.floor((parent.width - graphRow.spacing) / 2)
                    : parent.width
            height: compact.isVertical
                ? compact.showBoth
                    ? Math.floor((parent.height - graphRow.spacing) / 2)
                    : parent.height
                : parent.height
            barWidth: compact.compactBarWidth
            barGap:   compact.compactBarGap
        }
    }

    // Dark overlay + no-symbol when blocking is disabled (graph mode only)
    Rectangle {
        anchors.fill: parent
        visible: !compact.compactShowIcon &&
                 rootItem && rootItem.widgetConfigured &&
                 rootItem.lastError === "" &&
                 !rootItem.piholeBlocking
        color: Qt.rgba(0, 0, 0, 0.8)

        Canvas {
            anchors.centerIn: parent
            readonly property int size: Math.max(10, Math.min(parent.width, parent.height) - 6)
            width: size; height: size
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var r  = width / 2 - 1
                var cx = width / 2; var cy = height / 2
                ctx.strokeStyle = "#F44336"
                ctx.lineWidth   = 2
                ctx.lineCap     = "round"
                // Circle
                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, 2 * Math.PI)
                ctx.stroke()
                // Slash (upper-right to lower-left within the circle)
                var d = r * 0.707   // r × cos(45°)
                ctx.beginPath()
                ctx.moveTo(cx + d, cy - d)
                ctx.lineTo(cx - d, cy + d)
                ctx.stroke()
            }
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
