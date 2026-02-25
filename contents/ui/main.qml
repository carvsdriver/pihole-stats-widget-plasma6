import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

import "engine" as Engine

PlasmoidItem {
    id: root

    // Size the panel slot to exactly fit the two compact graphs.
    // Hardcoded to avoid a race where compact.implicitWidth resolves to 0
    // if Plasma creates the compact representation lazily after this binding
    // is first evaluated.
    // Horizontal: 2 × (6 × 5) + 2 = 62 px wide, panel height tall
    // Vertical:   panel width wide, 2 × (6 × 5) + 2 = 62 px tall
    readonly property bool isVerticalPanel:
        plasmoid.formFactor === PlasmaCore.Types.Vertical

    implicitWidth: isVerticalPanel ? 0  : 62
    Layout.preferredWidth: isVerticalPanel ? -1 : 62
    Layout.minimumWidth: isVerticalPanel ? 0  : 62
    Layout.preferredHeight: isVerticalPanel ? 62 : -1

    //
    // Latest data streams from DataModel
    //
    property var latestQueryBucketsCompact: null
    property var latestQueryBucketsFull: null
    property var latestClientBucketsCompact: null
    property var latestClientBucketsFull: null
    
    //
    // Reactive error state (SessionManager updates these via plasmoidRef)
    //
    property string lastError: ""
    property string lastErrorDetail: ""

    // Which compact graph was last clicked — drives FullView content.
    // "query" = query history graph, "client" = per-client graph
    property string activeGraph: "query"

    // True once the user has saved the config page at least once.
    // Bound directly to the persisted flag so it updates reactively.
    property bool widgetConfigured: plasmoid.configuration.configured === true

    // Mirrors Pi-hole's blocking state; synced at login and on each toggle.
    property bool piholeBlocking: true

    // Guards Connections handlers from firing during QML construction
    // before Component.onCompleted has run the startup logic.
    property bool startupComplete: false

    preferredRepresentation: compactRepresentation

    //
    // --- Graph update entrypoint callback
    function updateGraphs(data) {
        updateQueryBuckets(data)
        updateClientBuckets(data)
    }

    //
    // --- Query Graph update handler ---
    // Only runs when the payload actually contains query buckets.
    // refreshIncremental fires two separate onUpdate calls (query + client),
    // so each handler must ignore payloads that don't carry its data.
    //
    function updateQueryBuckets(data) {
        if (data.queryBucketsCompact === undefined) return

        latestQueryBucketsCompact = data.queryBucketsCompact
        latestQueryBucketsFull    = data.queryBucketsFull

        //
        // Update CompactView
        //
        if (compactRepresentationItem &&
            compactRepresentationItem.updateQueryBuckets) {

            compactRepresentationItem.updateQueryBuckets(
                latestQueryBucketsCompact
            )
        }

        //
        // Update FullView
        //
        if (fullRepresentationItem &&
            fullRepresentationItem.updateQueryBucketsFull) {

            fullRepresentationItem.updateQueryBucketsFull(
                latestQueryBucketsFull
            )
        }
    }

    //
    // --- Client Graph update handler ---
    // Only runs when the payload actually contains client buckets.
    //
    function updateClientBuckets(data) {
        if (data.clientBucketsCompact === undefined) return

        latestClientBucketsCompact = data.clientBucketsCompact
        latestClientBucketsFull    = data.clientBucketsFull

        //
        // Update CompactView
        //
        if (compactRepresentationItem &&
            compactRepresentationItem.updateClientBuckets) {

            compactRepresentationItem.updateClientBuckets(
                latestClientBucketsCompact
            )
        }

        //
        // Update FullView
        //

        /* Will need to sort out how to wire this in independently of the query buckets
         * since I plan to add configuration options to turn graphs on and off independently.
         * for now, just get the compact view up and running.
         * I'm guessing that I'll somehow need multiple fullrepresentation views.  I'll cross
         * that bridget when I come to it.
         */
        if (fullRepresentationItem &&
            fullRepresentationItem.updateClientBucketsFull) {

            fullRepresentationItem.updateClientBucketsFull(
                latestClientBucketsFull
            )
        }
     }

    //
    // --- Startup sequence ---
    // Only start the engine if the user has saved the config page at least once.
    // On a fresh install, show a "needs configuration" placeholder instead.
    //
    Component.onCompleted: {
        startupComplete = true
        if (plasmoid.configuration.configured === true) {
            Engine.Engine.start(
                plasmoid.configuration.apiurl,
                plasmoid.configuration.password,
                updateGraphs,
                plasmoid,
                root
            )
        } else {
            root.lastError       = "error"
            root.lastErrorDetail = "not_configured"
        }
    }

    //
    // --- Config change handler ---
    // Restarts (or starts for the first time) the engine when the user saves
    // the config page.  startupComplete prevents this from firing during QML
    // construction before Component.onCompleted has run.
    //
    function restartEngine() {
        if (plasmoid.configuration.configured !== true) return
        Engine.Engine.restart(
            plasmoid.configuration.apiurl,
            plasmoid.configuration.password,
            updateGraphs,
            plasmoid,
            root
        )
    }

    Connections {
        target: plasmoid.configuration
        function onApiurlChanged()    { if (root.startupComplete) root.restartEngine() }
        function onPasswordChanged()  { if (root.startupComplete) root.restartEngine() }
        function onConfiguredChanged() { if (root.startupComplete) root.restartEngine() }
    }

    Connections {
        target: Engine.Engine
        function onBlockingStatusReceived(blocking) { root.piholeBlocking = blocking }
    }

    // If blocking: disable for 60 s. If disabled: re-enable immediately.
    function toggleBlocking() {
        const enable = !root.piholeBlocking
        Engine.Engine.setDnsBlocking(enable, enable ? 0 : 60, ok => {
            if (ok) root.piholeBlocking = enable
        })
    }

    //
    // When Plasma recreates the compact representation
    //
    onCompactRepresentationItemChanged: {
        if (root.compactRepresentationItem) {
            if(latestQueryBucketsCompact && latestQueryBucketsCompact.length > 0) {
                root.compactRepresentationItem.updateQueryBuckets(latestQueryBucketsCompact)
            }

            if(latestClientBucketsCompact && latestClientBucketsCompact.length > 0) {
                root.compactRepresentationItem.updateClientBuckets(latestClientBucketsCompact)
            }
        }
    }

    //
    // When Plasma recreates the full representation
    //
    onFullRepresentationItemChanged: {

        if (root.fullRepresentationItem &&
            latestQueryBucketsFull &&
            latestQueryBucketsFull.length > 0) {

            root.fullRepresentationItem.updateQueryBucketsFull(
                latestQueryBucketsFull
            )
        }
        
        if (root.fullRepresentationItem &&
            latestClientBucketsFull &&
            latestClientBucketsFull.length > 0) {

            root.fullRepresentationItem.updateClientBucketsFull(
                latestClientBucketsFull
            )
        }
    }

    //
    // Compact and Full representations
    //
    compactRepresentation: CompactView {
        id: compact
        rootItem: root
    }

    fullRepresentation: FullView {
        id: full
        rootItem: root
    }
}
