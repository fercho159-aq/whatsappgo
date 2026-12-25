import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import org.whatsappgo

// One tab per account, after one for the inbox that joins them. It sits above
// everything else, the linking page included, so an account that is not linked
// yet never hides the way back to the others.
Rectangle {
    id: root
    property var profiles: []
    property string currentProfile: ""
    property var displayNames: ({})
    property var unreadCounts: ({})
    property bool unifiedSelected: false
    property var unifiedProfiles: []
    signal switchRequested(string profile)
    signal unifiedRequested()
    signal unifiedMembershipRequested(string profile, bool included)
    signal addRequested()

    readonly property int unifiedUnread: {
        let total = 0
        for (let i = 0; i < unifiedProfiles.length; ++i)
            total += Math.max(0, Number(unreadCounts[unifiedProfiles[i]] || 0))
        return total
    }

    function displayName(profile) {
        return String(displayNames[profile] || profile)
    }

    // Brings a tab that scrolled out of a narrow window back into view.
    function reveal(tab) {
        if (tab.x < tabFlick.contentX)
            tabFlick.contentX = tab.x
        else if (tab.x + tab.width > tabFlick.contentX + tabFlick.width)
            tabFlick.contentX = tab.x + tab.width - tabFlick.width
    }

    implicitHeight: 44
    color: Theme.surface

    component AccountTab: T.Button {
        id: tab
        property bool selected: false
        property int unread: 0
        implicitWidth: Math.min(220, tabContent.implicitWidth + 28)
        height: root.height
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.role: Accessible.PageTab
        Accessible.name: unread > 0 ? qsTr("%1, %2 unread messages").arg(text).arg(unread) : text
        Accessible.selected: selected
        onSelectedChanged: if (selected) Qt.callLater(root.reveal, tab)
        onActiveFocusChanged: if (activeFocus) root.reveal(tab)
        ToolTip.visible: hovered && tabLabel.truncated
        ToolTip.text: text

        contentItem: Item {
            RowLayout {
                id: tabContent
                anchors.centerIn: parent
                width: Math.min(implicitWidth, tab.width - 28)
                spacing: 7
                Label {
                    id: tabLabel
                    Layout.fillWidth: true
                    text: tab.text
                    textFormat: Text.PlainText
                    color: tab.selected ? Theme.primary : Theme.textMuted
                    font.pixelSize: 14
                    font.weight: tab.selected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }
                Rectangle {
                    objectName: "accountTabUnreadBadge"
                    visible: tab.unread > 0
                    Layout.preferredWidth: Math.max(18, tabUnread.implicitWidth + 9)
                    Layout.preferredHeight: 18
                    radius: 9
                    color: Theme.primary
                    Label {
                        id: tabUnread
                        anchors.centerIn: parent
                        text: tab.unread > 99 ? "99+" : tab.unread
                        color: Theme.primaryText
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
        background: Rectangle {
            color: tab.down ? Theme.pressedRow : tab.hovered || tab.activeFocus ? Theme.hoverRow : "transparent"
            border.width: tab.activeFocus ? 2 : 0
            border.color: Theme.primary
            Rectangle {
                visible: tab.selected
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 3
                color: Theme.primary
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 4

        Flickable {
            id: tabFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: tabRow.width
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            WheelHandler {
                target: null
                onWheel: event => {
                    const delta = event.angleDelta.x || event.angleDelta.y
                    tabFlick.contentX = Math.max(0, Math.min(tabFlick.contentWidth - tabFlick.width,
                                                             tabFlick.contentX - delta * 0.5))
                }
            }

            Row {
                id: tabRow
                AccountTab {
                    objectName: "unifiedInboxTab"
                    text: qsTr("All accounts")
                    selected: root.unifiedSelected
                    unread: root.unifiedUnread
                    onClicked: root.unifiedRequested()
                }
                Repeater {
                    model: root.profiles
                    AccountTab {
                        required property string modelData
                        objectName: "accountTab_" + modelData
                        text: root.displayName(modelData)
                        selected: !root.unifiedSelected && modelData === root.currentProfile
                        unread: Number(root.unreadCounts[modelData] || 0)
                        onClicked: root.switchRequested(modelData)
                    }
                }
            }
        }

        ThemedToolButton {
            id: membershipButton
            objectName: "unifiedMembershipButton"
            visible: root.unifiedSelected
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            iconSource: Qt.resolvedUrl("icons/settings.svg")
            iconSize: 18
            Accessible.name: qsTr("Choose the accounts in this inbox")
            onClicked: membershipMenu.toggleUnder(membershipButton)
            background: Rectangle { radius: 18; color: parent.hovered || parent.activeFocus ? Theme.hoverRow : "transparent" }
            ToolTip.visible: hovered && !membershipMenu.visible
            ToolTip.text: Accessible.name

            WhatsAppMenuPopup {
                id: membershipMenu
                objectName: "unifiedMembershipMenu"
                parent: Overlay.overlay
                anchorItem: membershipButton
                width: 244

                Repeater {
                    model: root.profiles
                    WhatsAppMenuItem {
                        required property string modelData
                        readonly property bool included: root.unifiedProfiles.indexOf(modelData) >= 0
                        objectName: "unifiedMembership_" + modelData
                        text: root.displayName(modelData)
                        iconSource: Qt.resolvedUrl("icons/user.svg")
                        checkable: true
                        checked: included
                        onClicked: {
                            const next = !included
                            // The click already moved the tick. The last account
                            // stays in, so what is shown follows what was kept.
                            checked = Qt.binding(() => included)
                            root.unifiedMembershipRequested(modelData, next)
                        }
                    }
                }
            }
        }

        ThemedToolButton {
            objectName: "accountTabAddButton"
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            iconSource: Qt.resolvedUrl("icons/plus.svg")
            iconSize: 18
            Accessible.name: qsTr("Add another account")
            onClicked: root.addRequested()
            background: Rectangle { radius: 18; color: parent.hovered || parent.activeFocus ? Theme.hoverRow : "transparent" }
            ToolTip.visible: hovered
            ToolTip.text: Accessible.name
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        z: -1
        color: Theme.border
    }
}
