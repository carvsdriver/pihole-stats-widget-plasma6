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
    // Value = 2 × (compactBars × (compactBarWidth + compactBarGap)) + 2
    //       = 2 × (6 × 5) + 2 = 62 px
    implicitWidth:         62
    Layout.preferredWidth: 62
    Layout.minimumWidth:   62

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
         *
        if (fullRepresentationItem &&
            fullRepresentationItem.updateClientBucketsFull) {

            fullRepresentationItem.updateClientBucketsFull(
                latestClientBucketsFull
            )
        }
        */
     }

    //
    // --- Startup sequence ---
    //
    Component.onCompleted: {
        Engine.Engine.start(
            plasmoid.configuration.apiurl,
            plasmoid.configuration.password,
            updateGraphs,
            plasmoid,
            root
        )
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
