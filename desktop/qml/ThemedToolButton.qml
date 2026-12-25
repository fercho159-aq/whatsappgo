import QtQuick
import QtQuick.Controls
import org.whatsappgo

ToolButton {
    id: control

    property url iconSource
    property color iconTint: Theme.icon
    property int iconSize: 22
    // Turns the icon while something the reader started is still running.
    property bool iconSpinning: false

    background: Rectangle {
        implicitWidth: 40
        implicitHeight: 40
        radius: Theme.radiusMedium
        color: control.down ? Theme.pressedRow : control.highlighted ? Theme.selectedRow
            : control.hovered ? Theme.hoverRow : "transparent"
        border.width: control.visualFocus ? 2 : 0
        border.color: Theme.primary
    }

    contentItem: Item {
        opacity: control.enabled ? 1 : 0.4
        // A send disables its own button for an instant; that must not flash.
        Behavior on opacity { NumberAnimation { duration: 200 } }

        TintedIcon {
            id: buttonIcon
            anchors.centerIn: parent
            width: control.iconSize
            height: control.iconSize
            source: control.iconSource
            tint: control.iconTint
            transformOrigin: Item.Center

            RotationAnimator {
                target: buttonIcon
                running: control.iconSpinning
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                onRunningChanged: {
                    if (!running)
                        buttonIcon.rotation = 0
                }
            }
        }
    }
}
