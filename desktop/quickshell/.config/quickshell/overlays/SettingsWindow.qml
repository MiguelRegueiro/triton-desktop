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
    property var targetScreen: null
    property bool open: false
    property string page: "displays"
    signal closeRequested

    screen: targetScreen
    visible: open
    title: "Triton Settings"
    implicitWidth: 1060
    implicitHeight: 720
    minimumSize: Qt.size(900, 650)
    color: "transparent"

    onClosed: closeRequested()

    onOpenChanged: {
        if (open)
            Qt.callLater(() => escapeInput.forceActiveFocus());
    }

    TextInput {
        id: escapeInput
        width: 1
        height: 1
        opacity: 0
        focus: root.open
        inputMethodHints: Qt.ImhNoPredictiveText
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.closeRequested();
                event.accepted = true;
            }
        }
        onTextChanged: clear()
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
                    anchors.margins: 18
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
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        Layout.preferredHeight: 44
                        radius: 10
                        color: root.page === "displays" ? ThemePrefs.AccentService.tileActiveBg
                                                        : displayNavHover.hovered ? QS.cardBgHover : QS.cardBg
                        border.width: 1
                        border.color: root.page === "displays" ? ThemePrefs.AccentService.tileActiveBorder
                                                               : displayNavHover.hovered ? QS.cardBorderHover : QS.cardBorder
                        Item {
                            anchors.centerIn: parent
                            width: 96
                            height: parent.height
                            Text {
                                id: displaysNavIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "󰍹"
                                font.family: Theme.fontIcons
                                font.pixelSize: 18
                                color: Theme.textPrimary
                            }
                            Text {
                                anchors.left: displaysNavIcon.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Displays"
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }
                        HoverHandler { id: displayNavHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "displays" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 10
                        color: root.page === "power" ? ThemePrefs.AccentService.tileActiveBg
                                                     : powerNavHover.hovered ? QS.cardBgHover : QS.cardBg
                        border.width: 1
                        border.color: root.page === "power" ? ThemePrefs.AccentService.tileActiveBorder
                                                            : powerNavHover.hovered ? QS.cardBorderHover : QS.cardBorder
                        Item {
                            anchors.centerIn: parent
                            width: 96
                            height: parent.height
                            Text {
                                id: powerNavIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "󰂄"
                                font.family: Theme.fontIcons
                                font.pixelSize: 18
                                color: Theme.textPrimary
                            }
                            Text {
                                anchors.left: powerNavIcon.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Power"
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }
                        HoverHandler { id: powerNavHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "power" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 10
                        color: root.page === "appearance" ? ThemePrefs.AccentService.tileActiveBg
                                                             : appearanceNavHover.hovered ? QS.cardBgHover : QS.cardBg
                        border.width: 1
                        border.color: root.page === "appearance" ? ThemePrefs.AccentService.tileActiveBorder
                                                                  : appearanceNavHover.hovered ? QS.cardBorderHover : QS.cardBorder
                        Item {
                            anchors.centerIn: parent
                            width: 112
                            height: parent.height
                            Text {
                                id: appearanceNavIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "󰏘"
                                font.family: Theme.fontIcons
                                font.pixelSize: 18
                                color: Theme.textPrimary
                            }
                            Text {
                                anchors.left: appearanceNavIcon.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Appearance"
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }
                        HoverHandler { id: appearanceNavHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "appearance" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 10
                        color: root.page === "keyboard" ? ThemePrefs.AccentService.tileActiveBg
                                                         : keyboardNavHover.hovered ? QS.cardBgHover : QS.cardBg
                        border.width: 1
                        border.color: root.page === "keyboard" ? ThemePrefs.AccentService.tileActiveBorder
                                                               : keyboardNavHover.hovered ? QS.cardBorderHover : QS.cardBorder
                        Item {
                            anchors.centerIn: parent
                            width: 104
                            height: parent.height
                            Text {
                                id: keyboardNavIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "󰌌"
                                font.family: Theme.fontIcons
                                font.pixelSize: 18
                                color: Theme.textPrimary
                            }
                            Text {
                                anchors.left: keyboardNavIcon.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Keyboard"
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }
                        HoverHandler { id: keyboardNavHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "keyboard" }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 10
                        color: root.page === "about" ? ThemePrefs.AccentService.tileActiveBg
                                                      : aboutNavHover.hovered ? QS.cardBgHover : QS.cardBg
                        border.width: 1
                        border.color: root.page === "about" ? ThemePrefs.AccentService.tileActiveBorder
                                                             : aboutNavHover.hovered ? QS.cardBorderHover : QS.cardBorder
                        Item {
                            anchors.centerIn: parent
                            width: 96
                            height: parent.height
                            Text {
                                id: aboutNavIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "󰋼"
                                font.family: Theme.fontIcons
                                font.pixelSize: 18
                                color: Theme.textPrimary
                            }
                            Text {
                                anchors.left: aboutNavIcon.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "About"
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }
                        }
                        HoverHandler { id: aboutNavHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "about" }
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

                    Text { text: root.page === "power" ? "Power" : root.page === "about" ? "About" : root.page === "appearance" ? "Appearance" : root.page === "keyboard" ? "Keyboard" : "Displays"; font.family: Theme.fontUi; font.pixelSize: 25; font.weight: Font.DemiBold; color: Theme.textPrimary }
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
                        visible: root.page === "keyboard"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        inputService: root.inputService
                        compositorService: root.compositorService
                        platformService: root.platformService
                        scrollbarRightOffset: Math.max(0, (settingsPageArea.width - settingsPageColumn.width) / 2) + 20
                    }
                }
            }
        }
    }
}
