import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

import "engine" as Engine

PlasmoidItem {
    id: root

    //
    // Latest data streams from DataModel
    //
    property var latestQueryBucketsCompact: null
    property var latestQueryBucketsFull: null

    //
    // Reactive error state (SessionManager updates these via plasmoidRef)
    //
    property string lastError: ""
    property string lastErrorDetail: ""

    preferredRepresentation: compactRepresentation

    //
    // --- Unified update handler ---
    //
    function updateBuckets(data) {
        latestQueryBucketsCompact = data.queryBucketsCompact
        latestQueryBucketsFull = data.queryBucketsFull

        console.log("[main] updateBuckets:",
                    "compact =", latestQueryBucketsCompact.length,
                    "full =", latestQueryBucketsFull.length)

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
    // --- Startup sequence ---
    //
    Component.onCompleted: {
        Engine.Engine.start(
            plasmoid.configuration.apiurl,
            plasmoid.configuration.password,
            updateBuckets,
            plasmoid,
            root
        )
    }

    //
    // When Plasma recreates the compact representation
    //
    onCompactRepresentationItemChanged: {
        console.log("[main] compactRepresentationItem changed:",
                    root.compactRepresentationItem)

        if (root.compactRepresentationItem &&
            latestQueryBucketsCompact &&
            latestQueryBucketsCompact.length > 0) {

            root.compactRepresentationItem.updateQueryBuckets(
                latestQueryBucketsCompact
            )
        }
    }

    //
    // When Plasma recreates the full representation
    //
    onFullRepresentationItemChanged: {
        console.log("[main] fullRepresentationItem changed:",
                    root.fullRepresentationItem)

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
