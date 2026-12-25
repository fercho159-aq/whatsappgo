import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

// A settings line whose value is one of a short list, shown as the PWA shows
// them: the current answer on the right, a menu of the rest on press.
ItemDelegate {
    id: root

    property var choices: []
    property var choiceLabels: []
    property string value: ""
    property string emptyValueLabel: qsTr("Unknown")
    signal choiceSelected(string choice)

    implicitHeight: 44
    opacity: enabled ? 1 : 0.5
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: valueLabel
    onClicked: choiceMenu.toggleUnder(root)

    readonly property string valueLabel: {
        for (let i = 0; i < root.choices.length; ++i) {
            if (String(root.choices[i]) === root.value)
                return String(root.choiceLabels[i])
        }
        return root.value === "" ? root.emptyValueLabel : root.value
    }

    background: Rectangle {
        color: root.down ? Theme.pressedRow : root.hovered ? Theme.selectedRow : "transparent"
        radius: Theme.radiusSmall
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
        Label {
            Layout.leftMargin: Theme.spacingMedium
            Layout.fillWidth: true
            text: root.text
            color: Theme.text
            font.pixelSize: Theme.fontBody
            elide: Text.ElideRight
        }
        Label {
            objectName: "settingsChoiceValue"
            text: root.valueLabel
            color: Theme.dark && root.hovered ? Theme.text : Theme.textMuted
            font.pixelSize: Theme.fontControl
        }
        TintedIcon {
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            Layout.leftMargin: -Theme.spacing
            Layout.rightMargin: Theme.spacingMedium
            source: Qt.resolvedUrl("icons/chevron-down.svg")
            tint: Theme.dark && root.hovered ? Theme.text : Theme.textMuted
        }
    }

    WhatsAppMenuPopup {
        id: choiceMenu
        objectName: "settingsChoiceMenu"
        parent: Overlay.overlay
        width: 240
        anchorItem: root
        anchorOffsetX: -20

        Repeater {
            model: root.choices
            WhatsAppMenuItem {
                required property string modelData
                required property int index
                text: String(root.choiceLabels[index])
                checkable: true
                checked: modelData === root.value
                onClicked: {
                    choiceMenu.close()
                    if (modelData !== root.value)
                        root.choiceSelected(modelData)
                }
            }
        }
    }
}
