import QtQuick
import QtQuick.Layouts
import Quickshell
import "." as Overlays
import "../quicksettings/pages" as Pages
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme
import "../theme" as ThemePrefs

FloatingWindow {
    id: root

    required property var displayService
    required property var powerService
    required property var platformService
    required property var compositorService
    required property var systemDetailsService
    required property var inputService
    required property var audioService
    property var targetScreen: null
    property bool open: false
    property string page: "displays"
    readonly property var settingsPages: [
        { id: "displays", label: "Displays", icon: "󰍹" },
        { id: "sound", label: "Sound", icon: "" },
        { id: "vpn", label: "VPN", icon: "󰕥" },
        { id: "appearance", label: "Appearance", icon: "󰏘" },
        { id: "keyboard", label: "Keyboard", icon: "󰌌" },
        { id: "power", label: "Power", icon: "󰂄" },
        { id: "about", label: "System", icon: "󰋼" }
    ]
    signal closeRequested

    screen: targetScreen
    visible: open
    title: "Triton Settings"
    implicitWidth: targetScreen ? Math.min(1240, Math.floor(targetScreen.width * 0.95)) : 1240
    implicitHeight: targetScreen ? Math.min(880, Math.floor(targetScreen.height * 0.90)) : 880
    minimumSize: Qt.size(Math.min(900, implicitWidth), Math.min(650, implicitHeight))
    color: "transparent"

    onClosed: closeRequested()

    onOpenChanged: {
        if (open)
            Qt.callLater(() => {
                root.requestActivate();
                inputContext.forceActiveFocus();
            });
    }

    // Keep a text-input client focused while Settings is active. Fcitx needs
    // this Wayland context to keep ShareInputState=All working across windows.
    TextInput {
        id: inputContext

        width: 1
        height: 1
        opacity: 0
        focus: root.open
        cursorVisible: false
        inputMethodHints: Qt.ImhNoPredictiveText
        color: "transparent"
        selectionColor: "transparent"
        onTextChanged: clear()

        Keys.onPressed: event => {
            if (root.page === "keyboard" && keyboardPage.handleShortcutCaptureKey(event))
                return;
            if (event.key === Qt.Key_Escape) {
                root.closeRequested();
                event.accepted = true;
            }
        }
        Keys.onReleased: event => {
            if (root.page === "keyboard")
                keyboardPage.handleShortcutCaptureKeyRelease(event);
        }
    }

    Rectangle {
        id: window

        anchors.fill: parent
        color: QS.surfaceBg

        RowLayout {
            anchors.fill: parent
            anchors.margins: 0
            spacing: 0

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 192
                color: Qt.rgba(0.06, 0.07, 0.09, 0.90)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Settings"
                            font.family: Theme.fontUi
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            onPressed: root.startSystemMove()
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        spacing: 4

                        Repeater {
                            model: root.settingsPages
                            delegate: Rectangle {
                                id: settingsNavRow
                                required property var modelData
                                readonly property bool selected: root.page === modelData.id

                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 9
                                color: selected
                                       ? Qt.rgba(1, 1, 1, 0.10)
                                       : navRowHover.hovered ? Qt.rgba(1, 1, 1, 0.055) : "transparent"
                                border.width: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 12

                                    Text {
                                        Layout.preferredWidth: 22
                                        horizontalAlignment: Text.AlignHCenter
                                        text: settingsNavRow.modelData.icon
                                        font.family: Theme.fontIcons
                                        font.pixelSize: 18
                                        color: settingsNavRow.selected ? Theme.textPrimary : Theme.textDim
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: settingsNavRow.modelData.label
                                        font.family: Theme.fontUi
                                        font.pixelSize: 14
                                        font.weight: settingsNavRow.selected ? Font.DemiBold : Font.Medium
                                        color: Theme.textPrimary
                                    }
                                }

                                HoverHandler { id: navRowHover; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.page = settingsNavRow.modelData.id
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            Item {
                id: settingsPageArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 28
                Layout.rightMargin: 28
                Layout.topMargin: 24
                Layout.bottomMargin: 24
                ColumnLayout {
                    id: settingsPageColumn
                    width: Math.min(parent.width, 960)
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    spacing: 10

                    Text {
                        visible: root.page !== "vpn"
                        text: root.settingsPages.find(item => item.id === root.page)?.label || "Displays"
                        font.family: Theme.fontUi
                        font.pixelSize: 25
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }
                    Pages.DisplaysPage {
                        visible: root.page === "displays"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        displayService: root.displayService
                        showHeader: false
                        showAdvanced: true
                        scrollbarRightOffset: Math.max(0, (settingsPageArea.width - settingsPageColumn.width) / 2) + 20
                        onBackClicked: root.closeRequested()
                    }
                    Pages.PowerPage {
                        visible: root.page === "power"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        powerService: root.powerService
                        scrollbarRightOffset: Math.max(0, (settingsPageArea.width - settingsPageColumn.width) / 2) + 20
                    }
                    Overlays.SoundPage {
                        visible: root.page === "sound"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        audioService: root.audioService
                    }
                    Overlays.VpnPage {
                        visible: root.page === "vpn"
                        pageOpen: root.open && root.page === "vpn"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }
                    Overlays.AboutPage {
                        visible: root.page === "about"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        platformService: root.platformService
                        compositorService: root.compositorService
                        systemDetailsService: root.systemDetailsService
                        scrollbarRightOffset: Math.max(0, (settingsPageArea.width - settingsPageColumn.width) / 2) + 20
                    }
                    Overlays.AppearancePage {
                        visible: root.page === "appearance"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        scrollbarRightOffset: Math.max(0, (settingsPageArea.width - settingsPageColumn.width) / 2) + 20
                    }
                    Overlays.KeyboardPage {
                        id: keyboardPage
                        visible: root.page === "keyboard"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        inputService: root.inputService
                        compositorService: root.compositorService
                        platformService: root.platformService
                        windowOpen: root.open
                        restoreInputContext: function() {
                            if (root.open && root.active)
                                inputContext.forceActiveFocus();
                        }
                        scrollbarRightOffset: Math.max(0, (settingsPageArea.width - settingsPageColumn.width) / 2) + 20
                    }
                }
            }
        }
    }
}
