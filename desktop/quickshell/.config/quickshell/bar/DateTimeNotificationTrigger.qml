import QtQuick
import Quickshell
import "../theme/Theme.js" as Theme
import "../utils/DateUtils.js" as DateUtils

Row {
    id: root

    required property var notificationStore
    property int barHeight: 34
    property bool menuOpen: false
    property bool showClock: true
    property bool showNotifications: true
    readonly property bool hovered: triggerHover.hovered
    readonly property bool hasNotification: notificationStore.count > 0
    readonly property bool doNotDisturb: notificationStore.dnd

    signal notificationCenterClicked()

    spacing: 0

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        height: Math.min(root.barHeight, Theme.barItemHeight)
        width: pillContent.implicitWidth + 20
        radius: Theme.radiusSmall
        color: root.showNotifications && (root.hovered || root.menuOpen) ? Theme.hoverBg : "transparent"

        HoverHandler {
            id: triggerHover

            enabled: root.showNotifications
            blocking: false
            cursorShape: Qt.ArrowCursor
        }

        Row {
            id: pillContent

            anchors.centerIn: parent
            spacing: 4

            Text {
                visible: root.showNotifications
                anchors.verticalCenter: parent.verticalCenter
                text: root.doNotDisturb ? "󰂛" : root.hasNotification ? "󰂚" : "󰂜"
                color: root.doNotDisturb ? Theme.textDisabled : root.hasNotification ? Theme.textPrimary : Theme.textDim
                font.family: Theme.fontIcons
                font.pixelSize: 14
            }

            Text {
                visible: root.showClock
                anchors.verticalCenter: parent.verticalCenter
                text: DateUtils.formatBarTime(clock.date)
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

        }

        MouseArea {
            enabled: root.showNotifications
            width: root.showClock ? parent.width / 2 : parent.width
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.ArrowCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton)
                    root.notificationStore.toggleDnd();
                else
                    root.notificationCenterClicked();
            }

            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }

        }

        MouseArea {
            enabled: root.showNotifications && root.showClock
            width: parent.width / 2
            cursorShape: Qt.ArrowCursor
            onClicked: root.notificationCenterClicked()

            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }

        }

        Behavior on color {
            ColorAnimation {
                duration: Theme.hoverAnimDuration
            }

        }

    }

}
