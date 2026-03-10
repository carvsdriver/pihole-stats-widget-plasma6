import QtQuick 2.15

Item {
    property string cardColor: "#333333"
    property string title: ""
    property string value: "—"
    property string subtitle: ""

    Rectangle {
        anchors.fill: parent
        color: cardColor
        radius: 4

        Column {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 2

            Text {
                text: title
                color: "white"
                font.pixelSize: 10
                font.bold: true
                opacity: 0.75
                width: parent.width
                elide: Text.ElideRight
            }

            Text {
                text: value
                color: "white"
                font.pixelSize: 22
                font.bold: true
                width: parent.width
                elide: Text.ElideRight
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12
            }

            Text {
                text: subtitle
                color: "white"
                font.pixelSize: 9
                opacity: 0.75
                visible: subtitle !== ""
                width: parent.width
                elide: Text.ElideRight
            }
        }
    }
}
