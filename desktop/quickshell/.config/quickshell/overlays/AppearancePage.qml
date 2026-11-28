import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme
import "../theme" as ThemePrefs

Item {
    id: root

    ColorDialog {
        id: colorPicker
        title: "Choose an accent color"
        selectedColor: ThemePrefs.AccentService.accent
        onAccepted: {
            ThemePrefs.AccentService.setAccent(selectedColor.toString());
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: content
            width: parent.width
            spacing: 16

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

                    Text {
                        text: "Accent color"
                        color: Theme.textPrimary
                        font.family: Theme.fontUi
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    Flow {
                        Layout.fillWidth: true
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
    }
}
