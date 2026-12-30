import QtQuick
import "../../theme/Theme.js" as Theme
import "../QuickSettingsStyle.js" as QS

Rectangle {
    id: root

    property string glyph: "󰁍"
    signal clicked

    implicitWidth: 44
    implicitHeight: 44
    radius: width / 2
    color: hover.hovered ? QS.chipBgHover : "transparent"
    border.width: hover.hovered || activeFocus ? 1 : 0
    border.color: activeFocus ? Theme.textPrimary : QS.chipBorderHover
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Back to Quick Settings"
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    Text {
        anchors.centerIn: parent
        text: root.glyph
        font.family: Theme.fontIcons
        font.pixelSize: 18
        color: Theme.textPrimary
    }

    HoverHandler {
        id: hover

        blocking: false
        cursorShape: Qt.ArrowCursor
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: root.clicked()
    }

    Behavior on color { ColorAnimation { duration: Theme.hoverAnimDuration } }
    Behavior on border.color { ColorAnimation { duration: Theme.hoverAnimDuration } }
}
