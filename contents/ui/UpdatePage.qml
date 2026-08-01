import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigami.dialogs as KirigamiDialogs
import org.kde.plasma.plasma5support as Plasma5Support

import "../code/Updater.js" as Updater

Item {
    id: updatePage

    readonly property string installedVersion: plasmoid ? plasmoid.metaData.version : ""

    // "" | "checking" | "upToDate" | "available" | "installing" | "installed" | "error"
    property string updateStatus: ""
    property string remoteVersion: ""
    property string statusMessage: ""

    //
    // --- Executable command runner ---
    // Thin wrapper around the Plasma "executable" data engine: connectSource(cmd)
    // runs cmd via a shell, onNewData reports back exit code/stdout/stderr.
    //
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        property var pendingCallback: null

        function run(cmd, callback) {
            pendingCallback = callback
            connectSource(cmd)
        }

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            const cb = pendingCallback
            pendingCallback = null
            if (cb) cb({
                exitCode: data["exit code"],
                stdout: data["stdout"],
                stderr: data["stderr"]
            })
        }
    }

    function checkForUpdates() {
        updateStatus = "checking"
        statusMessage = ""
        Updater.Updater.checkForUpdate(installedVersion, result => {
            if (!result.ok) {
                updateStatus = "error"
                statusMessage = result.error
                return
            }
            remoteVersion = result.remoteVersion
            if (result.hasUpdate) {
                updateStatus = "available"
                statusMessage = i18n("Version %1 is available (you have %2).", result.remoteVersion, installedVersion)
            } else {
                updateStatus = "upToDate"
                statusMessage = i18n("You're running the latest version (%1).", installedVersion)
            }
        })
    }

    function installUpdate() {
        const url = Updater.Updater.packageDownloadUrl(remoteVersion)
        if (!url) {
            updateStatus = "error"
            statusMessage = i18n("Could not build a download URL for version %1.", remoteVersion)
            return
        }

        updateStatus = "installing"
        statusMessage = i18n("Verifying release for version %1…", remoteVersion)

        // The package is never installed without a verified sha256 match —
        // if the checksum can't be fetched, the install is aborted rather
        // than falling back to an unverified download.
        Updater.Updater.fetchChecksum(remoteVersion, checksumResult => {
            if (!checksumResult.ok) {
                updateStatus = "error"
                statusMessage = i18n("Could not verify update integrity: %1", checksumResult.error)
                return
            }

            const cmd = Updater.Updater.buildInstallCommand(url, checksumResult.sha256)
            if (!cmd) {
                updateStatus = "error"
                statusMessage = i18n("Could not prepare the install command.")
                return
            }

            statusMessage = i18n("Downloading and verifying version %1…", remoteVersion)

            executable.run(cmd, result => {
                if (result.exitCode === 0) {
                    updateStatus = "installed"
                    statusMessage = i18n("Version %1 installed.", remoteVersion)
                    restartPromptDialog.open()
                } else if (result.exitCode === 65) {
                    updateStatus = "error"
                    statusMessage = i18n("sha256sum is required to verify updates but was not found.")
                } else if (result.exitCode === 127) {
                    updateStatus = "error"
                    statusMessage = i18n("Neither curl nor wget is available to download the update.")
                } else if (result.exitCode === 66) {
                    updateStatus = "error"
                    statusMessage = i18n("Downloaded update failed integrity verification and was not installed.")
                } else {
                    updateStatus = "error"
                    statusMessage = i18n("Install failed: %1", result.stderr || ("exit code " + result.exitCode))
                }
            })
        })
    }

    function restartPlasmaShell() {
        executable.run("kquitapp6 plasmashell; sleep 1; plasmashell --replace >/dev/null 2>&1 &", () => {})
    }

    KirigamiDialogs.PromptDialog {
        id: restartPromptDialog
        title: i18n("Restart Plasma Shell?")
        subtitle: i18n("The update has been installed. Restart Plasma Shell now to apply it, or restart it yourself later.")
        standardButtons: Kirigami.Dialog.NoButton
        customFooterActions: [
            Kirigami.Action {
                text: i18n("Restart Now")
                icon.name: "view-refresh"
                onTriggered: {
                    restartPromptDialog.close()
                    updatePage.restartPlasmaShell()
                }
            },
            Kirigami.Action {
                text: i18n("Later")
                icon.name: "dialog-cancel"
                onTriggered: restartPromptDialog.close()
            }
        ]
    }

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth // disable horizontal scrolling

        Kirigami.FormLayout {
            width: parent.width

            QQC2.Label {
                Kirigami.FormData.label: i18n("Installed version:")
                text: updatePage.installedVersion
            }

            RowLayout {
                Kirigami.FormData.label: ""
                spacing: Kirigami.Units.smallSpacing

                QQC2.Button {
                    text: i18n("Check for Updates")
                    icon.name: "view-refresh"
                    enabled: updatePage.updateStatus !== "checking" && updatePage.updateStatus !== "installing"
                    onClicked: updatePage.checkForUpdates()
                }

                QQC2.BusyIndicator {
                    visible: updatePage.updateStatus === "checking" || updatePage.updateStatus === "installing"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }

                QQC2.Button {
                    text: i18n("Install Update")
                    icon.name: "download"
                    visible: updatePage.updateStatus === "available"
                    onClicked: updatePage.installUpdate()
                }
            }

            Kirigami.InlineMessage {
                Kirigami.FormData.label: ""
                Layout.fillWidth: true
                visible: updatePage.statusMessage.length > 0
                type: {
                    if (updatePage.updateStatus === "error") return Kirigami.MessageType.Error
                    if (updatePage.updateStatus === "available") return Kirigami.MessageType.Warning
                    if (updatePage.updateStatus === "installed" || updatePage.updateStatus === "upToDate")
                        return Kirigami.MessageType.Positive
                    return Kirigami.MessageType.Information
                }
                text: updatePage.statusMessage
            }
        }
    }
}
