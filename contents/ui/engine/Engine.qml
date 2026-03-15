pragma Singleton
import QtQuick 2.15
import "../../code/DataModel.js" as Data

Item {
    id: engine
    width: 0
    height: 0

    property var onUpdateCallback: null

    signal blockingStatusReceived(bool blocking)
    signal statsReceived(var summary, var systemInfo, var topBlocked, var queryTypes, var upstreams)
    signal systemInfoReceived(var systemInfo)

    Timer {
        id: minuteSyncTimer
        repeat: false
        onTriggered: {
            refreshTimer.start()
            if (engine.onUpdateCallback) Data.refreshIncremental(engine.onUpdateCallback)
            engine.refreshStats()
        }
    }

    Timer {
        id: refreshTimer
        interval: 60000
        repeat: true
        onTriggered: {
            if (engine.onUpdateCallback) Data.refreshIncremental(engine.onUpdateCallback)
            engine.refreshStats()
        }
    }

    function refreshStats() {
        Data.getSummary(summaryResult => {
            Data.getSystemInfo(sysResult => {
                Data.getTopBlockedDomains(topResult => {
                    Data.getQueryTypes(qtResult => {
                        Data.getUpstreams(upResult => {
                            engine.statsReceived(
                                summaryResult.ok ? summaryResult.data : null,
                                sysResult.ok ? sysResult.data : null,
                                topResult.ok ? topResult.data : null,
                                qtResult.ok ? qtResult.data : null,
                                upResult.ok ? upResult.data : null
                            )
                        })
                    })
                })
            })
        })
    }

    // Lightweight refresh — only system info. Used by the 1-second live timer
    // in the stats view so we don't re-fetch the full summary every second.
    function refreshSystemInfo() {
        Data.getSystemInfo(result => {
            if (result.ok) engine.systemInfoReceived(result.data)
        })
    }

    function getDnsBlocking(callback) {
        Data.getDnsBlocking(callback)
    }

    // enabled=true → re-enable; enabled=false → disable for `timer` seconds
    function setDnsBlocking(enabled, timer, callback) {
        Data.setDnsBlocking(enabled, timer, ok => {
            if (ok) engine.blockingStatusReceived(enabled)
            if (callback) callback(ok)
        })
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

            engine.refreshStats()

            Data.getDnsBlocking(result => {
                if (result.ok) engine.blockingStatusReceived(result.blocking)
            })

            minuteSyncTimer.interval = Data.msUntilNextMinute()
            minuteSyncTimer.start()
        })
    }
}