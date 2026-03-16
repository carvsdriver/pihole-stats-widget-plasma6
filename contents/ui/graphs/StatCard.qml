import QtQuick 2.15

Item {
    property string cardColor: "#333333"
    property string title: ""
    property string value: "—"
    property string subtitle: ""

    implicitHeight: cardContent.implicitHeight + 16

    Rectangle {
        anchors.fill: parent
        color: cardColor
        radius: 4

        Column {
            id: cardContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: title
                color: "white"
                font.pixelSize: 12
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
                font.pixelSize: 10
                opacity: 0.75
                visible: subtitle !== ""
                width: parent.width
                elide: Text.ElideRight
            }
        }
    }
}
