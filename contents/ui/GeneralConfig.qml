import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

import "../code/PiHoleClient.js" as Pi

Item {

    //
    // cfg_ properties are automatically synced with plasmoid.configuration
    // by Plasma's config dialog infrastructure.  Changing them here updates
    // plasmoid.configuration.* on Apply / OK.
    //
    property alias cfg_apiurl: apiUrlField.text
    property alias cfg_password: passwordField.text
    property alias cfg_showQueryGraph: queryGraphCheck.checked
    property alias cfg_showClientGraph: clientGraphCheck.checked
    property alias cfg_showFullView: fullViewCheck.checked
    property alias cfg_compactShowIcon: showIconCheck.checked
    property alias cfg_disableTimerIndex: disableTimerCombo.currentIndex
    property alias cfg_fullviewMode: fullviewModeCombo.currentIndex

    // Write configured = true directly when the user opens this page.
    // Using a direct assignment instead of the cfg_ mechanism avoids a failure
    // when the key is missing from a stale installation's config/main.xml.
    Component.onCompleted: plasmoid.configuration.configured = true

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth  // disable horizontal scrolling

        Kirigami.FormLayout {
            width: parent.width

            Kirigami.Separator {
                Kirigami.FormData.label: i18n("API Configuration")
                Kirigami.FormData.isSection: true
            }

            QQC2.TextField {
                id: apiUrlField
                Kirigami.FormData.label: i18n("API URL:")
                placeholderText: "http://pi.hole/api"
                inputMethodHints: Qt.ImhUrlCharactersOnly
            }

            QQC2.TextField {
                id: passwordField
                Kirigami.FormData.label: i18n("Password:")
                placeholderText: i18n("Leave empty if not required")
                echoMode: TextInput.Password
            }

            QQC2.Button {
                id: testButton
                Kirigami.FormData.label: ""
                text: "Test Connection"
                icon.name: "network-connect"

                onClicked: {
                    testButton.enabled = false
                    testStatus.visible = true
                    testStatus.type = Kirigami.MessageType.Information
                    testStatus.text = "Testing connection…"

                    Pi.PiHoleClient.testConnection(apiUrlField.text,
                        passwordField.text,
                        function(result) {
                            testButton.enabled = true
                            if (result.ok) {
                                testStatus.type = Kirigami.MessageType.Positive
                                testStatus.text = result.message
                            } else {
                                testStatus.type = Kirigami.MessageType.Error
                                testStatus.text = "Connection failed: " + result.error
                            }
                        }
                    )
                }
            }

            Kirigami.InlineMessage {
                id: testStatus
                visible: false
                showCloseButton: true
                Layout.preferredWidth: 200
            }

            Kirigami.Separator {
                Kirigami.FormData.label: i18n("Display Configuration")
                Kirigami.FormData.isSection: true
            }

            QQC2.CheckBox {
                id: showIconCheck
                Kirigami.FormData.label: i18n("Compact view:")
                text: i18n("Show icon instead of graphs")
            }

            QQC2.CheckBox {
                id: fullViewCheck
                Kirigami.FormData.label: i18n("On click:")
                text: i18n("Show full view graphs")
            }

            QQC2.CheckBox {
                id: queryGraphCheck
                Kirigami.FormData.label: i18n("Compact graphs:")
                text: i18n("Query graph")
                enabled: !showIconCheck.checked
                onCheckedChanged: { if (!checked && !clientGraphCheck.checked) checked = true }
            }

            QQC2.CheckBox {
                id: clientGraphCheck
                Kirigami.FormData.label: ""
                text: i18n("Client graph")
                enabled: !showIconCheck.checked
                onCheckedChanged: { if (!checked && !queryGraphCheck.checked) checked = true }
            }

            Kirigami.Separator {
                Kirigami.FormData.label: i18n("Full View")
                Kirigami.FormData.isSection: true
            }

            QQC2.ComboBox {
                id: fullviewModeCombo
                Kirigami.FormData.label: i18n("Full view mode:")
                model: [i18n("Graphs"), i18n("Stats Dashboard")]
            }

            Kirigami.Separator {
                Kirigami.FormData.label: i18n("Blocking")
                Kirigami.FormData.isSection: true
            }

            QQC2.ComboBox {
                id: disableTimerCombo
                Kirigami.FormData.label: i18n("Disable duration:")
                model: [i18n("Indefinitely"), i18n("10 seconds"), i18n("30 seconds"), i18n("60 seconds"), i18n("5 minutes")]
            }
        }
    }
}
