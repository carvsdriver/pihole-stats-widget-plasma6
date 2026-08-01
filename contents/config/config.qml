import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Configuration Options")
        icon: "network-connect"
        source: "GeneralConfig.qml"
    }
    ConfigCategory {
        name: i18n("Updates")
        icon: "system-software-update"
        source: "UpdatePage.qml"
    }
}
