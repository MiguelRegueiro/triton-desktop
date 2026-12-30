import QtQuick
import QtQuick.Controls.Basic as Controls
import "../theme/Theme.js" as Theme

Controls.AbstractButton {
    id: root

    required property var service
    property bool compact: false
    property bool routedHover: false
    readonly property color ink: "#241414"

    visible: service.sharing
    enabled: service.phase !== "stopping"
    text: compact ? "Stop" : "Stop sharing"
    Accessible.name: "Stop sharing with " + service.displayName
    hoverEnabled: true
    implicitHeight: compact ? 22 : 38
    implicitWidth: label.implicitWidth + (compact ? 18 : 40)
    onClicked: service.stop()

    background: Rectangle {
        radius: height / 2
        color: root.down ? Qt.darker(Theme.red, 1.12)
            : root.hovered || root.routedHover ? "#ffb5a7" : Theme.red
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.textPrimary
        Behavior on color { ColorAnimation { duration: Theme.hoverAnimDuration } }
    }

    contentItem: Item {
        Row {
            id: label

            anchors.centerIn: parent
            spacing: root.compact ? 6 : 8

            Text {
                visible: root.compact
                anchors.verticalCenter: parent.verticalCenter
                text: "󰄙"
                font.family: Theme.fontIcons
                font.pixelSize: 18
                color: root.ink
            }
            Rectangle {
                visible: !root.compact
                anchors.verticalCenter: parent.verticalCenter
                width: 10
                height: 10
                radius: 2
                color: root.ink
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                font.family: Theme.fontUi
                font.weight: Font.DemiBold
                font.pixelSize: root.compact ? 12 : 13
                color: root.ink
            }
        }
    }
}
