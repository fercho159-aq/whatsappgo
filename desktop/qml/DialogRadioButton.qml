import QtQuick
import QtQuick.Controls
import org.whatsappgo

// The application's own radio, so a choice inside a dialog is drawn in the
// product's palette rather than the desktop platform's.
RadioButton {
    id: root

    implicitHeight: 32
    Accessible.name: text

    indicator: Rectangle {
        x: 0
        y: (root.height - height) / 2
        width: 16
        height: 16
        radius: 8
        color: "transparent"
        border.width: 2
        border.color: root.checked ? Theme.primary : Theme.textMuted
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: Theme.primary
            visible: root.visualFocus
        }
        Rectangle {
            anchors.centerIn: parent
            width: 8
            height: 8
            radius: 4
            visible: root.checked
            color: Theme.primary
        }
    }

    contentItem: Label {
        leftPadding: 24
        text: root.text
        color: Theme.text
        font.pixelSize: Theme.fontControl
        verticalAlignment: Text.AlignVCenter
    }

    background: null
}
