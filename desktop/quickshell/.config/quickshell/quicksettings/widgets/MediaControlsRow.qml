import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Services.Mpris
import "../../theme/Theme.js" as Theme
import "../QuickSettingsStyle.js" as QS

Rectangle {
    id: row

    readonly property var player: {
        const players = Mpris.players.values;
        return players.find(p => p.isPlaying) ?? players[0] ?? null;
    }
    readonly property string playerName: player?.identity ?? ""
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool hasPlayer: player !== null
    visible: hasPlayer
    readonly property string titleText: hasPlayer ? (title.length > 0 ? title : "Unknown title") : "No media playing"
    readonly property string subtitleText: {
        if (!hasPlayer)
            return "Start something and it will show up here";

        if (artist.length > 0 && playerName.length > 0)
            return artist + " • " + playerName;

        if (artist.length > 0)
            return artist;

        if (playerName.length > 0)
            return playerName;

        return "Media";
    }

    Layout.fillWidth: true
    implicitHeight: 92
    radius: 18
    color: QS.cardBg
    border.width: 1
    border.color: QS.cardBorder
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Qt.rgba(0, 0, 0, 0.34)
        shadowBlur: 0.48
        shadowVerticalOffset: 1
        shadowHorizontalOffset: 0
        blurMax: 16
    }

    RowLayout {
        spacing: 14

        anchors {
            fill: parent
            leftMargin: 16
            rightMargin: 16
            topMargin: 6
            bottomMargin: 6
        }

        Rectangle {
            id: mediaBadge

            Layout.alignment: Qt.AlignTop
            width: 36
            height: 36
            radius: 14
            color: row.hasPlayer ? QS.chipBgHover : QS.chipBg
            border.width: 1
            border.color: row.hasPlayer ? QS.chipBorderHover : QS.chipBorder

            Text {
                anchors.centerIn: parent
                text: "󰎈"
                font.family: Theme.fontIcons
                font.pixelSize: 17
                color: row.hasPlayer ? Theme.textPrimary : Theme.textDim
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: row.titleText
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: row.subtitleText
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: controlsRow.height

                Row {
                    id: controlsRow

                    anchors.centerIn: parent
                    spacing: 10

                    ControlButton {
                        iconText: "󰒮"
                        enabled: row.hasPlayer
                        onClicked: row.player?.previous()
                    }

                    ControlButton {
                        iconText: row.playing ? "󰏤" : "󰐊"
                        glyphOffsetX: row.playing ? 0 : 1
                        enabled: row.hasPlayer
                        onClicked: row.player?.togglePlaying()
                    }

                    ControlButton {
                        iconText: "󰒭"
                        enabled: row.hasPlayer
                        onClicked: row.player?.next()
                    }
                }
            }
        }

        Item {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: mediaBadge.width
            Layout.preferredHeight: mediaBadge.height
        }
    }

    component ControlButton: Rectangle {
        id: btn

        required property string iconText
        property real glyphOffsetX: 0
        readonly property bool hovered: mouse.containsMouse

        signal clicked

        width: 38
        height: 38
        radius: 19
        color: btn.hovered && btn.enabled ? QS.mediaControlBgHover : QS.mediaControlBg
        border.width: 1
        border.color: btn.hovered && btn.enabled ? QS.chipBorderHover : QS.chipBorder
        opacity: btn.enabled ? 1 : 0.45

        Text {
            x: btn.glyphOffsetX
            width: parent.width
            height: parent.height
            text: btn.iconText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: Theme.fontIcons
            font.pixelSize: 15
            color: Theme.textPrimary
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.enabled
            cursorShape: Qt.ArrowCursor
            onClicked: btn.clicked()
        }
    }
}
