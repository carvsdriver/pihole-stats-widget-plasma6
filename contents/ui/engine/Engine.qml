pragma Singleton
import QtQuick 2.15
import "../../code/DataModel.js" as Data

Item {
    id: engine
    width: 0
    height: 0

    property var onUpdateCallback: null

    Timer {
        id: minuteSyncTimer
        repeat: false
        onTriggered: {
            refreshTimer.start()
            Data.refreshIncremental(engine.onUpdateCallback)
        }
    }

    Timer {
        id: refreshTimer
        interval: 60000
        repeat: true
        onTriggered: {
            Data.refreshIncremental(engine.onUpdateCallback)
        }
    }

    function restart(apiUrl, password, onUpdate, plasmoidObj, rootItem) {
        console.log("[engine] Restarting engine with new credentials")
        minuteSyncTimer.stop()
        refreshTimer.stop()
        Data.forceReset()
        start(apiUrl, password, onUpdate, plasmoidObj, rootItem)
    }

    function start(apiUrl, password, onUpdate, plasmoidObj, rootItem) {
        console.log("[engine] Starting engine")

        // 1. Set plasmoid reference FIRST
        Data.setPlasmoid(plasmoidObj)

        // 2. Set root item for reactive error state
        Data.setRootItem(rootItem)

        // 3. Configure SessionManager
        Data.setCredentials(apiUrl, password)

        // 4. Store callback
        engine.onUpdateCallback = onUpdate

        // 5. Now safe to start session
        Data.startSession(() => {
            console.log("[engine] Session ready → loading initial buckets")

            Data.loadInitial(engine.onUpdateCallback)

            minuteSyncTimer.interval = Data.msUntilNextMinute()
            minuteSyncTimer.start()
        })
    }
}