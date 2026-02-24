import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

import "../code/PiHoleClient.js" as Pi

Kirigami.FormLayout {

    //
    // cfg_ properties are automatically synced with plasmoid.configuration
    // by Plasma's config dialog infrastructure.  Changing them here updates
    // plasmoid.configuration.* on Apply / OK.
    //
    property alias cfg_apiurl:   apiUrlField.text
    property alias cfg_password: passwordField.text

    // Write configured = true directly when the user opens this page.
    // Using a direct assignment instead of the cfg_ mechanism avoids a failure
    // when the key is missing from a stale installation's config/main.xml.
    Component.onCompleted: plasmoid.configuration.configured = true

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
}
