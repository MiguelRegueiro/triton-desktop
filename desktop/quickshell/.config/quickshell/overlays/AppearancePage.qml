import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import "../components" as Components
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme
import "../theme" as ThemePrefs

Item {
    id: root
    property real scrollbarRightOffset: 0

    component BatteryStyleOption: RadioButton {
        id: option

        required property bool classic
        required property Component preview

        Layout.fillWidth: true
        Layout.preferredHeight: 72
        padding: 10
        hoverEnabled: true
        checked: ThemePrefs.AccentService.classicBatteryIndicator === classic
        onClicked: ThemePrefs.AccentService.setClassicBatteryIndicator(classic)

        indicator: null
        background: Rectangle {
            radius: 12
            color: option.hovered ? QS.cardBgHover : QS.cardBg
            border.width: option.checked || option.visualFocus ? 2 : 1
            border.color: option.visualFocus ? Theme.textPrimary
                : option.checked ? ThemePrefs.AccentService.accent : QS.cardBorder
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        contentItem: Item {
            Column {
                anchors.centerIn: parent
                spacing: 6

                Item {
                    width: parent.width
                    height: 20

                    Loader {
                        anchors.centerIn: parent
                        sourceComponent: option.preview
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: option.text
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    font.weight: option.checked ? Font.DemiBold : Font.Normal
                }
            }
        }
    }

    ColorDialog {
        id: colorPicker
        title: "Choose an accent color"
        selectedColor: ThemePrefs.AccentService.accent
        onAccepted: {
            ThemePrefs.AccentService.setAccent(selectedColor.toString());
        }
    }

    Flickable {
        id: appearanceScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        ColumnLayout {
            id: content
            width: Math.max(0, appearanceScroll.width - 28)
            spacing: 16

            Text {
                Layout.bottomMargin: -6
                text: "Accent color"
                color: Theme.settingsSectionHeading.color
                font.family: Theme.settingsSectionHeading.fontFamily
                font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                font.weight: Theme.settingsSectionHeading.fontWeight
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: accentContent.implicitHeight + 32
                radius: 16
                color: QS.cardBg
                border.width: 1
                border.color: QS.cardBorder

                ColumnLayout {
                    id: accentContent
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44

                        Row {
                            anchors.centerIn: parent
                            spacing: 10

                            Repeater {
                                model: ThemePrefs.AccentService.presets
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 44
                                    height: 44
                                    radius: 22
                                    color: modelData.color
                                    border.width: ThemePrefs.AccentService.accent.toString().toLowerCase() === modelData.color ? 3 : 1
                                    border.color: ThemePrefs.AccentService.accent.toString().toLowerCase() === modelData.color
                                                  ? Theme.textPrimary : Qt.rgba(1, 1, 1, 0.28)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ThemePrefs.AccentService.setAccent(modelData.color);
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                id: currentCustomSwatch
                                readonly property string currentHex: ThemePrefs.AccentService.accent.toString().toLowerCase()
                                visible: !ThemePrefs.AccentService.presets.some(preset => preset.color === currentHex)
                                width: 44
                                height: 44
                                radius: 22
                                color: currentHex
                                border.width: 3
                                border.color: Theme.textPrimary
                                Accessible.name: "Selected custom accent color " + currentHex

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        colorPicker.selectedColor = ThemePrefs.AccentService.accent;
                                        colorPicker.open();
                                    }
                                }
                            }

                            Rectangle {
                                width: 106
                                height: 44
                                radius: 12
                                color: QS.cardBgHover
                                border.width: 1
                                border.color: QS.cardBorder
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 7
                                    Text {
                                        text: "󰏘"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontIcons
                                        font.pixelSize: 17
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: "Custom"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        colorPicker.selectedColor = ThemePrefs.AccentService.accent;
                                        colorPicker.open();
                                    }
                                }
                            }
                        }
                    }

                }
            }

            Text {
                Layout.bottomMargin: -6
                text: "Battery indicator"
                color: Theme.settingsSectionHeading.color
                font.family: Theme.settingsSectionHeading.fontFamily
                font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                font.weight: Theme.settingsSectionHeading.fontWeight
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                BatteryStyleOption {
                    classic: false
                    text: "Percentage inside"
                    preview: Component {
                        Components.BatteryIcon { percent: 72 }
                    }
                }

                BatteryStyleOption {
                    classic: true
                    text: "Percentage beside icon"
                    preview: Component {
                        Components.BatteryIcon.Classic { percent: 72 }
                    }
                }
            }
        }
    }

    Item {
        id: appearanceScrollTrack
        width: 14
        z: 10
        visible: appearanceScroll.contentHeight > appearanceScroll.height + 1
        readonly property real thumbHeight: Math.max(28, height * appearanceScroll.visibleArea.heightRatio)
        readonly property real maxContentY: Math.max(0, appearanceScroll.contentHeight - appearanceScroll.height)

        function moveTo(pointerY) {
            const travel = Math.max(1, height - thumbHeight);
            const next = Math.max(0, Math.min(travel, pointerY - thumbHeight / 2));
            appearanceScroll.contentY = maxContentY * next / travel;
        }

        anchors {
            top: appearanceScroll.top
            bottom: appearanceScroll.bottom
            right: appearanceScroll.right
            topMargin: 10
            bottomMargin: 10
            rightMargin: 3 - root.scrollbarRightOffset
        }

        Rectangle {
            anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: 3
            radius: width / 2
            color: Qt.rgba(0.851, 0.867, 0.902, 0.16)
        }
        Rectangle {
            id: appearanceScrollThumb
            width: appearanceScrollDrag.containsMouse || appearanceScrollDrag.pressed ? 9 : 5
            height: appearanceScrollTrack.thumbHeight
            radius: width / 2
            color: Qt.rgba(0.851, 0.867, 0.902, appearanceScrollDrag.containsMouse || appearanceScrollDrag.pressed ? 0.68 : 0.42)
            x: (parent.width - width) / 2
            y: appearanceScrollTrack.maxContentY > 0
               ? (parent.height - height) * appearanceScroll.contentY / appearanceScrollTrack.maxContentY
               : 0
            Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: appearanceScrollDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => appearanceScrollTrack.moveTo(mouse.y)
            onPositionChanged: mouse => { if (pressed) appearanceScrollTrack.moveTo(mouse.y); }
        }
    }
}
