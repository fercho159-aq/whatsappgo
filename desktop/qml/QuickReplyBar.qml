import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

// The CRM's quick replies: closed, one button; open, every reply as a button
// that sends it to this conversation at once, as the CRM does.
ColumnLayout {
    id: root
    objectName: "quickReplyBar"
    required property var client
    required property QuickReplies replies
    property bool opened: false
    property bool english: false
    readonly property var shown: replies.templates.filter(item => !english || Boolean(item.textEn))
    spacing: 6

    // Reads the list again each time: the CRM is where it is edited.
    function open() { opened = true; replies.refresh() }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        ChatFilterChip {
            objectName: "quickRepliesButton"
            text: "⚡ " + qsTr("Quick replies")
            selected: root.opened
            Accessible.role: Accessible.Button
            onClicked: root.opened ? root.opened = false : root.open()
        }
        BusyIndicator {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            visible: running
            running: root.replies.loading || root.replies.sendingId !== ""
        }
        Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.replies.error !== "" ? root.replies.error
                : root.replies.sendingId !== "" ? qsTr("Sending…")
                : root.opened && root.english ? qsTr("English sends the PDF and the text, without videos.") : ""
            textFormat: Text.PlainText
            color: root.replies.error !== "" ? Theme.danger : Theme.textMuted
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.Wrap
        }
        Repeater {
            model: root.opened ? ["ES", "EN"] : []
            ChatFilterChip {
                required property string modelData
                text: modelData
                selected: root.english === (modelData === "EN")
                onClicked: root.english = modelData === "EN"
            }
        }
    }
    Flow {
        Layout.fillWidth: true
        visible: root.opened
        spacing: 6
        Repeater {
            model: root.shown
            ChatFilterChip {
                required property var modelData
                objectName: "quickReply_" + modelData.templateId
                text: modelData.icon + " " + (root.english && modelData.labelEn ? modelData.labelEn : modelData.label)
                selected: root.replies.sendingId === modelData.templateId
                enabled: root.replies.sendingId === ""
                opacity: enabled || selected ? 1 : 0.5
                Accessible.role: Accessible.Button
                onClicked: root.replies.send(root.client, modelData.templateId, root.english)
            }
        }
    }
}
