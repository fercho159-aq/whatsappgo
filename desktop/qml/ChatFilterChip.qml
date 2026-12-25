import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import org.whatsappgo

// Fully styled here: avoid platform-generated Alt-letter mnemonics competing
// with the application's explicit conversation shortcuts.
T.Button {
    id: root
    property bool selected: false

    implicitHeight: 32
    implicitWidth: Math.max(32, contentItem.implicitWidth + 24)
    leftPadding: 12
    rightPadding: 12
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    checkable: true
    checked: selected
    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Accessible.checked: checked

    contentItem: Label {
        text: root.text
        color: root.selected ? Theme.primaryContainerText : root.down || root.hovered ? Theme.text : Theme.textMuted
        // The filled pill marks the selection; the weight does not change.
        font.pixelSize: Theme.fontControl
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideNone
    }

    background: Rectangle {
        radius: height / 2
        color: root.selected
            ? Theme.primaryContainer
            : root.down ? Theme.navigationPressed
            : root.hovered ? Theme.navigationSelected
            : Theme.navigationHover
        border.width: root.activeFocus ? 2 : 0
        border.color: Theme.primary
    }
}
