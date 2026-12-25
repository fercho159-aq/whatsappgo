import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

Rectangle {
    id: root

    property var chats: []
    signal closeRequested()
    signal chatSelected(string jid, string title)
    signal phoneRequested(string phone)
    signal groupRequested()
    signal communityRequested()
    signal unavailableRequested(string feature)

    readonly property var filteredChats: {
        const needle = searchField.text.trim().toLowerCase()
        if (!needle)
            return root.chats
        const result = []
        for (let i = 0; i < root.chats.length; ++i) {
            const chat = root.chats[i]
            const haystack = (String(chat.title || "") + " " + String(chat.jid || "")).toLowerCase()
            if (haystack.indexOf(needle) >= 0)
                result.push(chat)
        }
        return result
    }

    function displayTitle(chat) {
        const jid = String(chat.jid || "")
        const local = jid.indexOf("@") >= 0 ? jid.slice(0, jid.indexOf("@")) : jid
        const title = String(chat.title || "")
        if (title && title !== local && title !== jid)
            return title
        if (jid.endsWith("@s.whatsapp.net"))
            return "+" + local
        return jid.endsWith("@g.us") ? qsTr("Group") : qsTr("Contact · %1").arg(local.slice(-4))
    }

    color: Theme.navigation
    border.color: Theme.border

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                ThemedToolButton {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    iconSource: "back.svg"
                    iconSize: 22
                    Accessible.name: qsTr("Back to chats")
                    onClicked: root.closeRequested()
                    background: Rectangle {
                        radius: width / 2
                        color: parent.down ? Theme.navigationPressed : parent.hovered || parent.activeFocus ? Theme.navigationHover : "transparent"
                        border.width: parent.activeFocus ? 2 : 0
                        border.color: Theme.primary
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("New chat")
                    color: Theme.text
                    font.pixelSize: Theme.fontLargeTitle
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.border
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.topMargin: 14
                anchors.bottomMargin: 14
                radius: Theme.radiusMedium
                color: Theme.input
                border.width: searchField.activeFocus ? 2 : 0
                border.color: Theme.primary

                TintedIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: Qt.resolvedUrl("icons/search.svg")
                    tint: Theme.icon
                }

                TextField {
                    id: searchField
                    anchors.fill: parent
                    leftPadding: 36
                    rightPadding: 12
                    topPadding: 0
                    bottomPadding: 0
                    verticalAlignment: TextInput.AlignVCenter
                    placeholderText: qsTr("Search name or number")
                    color: Theme.text
                    font.pixelSize: Theme.fontControl
                    Accessible.name: qsTr("Search contacts")
                    background: Item {}
                    Keys.onEscapePressed: root.closeRequested()
                }
            }
        }

        ListView {
            id: contactsList
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            model: root.filteredChats
            clip: true
            reuseItems: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: OverlayScrollBar {}

            header: Column {
                width: contactsList.width

                Repeater {
                    model: [
                        { title: qsTr("New group"), icon: "group-add.svg", action: "group" },
                        { title: qsTr("New contact"), icon: "user-add.svg", action: "contact" },
                        { title: qsTr("New community"), icon: "communities.svg", action: "community" }
                    ]

                    ItemDelegate {
                        required property var modelData
                        objectName: "newChatAction_" + modelData.action
                        width: contactsList.width
                        height: 64
                        leftPadding: 8
                        rightPadding: 12
                        hoverEnabled: true
                        background: Rectangle {
                            radius: Theme.radiusMedium
                            color: parent.down ? Theme.navigationPressed : parent.hovered || parent.activeFocus ? Theme.navigationHover : "transparent"
                            border.width: parent.activeFocus ? 2 : 0
                            border.color: Theme.primary
                        }
                        contentItem: RowLayout {
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 49
                                Layout.preferredHeight: 49
                                radius: width / 2
                                color: Theme.primary
                                TintedIcon {
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    source: modelData.icon
                                    tint: Theme.primaryText
                                }
                            }
                            Label {
                                Layout.fillWidth: true
                                text: modelData.title
                                color: Theme.text
                                font.pixelSize: Theme.fontBody
                                font.weight: Font.Medium
                            }
                        }
                        Accessible.name: modelData.title
                        onClicked: {
                            if (modelData.action === "contact") {
                                phoneEditor.visible = true
                                phoneField.forceActiveFocus()
                            } else if (modelData.action === "group") {
                                root.groupRequested()
                            } else if (modelData.action === "community") {
                                forceActiveFocus(Qt.MouseFocusReason)
                                root.communityRequested()
                            } else {
                                root.unavailableRequested(modelData.title)
                            }
                        }
                    }
                }

                Rectangle {
                    id: phoneEditor
                    width: parent.width
                    height: visible ? 56 : 0
                    visible: false
                    color: "transparent"
                    clip: true
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 0
                        anchors.rightMargin: 0
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: Theme.radiusMedium
                            color: Theme.input
                            border.width: phoneField.activeFocus ? 2 : 1
                            border.color: phoneField.activeFocus ? Theme.primary : Theme.border
                            TextField {
                                id: phoneField
                                anchors.fill: parent
                                leftPadding: 12
                                rightPadding: 12
                                topPadding: 0
                                bottomPadding: 0
                                verticalAlignment: TextInput.AlignVCenter
                                placeholderText: qsTr("International phone number")
                                inputMethodHints: Qt.ImhDialableCharactersOnly
                                color: Theme.text
                                font.pixelSize: Theme.fontControl
                                background: Item {}
                                Accessible.name: qsTr("Phone number in international format")
                                onAccepted: if (text.trim()) root.phoneRequested(text.trim())
                            }
                        }
                        Button {
                            Layout.preferredWidth: 72
                            Layout.preferredHeight: 36
                            text: qsTr("Chat")
                            enabled: Boolean(phoneField.text.trim())
                            contentItem: Label {
                                text: parent.text
                                color: parent.enabled ? Theme.primaryText : Theme.textMuted
                                font.pixelSize: Theme.fontControl
                                font.weight: Font.DemiBold
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: Theme.radiusMedium
                                color: parent.enabled ? Theme.primary : Theme.surfaceMuted
                                opacity: parent.down ? 0.8 : parent.hovered ? 0.9 : 1
                                // Outside the button: a ring of the fill's colour would not show on it.
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    radius: parent.radius + 3
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Theme.primary
                                    visible: parent.parent.visualFocus
                                }
                            }
                            onClicked: root.phoneRequested(phoneField.text.trim())
                        }
                    }
                }

                Label {
                    width: parent.width
                    height: 36
                    leftPadding: 8
                    text: qsTr("Contacts and recent chats")
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontSmall
                    font.weight: Font.DemiBold
                    verticalAlignment: Text.AlignVCenter
                }
            }

            delegate: ItemDelegate {
                required property var modelData
                id: contactDelegate
                width: contactsList.width
                height: 72
                leftPadding: 8
                rightPadding: 12
                hoverEnabled: true
                background: Rectangle {
                    radius: Theme.radiusMedium
                    color: parent.down ? Theme.navigationPressed : parent.hovered || parent.activeFocus ? Theme.navigationHover : "transparent"
                    border.width: parent.activeFocus ? 2 : 0
                    border.color: Theme.primary
                }
                contentItem: RowLayout {
                    spacing: 12
                    Avatar {
                        Layout.preferredWidth: 49
                        Layout.preferredHeight: 49
                        diameter: 49
                        fill: contactDelegate.down ? Theme.surface : Theme.avatar
                        title: root.displayTitle(modelData)
                        source: Theme.fileUrl(modelData.avatar_path)
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2
                        Label {
                            Layout.fillWidth: true
                            text: root.displayTitle(modelData)
                            color: Theme.text
                            font.pixelSize: Theme.fontBody
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.is_group ? qsTr("Group") : (modelData.last_message || qsTr("WhatsApp contact"))
                            color: contactDelegate.down ? Theme.text : Theme.textMuted
                            font.pixelSize: Theme.fontControl
                            elide: Text.ElideRight
                        }
                    }
                }
                Accessible.name: root.displayTitle(modelData)
                onClicked: root.chatSelected(modelData.jid, root.displayTitle(modelData))
            }

            Label {
                anchors.centerIn: parent
                visible: contactsList.count === 0
                text: qsTr("No matching contacts")
                color: Theme.textMuted
            }
        }
    }
}
