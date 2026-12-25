import QtQuick
import QtQuick.Controls
import org.whatsappgo

// The application's own field for dialogs and pickers: the same rounded, borderless
// input the composer and the chat search use, instead of the platform style.
TextField {
    id: root

    property bool search: false

    implicitHeight: 36
    leftPadding: root.search ? 36 : Theme.spacingMedium
    rightPadding: Theme.spacingMedium
    color: Theme.text
    placeholderTextColor: Theme.textMuted
    font.pixelSize: Theme.fontControl
    selectByMouse: true
    Accessible.name: placeholderText

    background: Rectangle {
        radius: Theme.radiusMedium
        color: Theme.input
        border.width: root.activeFocus ? 2 : 1
        border.color: root.activeFocus ? Theme.primary : Theme.border
    }

    TintedIcon {
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        visible: root.search
        source: Qt.resolvedUrl("icons/search.svg")
        tint: Theme.textMuted
    }
}
