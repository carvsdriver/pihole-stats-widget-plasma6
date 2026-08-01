pragma Singleton
import QtQuick
import org.kde.notification
import "../../code/Updater.js" as Updater

// Checks Bitbucket for a newer released version once at startup and once a
// day thereafter, and raises a desktop notification when one is found.
// Installing remains a manual, explicit action on the widget's Updates
// config page — this singleton only ever checks and notifies.
Item {
    id: updateChecker

    readonly property int dailyIntervalMs: 24 * 60 * 60 * 1000

    property string installedVersion: ""
    property bool started: false

    Notification {
        id: notification
        componentName: "plasma_workspace"
        eventId: "notification"
        title: i18n("Pi-hole Widget update available")
        iconName: "system-software-update"
    }

    Timer {
        id: startupTimer
        // Delayed so the initial update check doesn't compete with the
        // engine's own startup network calls.
        interval: 5000
        repeat: false
        onTriggered: updateChecker.check()
    }

    Timer {
        id: dailyTimer
        interval: updateChecker.dailyIntervalMs
        repeat: true
        onTriggered: updateChecker.check()
    }

    function start(version) {
        if (updateChecker.started) return
        updateChecker.started = true
        updateChecker.installedVersion = version
        startupTimer.start()
        dailyTimer.start()
    }

    function check() {
        if (!updateChecker.installedVersion) return
        Updater.Updater.checkForUpdate(updateChecker.installedVersion, result => {
            if (result.ok && result.hasUpdate) {
                notification.text = i18n(
                    "Version %1 is available (you have %2). Open the widget's Updates settings to install it.",
                    result.remoteVersion, updateChecker.installedVersion
                )
                notification.sendEvent()
            }
        })
    }
}
