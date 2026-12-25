import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

// The application's own modal, replacing Kirigami's platform dialogs: a centred
// card on a dimmed page, with the title, the body and the actions stacked the
// way WhatsApp Web stacks them.
Popup {
    id: root

    property string title
    property string subtitle
    property string acceptText: qsTr("OK")
    property string cancelText: qsTr("Cancel")
    property bool showAccept: true
    property bool showCancel: true
    property bool acceptEnabled: true
    property bool closeOnAccept: true
    // Opt-in ownership for operations whose target is the selected chat.
    property bool chatScoped: false
    property string confirmationChat: ""
    property string confirmationProfile: ""
    readonly property bool confirmationMatches: !chatScoped ||
        (confirmationChat !== "" && confirmationChat === String(backend.selectedChat.jid || "")
         && confirmationProfile === backend.profile)
    onAboutToShow: {
        if (chatScoped) {
            confirmationChat = String(backend.selectedChat.jid || "")
            confirmationProfile = backend.profile
        }
    }
    onConfirmationMatchesChanged: if (visible && !confirmationMatches) close()
    // Named so a caller's own tests and accessibility tooling can address the
    // confirming action by what it does, not by its place in the dialog.
    property string acceptName: "dialogAcceptButton"
    // A destructive confirmation puts its weight on the red action, the way
    // WhatsApp Web does for leaving, clearing and deleting.
    property bool destructive: false
    property int preferredWidth: 420
    property int preferredHeight: 0

    default property alias dialogContent: bodyColumn.data

    signal accepted()
    signal rejected()

    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    width: parent ? Math.min(parent.width - 80, preferredWidth) : preferredWidth
    height: preferredHeight > 0
        ? (parent ? Math.min(parent.height - 80, preferredHeight) : preferredHeight)
        : implicitHeight
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    function accept() {
        if (!visible || !acceptEnabled || !confirmationMatches) return
        root.accepted()
        if (closeOnAccept) root.close()
    }

    function reject() {
        root.rejected()
        root.close()
    }

    Overlay.modal: Rectangle { color: Theme.dark ? "#B3000000" : "#99000000" }

    background: Rectangle {
        radius: Theme.radiusLarge
        color: Theme.surfaceRaised
        border.color: Theme.border
        border.width: 1
    }

    contentItem: ColumnLayout {
        id: dialogContent
        spacing: 0

        // Ctrl+Enter confirms what is being written, as it sends from the
        // message box: in a field of several lines, where Enter only starts a
        // new one. A one-line field answers Enter itself, and a destructive
        // confirmation waits for its button.
        Keys.onPressed: event => {
            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    && (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))
                    && dialogContent.Window.activeFocusItem instanceof TextEdit && !root.destructive) {
                root.accept()
                event.accepted = true
            }
        }

        Label {
            objectName: "dialogTitle"
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spacingXLarge
            Layout.rightMargin: Theme.spacingXLarge
            Layout.topMargin: Theme.spacingXLarge
            visible: root.title !== ""
            text: root.title
            color: Theme.text
            font.pixelSize: Theme.fontTitle
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }

        Label {
            objectName: "dialogSubtitle"
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spacingXLarge
            Layout.rightMargin: Theme.spacingXLarge
            Layout.topMargin: root.title !== "" ? Theme.spacing : Theme.spacingXLarge
            visible: root.subtitle !== ""
            text: root.subtitle
            color: Theme.textMuted
            font.pixelSize: Theme.fontControl
            wrapMode: Text.Wrap
        }

        // Bodyless confirmations collapse to nothing rather than leaving a gap
        // between the subtitle and the actions.
        ColumnLayout {
            id: bodyColumn
            objectName: "dialogBody"
            Layout.fillWidth: true
            Layout.fillHeight: root.preferredHeight > 0
            Layout.leftMargin: Theme.spacingXLarge
            Layout.rightMargin: Theme.spacingXLarge
            Layout.topMargin: children.length > 0 ? 16 : 0
            spacing: 12
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.spacingXLarge
            Layout.topMargin: Theme.spacingLarge
            spacing: 8
            visible: root.showAccept || root.showCancel

            Item { Layout.fillWidth: true }

            AbstractButton {
                id: cancelButton
                objectName: "dialogCancelButton"
                visible: root.showCancel
                implicitWidth: Math.max(72, cancelLabel.implicitWidth + 32)
                implicitHeight: 32
                Accessible.name: root.cancelText
                onClicked: root.reject()
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: cancelButton.down ? Theme.pressedRow
                        : cancelButton.hovered ? Theme.selectedRow : Theme.surfaceMuted
                    // Dark surfaceMuted is the dialog's own fill.
                    border.width: cancelButton.visualFocus ? 2 : 1
                    border.color: cancelButton.visualFocus ? Theme.primary : Theme.border
                }
                contentItem: Label {
                    id: cancelLabel
                    text: root.cancelText
                    color: Theme.text
                    font.pixelSize: Theme.fontControl
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            AbstractButton {
                id: acceptButton
                objectName: root.acceptName
                visible: root.showAccept
                enabled: root.acceptEnabled
                implicitWidth: Math.max(72, acceptLabel.implicitWidth + 32)
                implicitHeight: 32
                Accessible.name: root.acceptText
                onClicked: root.accept()
                background: Rectangle {
                    readonly property color fill: root.destructive ? Theme.danger : Theme.primary
                    radius: Theme.radiusSmall
                    color: !acceptButton.enabled ? Theme.surfaceMuted
                        : acceptButton.down ? Qt.darker(fill, 1.2)
                        : acceptButton.hovered ? Qt.darker(fill, 1.1) : fill
                    // Outside the button: a ring of the fill's colour would not show on it.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: parent.radius + 3
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.primary
                        visible: acceptButton.visualFocus
                    }
                }
                contentItem: Label {
                    id: acceptLabel
                    text: root.acceptText
                    color: !acceptButton.enabled ? Theme.textMuted
                        : root.destructive ? Theme.dangerText : Theme.primaryText
                    font.pixelSize: Theme.fontControl
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
