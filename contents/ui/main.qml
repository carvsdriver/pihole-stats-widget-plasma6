import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

import "engine" as Engine

PlasmoidItem {
    id: root

    // Size the panel slot to exactly fit the visible compact graphs.
    // Computed here rather than read from compact.implicitWidth to avoid a
    // race where the compact representation is created lazily after these
    // bindings are first evaluated.
    //
    // One graph slot = compactBars × (barWidth + barGap) = 6 × 5 = 30 px.
    // Two slots add a 2 px spacing between them: 2 × 30 + 2 = 62 px.
    // One slot: 30 px.
    readonly property bool isVerticalPanel:
        plasmoid.formFactor === PlasmaCore.Types.Vertical

    readonly property int compactGraphCount:
        (plasmoid.configuration.showQueryGraph ? 1 : 0) +
        (plasmoid.configuration.showClientGraph ? 1 : 0)

    // Graph mode: 30 px per slot + 2 px spacing only when both slots are present
    // Icon mode: Kirigami.Units.iconSizes.smallMedium (DPI-aware icon size)
    readonly property int compactTotalPx:
        plasmoid.configuration.compactShowIcon
            ? Kirigami.Units.iconSizes.smallMedium
            : compactGraphCount * 30 + (compactGraphCount > 1 ? 2 : 0)

    implicitWidth: isVerticalPanel ? 0 : compactTotalPx
    Layout.preferredWidth: isVerticalPanel ? -1 : compactTotalPx
    Layout.minimumWidth: isVerticalPanel ? 0 : compactTotalPx
    Layout.preferredHeight: isVerticalPanel ? compactTotalPx  : -1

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
    property string activeGraph: "stats"

    // True once the user has saved the config page at least once.
    // Bound directly to the persisted flag so it updates reactively.
    property bool widgetConfigured: plasmoid.configuration.configured === true

    // Summary stats, system info, and top blocked; updated at login and every 60 s.
    property var latestSummary: null
    property var latestSystemInfo: null
    property var latestTopBlockedDomains: null
    property var latestQueryTypes: null
    property var latestUpstreams: null

    // Queries-per-minute from the most recent full history bucket.
    readonly property int recentQueriesPerMin: {
        if (!latestQueryBucketsFull || latestQueryBucketsFull.length === 0) return 0
        var last = latestQueryBucketsFull[latestQueryBucketsFull.length - 1]
        return last ? (last.forwarded || 0) + (last.cached || 0) +
                      (last.blocked || 0) + (last.other || 0) : 0
    }

    // Mirrors Pi-hole's blocking state; synced at login and on each toggle.
    property bool piholeBlocking: true
    // Seconds-since-epoch when a timed disable succeeded (0 = not tracked / re-enabled)
    property real blockingDisabledAt: 0
    // Configured disable duration in seconds (0 = indefinitely)
    property int  blockingDisableSeconds: 0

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
        Engine.UpdateChecker.start(plasmoid.metaData.version)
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
        root.lastError = ""
        root.lastErrorDetail = ""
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
        function onApiurlChanged() { if (root.startupComplete) root.restartEngine() }
        function onPasswordChanged() { if (root.startupComplete) root.restartEngine() }
        function onConfiguredChanged() { if (root.startupComplete) root.restartEngine() }
    }

    Connections {
        target: Engine.Engine
        function onBlockingStatusReceived(blocking) { root.piholeBlocking = blocking }
        function onStatsReceived(summary, systemInfo, topBlocked, queryTypes, upstreams) {
            if (summary !== null) root.latestSummary = summary
            if (systemInfo !== null) root.latestSystemInfo = systemInfo
            if (topBlocked !== null) root.latestTopBlockedDomains = topBlocked
            if (queryTypes !== null) root.latestQueryTypes = queryTypes
            if (upstreams !== null) root.latestUpstreams = upstreams
        }
        function onSystemInfoReceived(systemInfo) { root.latestSystemInfo = systemInfo }
    }

    // Called by the 1-second live timer in StatsView when the popup is open.
    function refreshSystemInfo() { Engine.Engine.refreshSystemInfo() }

    // Fires slightly after the timed disable expires to re-sync blocking state.
    // Only started when blocking is disabled with a non-zero timer.
    Timer {
        id: blockingReEnableTimer
        repeat: false
        onTriggered: {
            Engine.Engine.getDnsBlocking(result => {
                if (result.ok) {
                    root.piholeBlocking = result.blocking
                    if (result.blocking) {
                        root.blockingDisabledAt = 0
                        root.blockingDisableSeconds = 0
                    }
                }
            })
        }
    }

    function toggleBlocking() {
        const enable = !root.piholeBlocking
        const timers = [0, 10, 30, 60, 300]
        const idx = plasmoid.configuration.disableTimerIndex
        const timer  = (idx >= 0 && idx < timers.length) ? timers[idx] : 0
        Engine.Engine.setDnsBlocking(enable, enable ? 0 : timer, ok => {
            if (ok) {
                root.piholeBlocking = enable
                if (enable) {
                    root.blockingDisabledAt = 0
                    root.blockingDisableSeconds = 0
                    blockingReEnableTimer.stop()
                } else {
                    root.blockingDisabledAt = Date.now() / 1000
                    root.blockingDisableSeconds = timer
                    if (timer > 0) {
                        blockingReEnableTimer.interval = (timer + 2) * 1000
                        blockingReEnableTimer.start()
                    }
                }
            }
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
