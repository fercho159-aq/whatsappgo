import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.whatsappgo

RowLayout {
    id: root
    objectName: "featureSection"

    required property string section
    property real listWidth: 360
    spacing: 0
    property string searchText: ""
    readonly property var filteredModel: {
        const query = searchText.trim().toLocaleLowerCase()
        if (!query) return sectionModel
        return sectionModel.filter(row => [row.name, row.description, row.peer_name, row.peer_jid,
            row.sender_name, row.sender_jid, row.body, row.result,
            section === "calls" ? (row.video ? qsTr("Video") : qsTr("Voice")) : ""]
            .map(value => String(value || "")).join(" ").toLocaleLowerCase().indexOf(query) >= 0)
    }
    onSectionChanged: sectionSearch.clear()
    Connections { target: backend; function onProfileChanged() { sectionSearch.clear() } }
    CommunityDetailsDialog { id: communityDetails; client: backend }

    readonly property string sectionTitle: {
        switch (section) {
        case "status": return qsTr("Status")
        case "calls": return qsTr("Calls")
        case "channels": return qsTr("Channels")
        case "communities": return qsTr("Communities")
        case "profile": return qsTr("Profile")
        default: return ""
        }
    }
    // Only the sections this component draws have empty-state artwork. A section
    // it never shows, such as the media library, must not ask the icon provider
    // for a name that is not bundled while the binding passes through it.
    readonly property string emptyIcon: {
        switch (section) {
        case "status": return "status"
        case "calls": return "calls"
        case "channels": return "channels"
        case "communities": return "communities"
        case "profile": return "profile"
        default: return ""
        }
    }
    readonly property var sectionModel: {
        switch (section) {
        case "status": return backend.statusUpdates
        case "calls": return backend.callLogs
        case "channels": return backend.channels
        case "communities": return backend.communities
        default: return []
        }
    }
    readonly property string emptyTitle: {
        switch (section) {
        case "status": return qsTr("Share status updates")
        case "calls": return qsTr("Your call history")
        case "channels": return qsTr("Stay updated with channels")
        case "communities": return qsTr("Keep communities organized")
        case "profile": return qsTr("WhatsAppGo for %1").arg(Theme.platformName)
        default: return ""
        }
    }
    readonly property string emptyDescription: {
        switch (section) {
        case "status": return qsTr("Recent status photos and messages received by the daemon appear here.")
        case "calls": return qsTr("Synced voice and video call records appear here. Placing calls is not supported by the protocol library yet.")
        case "channels": return qsTr("Channels you follow are loaded directly from WhatsApp.")
        case "communities": return qsTr("Communities associated with your joined groups appear here.")
        case "profile": return qsTr("Your linked-device identity and application preferences are available on this computer.")
        default: return ""
        }
    }

    // A channel or community description carries its own line breaks, and rich
    // text honours them however the label is elided, so the row collapses them
    // before showing one line of it.
    function oneLine(text) {
        return String(text || "").replace(/\s+/g, " ").trim()
    }

    signal createChannelRequested()
    signal followChannelRequested()
    signal createCommunityRequested()
    signal channelRequested(string jid, string name)

    function jidLabel(jid) {
        const value = String(jid || "")
        const local = (value.indexOf("@") >= 0 ? value.slice(0, value.indexOf("@")) : value).replace(/:[0-9]+$/, "")
        return value.endsWith("@s.whatsapp.net") ? "+" + local : qsTr("Contact · %1").arg(local.slice(-4))
    }

    Rectangle {
        Layout.preferredWidth: root.listWidth
        Layout.fillHeight: true
        color: Theme.navigation

        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: Theme.border
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                Layout.leftMargin: 16
                Layout.rightMargin: 8
                Label {
                    Layout.fillWidth: true
                    text: root.sectionTitle
                    color: Theme.text
                    font.pixelSize: Theme.fontLargeTitle
                    font.weight: Font.DemiBold
                }
                ThemedToolButton {
                    id: sectionAddButton
                    objectName: "featureSectionAddButton"
                    visible: root.section === "channels" || root.section === "communities"
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    iconSource: Qt.resolvedUrl("icons/plus.svg")
                    iconSize: 18
                    Accessible.name: root.section === "channels"
                        ? qsTr("New channel or follow one") : qsTr("New community")
                    onClicked: {
                        if (root.section === "communities") {
                            root.createCommunityRequested()
                            return
                        }
                        sectionAddMenu.toggleUnder(sectionAddButton)
                    }
                    background: Rectangle {
                        radius: width / 2
                        color: parent.down ? Theme.navigationPressed : parent.hovered ? Theme.navigationHover : "transparent"
                        border.width: parent.visualFocus ? 2 : 0
                        border.color: Theme.primary
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: Accessible.name
                }
            }

            Rectangle {
                visible: root.section !== "profile"
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                color: "transparent"
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: Theme.spacing
                    anchors.rightMargin: Theme.spacing
                    height: 36
                    radius: Theme.radiusMedium
                    color: Theme.input
                    border.width: sectionSearch.activeFocus ? 2 : 1
                    border.color: sectionSearch.activeFocus ? Theme.primary : Theme.border
                    TintedIcon {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        source: "search.svg"
                        tint: Theme.icon
                    }
                    TextField {
                        id: sectionSearch
                        objectName: "featureSectionSearch"
                        anchors.fill: parent
                        leftPadding: 34
                        rightPadding: 12
                        topPadding: 0
                        bottomPadding: 0
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Theme.fontControl
                        placeholderText: qsTr("Search")
                        color: Theme.text
                        background: Item {}
                        selectByMouse: true
                        Accessible.name: qsTr("Search %1").arg(root.sectionTitle)
                        onTextChanged: root.searchText = text
                    }
                }
            }

            ListView {
                id: featureList
                objectName: "featureSectionList"
                visible: root.section !== "profile"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                model: root.filteredModel
                clip: true
                reuseItems: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: OverlayScrollBar {}
                delegate: ItemDelegate {
                    required property var modelData
                    id: featureRow
                    width: ListView.view.width
                    height: 72
                    leftPadding: 8
                    rightPadding: 8
                    background: Rectangle {
                        radius: Theme.radiusMedium
                        color: parent.down ? Theme.navigationPressed : parent.hovered ? Theme.navigationHover : "transparent"
                        border.width: parent.visualFocus ? 2 : 0
                        border.color: Theme.primary
                    }
                    contentItem: RowLayout {
                        spacing: 12
                        Avatar {
                            Layout.preferredWidth: 49
                            Layout.preferredHeight: 49
                            diameter: 49
                            fill: featureRow.down ? Theme.surface : Theme.avatar
                            title: {
                                if (root.section === "status") return modelData.sender_name || root.jidLabel(modelData.sender_jid)
								if (root.section === "calls") return modelData.peer_name || root.jidLabel(modelData.peer_jid)
                                return modelData.name || "?"
                            }
						source: root.section === "calls" ? Theme.fileUrl(modelData.peer_avatar_path) : ""
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 2
                            Label {
                                objectName: "featureRowTitle"
                                Layout.fillWidth: true
                                // Without this the label's own width becomes the
                                // column's minimum, so a long name pushes the row
                                // past the edge of the panel instead of eliding.
                                Layout.minimumWidth: 0
                                // The row reads left to right - avatar, then the
                                // actions - so the name starts in the same place
                                // whatever script it is written in.
                                horizontalAlignment: Text.AlignLeft
                                text: {
                                    if (root.section === "status") return modelData.sender_name || root.jidLabel(modelData.sender_jid)
									if (root.section === "calls") return modelData.peer_name || root.jidLabel(modelData.peer_jid)
                                    return modelData.name || qsTr("Unnamed")
                                }
                                color: root.section === "calls" && modelData.result === "missed" ? Theme.danger : Theme.text
                                font.pixelSize: Theme.fontBody
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Label {
                                objectName: "featureRowSubtitle"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                horizontalAlignment: Text.AlignLeft
                                text: Theme.emojiRichText(
                                    root.section === "status"
                                        ? modelData.body || (modelData.kind === "image" ? qsTr("Photo") : modelData.kind)
                                        : root.section === "calls"
                                            ? (modelData.video ? qsTr("Video") : qsTr("Voice")) + " · " + modelData.result
                                            : root.section === "channels"
                                                ? root.oneLine(modelData.description) || qsTr("%1 followers").arg(modelData.subscriber_count || 0)
                                                : root.oneLine(modelData.description) || qsTr("%1 participants").arg(modelData.participant_count || 0))
                                color: featureRow.down ? Theme.text : Theme.textMuted
                                font.pixelSize: Theme.fontControl
                                elide: Text.ElideRight
                                // A channel description carries its own line
                                // breaks; without a cap the row grows past its
                                // height and runs under the actions beside it.
                                maximumLineCount: 1
                                wrapMode: Text.NoWrap
                                textFormat: Text.RichText
                            }
                        }
                        Label {
                            visible: root.section === "status" || root.section === "calls"
                            text: Qt.formatTime(new Date(modelData.timestamp || 0), "HH:mm")
                            color: Theme.textMuted
                            font.pixelSize: 11
                        }
                        // A followed channel can be muted or left from its row,
                        // which is what the PWA offers on the channel itself.
                        ThemedToolButton {
                            objectName: "channelMuteButton"
                            visible: root.section === "channels"
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            iconSource: Qt.resolvedUrl("icons/mute.svg")
                            iconSize: 17
                            iconTint: modelData.muted ? Theme.primary : Theme.icon
                            Accessible.name: modelData.muted ? qsTr("Unmute channel") : qsTr("Mute channel")
                            onClicked: backend.setChannelMuted(modelData.jid, !modelData.muted)
                            background: Rectangle {
                                radius: width / 2
                                color: parent.hovered ? Theme.navigationPressed : "transparent"
                                border.width: parent.visualFocus ? 2 : 0
                                border.color: Theme.primary
                            }
                            ToolTip.visible: hovered
                            ToolTip.text: Accessible.name
                        }
                        AbstractButton {
                            id: leaveChannel
                            objectName: "channelLeaveButton"
                            visible: root.section === "channels"
                            implicitWidth: leaveLabel.implicitWidth + 28
                            implicitHeight: 32
                            Accessible.name: qsTr("Leave %1").arg(modelData.name || "")
                            onClicked: backend.setChannelFollowed(modelData.jid, false)
                            background: Rectangle {
                                radius: 16
                                color: leaveChannel.hovered ? Theme.surface : "transparent"
                                border.width: leaveChannel.visualFocus ? 2 : 1
                                border.color: leaveChannel.visualFocus ? Theme.primary : Theme.border
                            }
                            contentItem: Label {
                                id: leaveLabel
                                text: qsTr("Leave")
                                color: Theme.danger
                                font.pixelSize: 13
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                    onClicked: {
                        if (root.section === "status" && modelData.media_path)
                            backend.openFile(modelData.media_path)
                        else if (root.section === "communities") communityDetails.showFor(modelData.jid)
                        // A followed channel exists to be read. Clicking its
                        // row used to do nothing at all.
                        else if (root.section === "channels")
                            root.channelRequested(String(modelData.jid || ""), String(modelData.name || ""))
                    }
                }

                Label {
                    anchors.centerIn: parent
                    visible: featureList.count === 0
                    width: parent.width - 48
                    text: root.searchText.trim() ? qsTr("No matching results") : root.section === "calls" ? qsTr("No call history synced yet") : qsTr("Nothing here yet")
                    color: Theme.textMuted
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            ScrollView {
                visible: root.section === "profile"
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                ScrollBar.vertical: OverlayScrollBar {}
                ColumnLayout {
                    width: parent.width
                    spacing: 4
                    Item { Layout.preferredHeight: 18 }
                    Avatar {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 116
                        Layout.preferredHeight: 116
                        diameter: 116
                        title: backend.status.user_name || backend.profile
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: backend.status.user_name || backend.profile
                        color: Theme.text
                        font.pixelSize: 21
                        font.weight: Font.Medium
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.jidLabel(backend.status.user_jid)
                        color: Theme.textMuted
                        font.pixelSize: 13
                    }
                    Item { Layout.preferredHeight: 18 }
                    Repeater {
                        model: [
                            {title: qsTr("Account"), subtitle: qsTr("Security and linked-device identity")},
                            {title: qsTr("Privacy"), subtitle: qsTr("Contacts and blocked messages")},
                            {title: qsTr("Chats"), subtitle: qsTr("Theme and history")},
                            {title: qsTr("Notifications"), subtitle: qsTr("Messages, groups and calls")}
                        ]
                        ItemDelegate {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: 8
                            Layout.rightMargin: 8
                            Layout.preferredHeight: 56
                            leftPadding: 12
                            rightPadding: 12
                            background: Rectangle {
                                radius: Theme.radiusMedium
                                color: parent.down ? Theme.navigationPressed : parent.hovered ? Theme.navigationHover : "transparent"
                                border.width: parent.visualFocus ? 2 : 0
                                border.color: Theme.primary
                            }
                            contentItem: Column {
                                spacing: 3
                                Label { text: modelData.title; color: Theme.text; font.pixelSize: 15 }
                                Label { text: modelData.subtitle; color: Theme.textMuted; font.pixelSize: 12 }
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        color: Theme.emptyBackground
        Column {
            anchors.centerIn: parent
            width: Math.min(520, parent.width - 80)
            spacing: 14
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 86
                height: 86
                radius: 43
                color: Theme.surfaceMuted
                TintedIcon {
                    objectName: "featureSectionEmptyIcon"
                    anchors.centerIn: parent
                    width: 42
                    height: 42
                    source: root.emptyIcon === "" ? "" : root.emptyIcon + ".svg"
                    tint: Theme.icon
                }
            }
            Label {
                width: parent.width
                text: root.emptyTitle
                wrapMode: Text.Wrap
                color: Theme.text
                font.pixelSize: Theme.fontLargeTitle
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
            }
            Label {
                width: parent.width
                text: root.emptyDescription
                color: Theme.textMuted
                font.pixelSize: 14
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                lineHeight: 1.35
            }
        }
    }


    WhatsAppMenuPopup {
        id: sectionAddMenu
        objectName: "featureSectionAddMenu"
        parent: Overlay.overlay
        width: 240
        anchorItem: sectionAddButton

        WhatsAppMenuItem {
            objectName: "newChannelItem"
            text: qsTr("New channel")
            iconSource: Qt.resolvedUrl("icons/channels.svg")
            onClicked: {
                sectionAddMenu.close()
                root.createChannelRequested()
            }
        }
        WhatsAppMenuItem {
            objectName: "followChannelItem"
            text: qsTr("Follow with a link")
            iconSource: Qt.resolvedUrl("icons/link.svg")
            onClicked: {
                sectionAddMenu.close()
                root.followChannelRequested()
            }
        }
    }
}
