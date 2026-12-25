import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

// One line in the settings tree: an icon, a label, an optional value or button
// on the right, and a whole-row press.
ItemDelegate {
    id: root

    property url iconSource
    property string trailingText: ""
    property string actionText: ""
    property bool destructive: false
    property string description: ""
    property bool showChevron: false
    signal actionClicked()

    implicitHeight: Math.max(description ? 56 : 44, contentItem.implicitHeight + 16)
    enabled: true
    opacity: enabled ? 1 : 0.5
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: description

    background: Rectangle {
        radius: Theme.radiusSmall
        color: root.down ? Theme.pressedRow : root.hovered ? Theme.selectedRow : "transparent"
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.primary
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
        TintedIcon {
            Layout.leftMargin: Theme.spacingMedium
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            visible: root.iconSource.toString() !== ""
            source: root.iconSource
            tint: root.destructive ? Theme.danger : Theme.icon
        }
        ColumnLayout {
            Layout.leftMargin: root.iconSource.toString() !== "" ? 0 : Theme.spacingMedium
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2
            Label {
                Layout.fillWidth: true
                text: root.text
                textFormat: Text.PlainText
                color: root.destructive ? Theme.danger : Theme.text
                font.pixelSize: Theme.fontBody
                wrapMode: Text.Wrap
            }
            Label {
                Layout.fillWidth: true
                visible: root.description !== ""
                text: root.description
                textFormat: Text.PlainText
                color: Theme.dark && root.hovered ? Theme.text : Theme.textMuted
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.Wrap
            }
        }
        Label {
            visible: root.trailingText !== ""
            text: root.trailingText
            color: Theme.dark && root.hovered ? Theme.text : Theme.textMuted
            font.pixelSize: Theme.fontControl
        }
        AbstractButton {
            id: action
            objectName: "settingsRowAction"
            visible: root.actionText !== ""
            Layout.rightMargin: Theme.spacingMedium
            implicitWidth: actionLabel.implicitWidth + 28
            implicitHeight: 32
            Accessible.name: root.actionText
            onClicked: root.actionClicked()
            background: Rectangle {
                radius: Theme.radiusSmall
                color: action.down ? Theme.pressedRow : action.hovered ? Theme.hoverRow : "transparent"
                border.width: action.visualFocus ? 2 : 1
                border.color: action.visualFocus ? Theme.primary : Theme.border
            }
            contentItem: Label {
                id: actionLabel
                text: root.actionText
                color: Theme.primary
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        Item {
            visible: root.actionText === "" && !root.showChevron
            Layout.rightMargin: Theme.spacingMedium
            Layout.preferredWidth: 0
        }
        TintedIcon {
            visible: root.showChevron
            Layout.rightMargin: Theme.spacingMedium
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            source: Qt.resolvedUrl("icons/chevron-right.svg")
            tint: Theme.iconMuted
        }
    }
}
