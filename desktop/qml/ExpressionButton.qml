import QtQuick
import QtQuick.Controls
import org.whatsappgo

Button {
    id: control
    property bool primary: false
    implicitHeight: 32
    implicitWidth: Math.max(80, label.implicitWidth + 28)
    padding: 8
    font.pixelSize: Theme.fontControl
    opacity: enabled ? 1 : 0.5
    contentItem: Label {
        id: label
        text: control.text
        font: control.font
        color: control.primary ? Theme.primaryText : control.checked ? Theme.primary : Theme.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: Theme.radiusSmall
        color: control.primary ? Qt.darker(Theme.primary, control.down ? 1.2 : control.hovered ? 1.1 : 1)
            : control.down ? Theme.pressedRow : control.checked ? Theme.selectedRow
            : control.hovered ? Theme.hoverRow : "transparent"
        border.color: control.activeFocus || control.checked ? Theme.primary : Theme.border
        border.width: control.activeFocus && !control.primary ? 2 : 1
        // Outside the button: a ring of the fill's colour would not show on it.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 2
            border.color: Theme.primary
            visible: control.primary && control.activeFocus
        }
    }
}
