import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

// A settings line that carries a switch. The whole row toggles, the way it does
// in the PWA, rather than only the control at the end.
ItemDelegate {
    id: root

    property string description: ""
    // `checked` and `toggled` are final on AbstractButton, so the switch state
    // travels under its own name.
    property bool on: false
    signal switched(bool value)

    implicitHeight: Math.max(root.description === "" ? 44 : 56,
        titleLabel.implicitHeight + (root.description ? detailLabel.implicitHeight + 2 : 0)
        + topPadding + bottomPadding + 16)
    opacity: enabled ? 1 : 0.5
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.description: description
    Accessible.checked: on
    onClicked: root.switched(!root.on)

    background: Rectangle {
        radius: Theme.radiusSmall
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.primary
        color: root.down ? Theme.pressedRow : root.hovered ? Theme.selectedRow : "transparent"
        // A hairline above every row but the first of its card.
        Rectangle {
            visible: root.y > 0
            x: Theme.spacingMedium
            width: parent.width - 2 * x
            height: 1
            color: Theme.border
        }
    }

    contentItem: RowLayout {
        spacing: Theme.spacingMedium
        ColumnLayout {
            Layout.leftMargin: Theme.spacingMedium
            Layout.fillWidth: true
            spacing: 2
            Label {
                id: titleLabel
                Layout.fillWidth: true
                text: root.text
                textFormat: Text.PlainText
                color: Theme.text
                font.pixelSize: Theme.fontBody
                wrapMode: Text.Wrap
            }
            Label {
                id: detailLabel
                Layout.fillWidth: true
                visible: root.description !== ""
                text: root.description
                textFormat: Text.PlainText
                color: Theme.dark && root.hovered ? Theme.text : Theme.textMuted
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.Wrap
            }
        }
        Rectangle {
            Layout.rightMargin: Theme.spacingMedium
            Layout.preferredWidth: 38
            Layout.preferredHeight: 22
            radius: 11
            color: root.on ? Theme.primary : Theme.surfaceMuted
            border.width: root.on ? 0 : 1
            // The off track is the card's own shade, so its outline carries it.
            border.color: Theme.textMuted
            Rectangle {
                width: 18
                height: 18
                radius: 9
                y: 2
                x: root.on ? parent.width - width - 2 : 2
                color: root.on ? Theme.primaryText : Theme.textMuted
                Behavior on x { NumberAnimation { duration: 120 } }
            }
        }
    }
}
