import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import "." as Overlays
import "../components" as Components
import "../quicksettings/pages" as Pages
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme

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
    // Sidebar icons share a 20 × 20 coordinate system.
    readonly property var settingsPages: [
        { id: "displays", label: "Displays",
          icon: "M4 3H16Q18 3 18 5V12Q18 14 16 14H4Q2 14 2 12V5Q2 3 4 3Z M10 14V17 M7 17H13" },
        { id: "sound", label: "Sound" },
        { id: "vpn", label: "VPN",
          icon: "M10 1.8Q13 3.8 17 4.5V9Q17 15 10 18.2Q3 15 3 9V4.5Q7 3.8 10 1.8Z M7 9.8L9 11.8L13 7.8" },
        { id: "appearance", label: "Appearance",
          icon: "M10 2C5.5 2 2 5.5 2 10S5.5 18 10 18Q12.4 18 11.6 15.8C10.7 13.5 12 12 14 12H15Q18 12 18 9C18 5 14.3 2 10 2Z"
                + " M5.5 10h.2 M7.2 6.5h.2 M11 5.6h.2 M14.2 8h.2" },
        { id: "keyboard", label: "Keyboard",
          icon: "M4 4H16Q18.5 4 18.5 6.5V13.5Q18.5 16 16 16H4Q1.5 16 1.5 13.5V6.5Q1.5 4 4 4Z"
                + " M5 7.2h.1 M8.3 7.2h.1 M11.6 7.2h.1 M14.9 7.2h.1"
                + " M5 10h.1 M8.3 10h.1 M11.6 10h.1 M14.9 10h.1 M7 13h6" },
        { id: "power", label: "Power",
          icon: "M10 2V9 M5.8 4.5A7.2 7.2 0 1 0 14.2 4.5" },
        { id: "about", label: "System",
          icon: "M10 2.2A7.8 7.8 0 1 0 10 17.8A7.8 7.8 0 1 0 10 2.2Z M10 9.4V13.7 M10 6.4V6.6" }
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
                color: Qt.rgba(0.06, 0.07, 0.09, 0.72)

                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: Qt.rgba(1, 1, 1, 0.05)
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    anchors.topMargin: settingsPageArea.Layout.topMargin
                    spacing: settingsPageColumn.spacing

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: pageTitle.implicitHeight
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: "Settings"
                            font.family: Theme.fontUi
                            font.pixelSize: 18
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
                        spacing: 2

                        Repeater {
                            model: root.settingsPages
                            delegate: Rectangle {
                                id: settingsNavRow
                                required property var modelData
                                readonly property bool selected: root.page === modelData.id
                                readonly property bool highlighted: selected || navMouse.containsMouse
                                readonly property color iconColor: highlighted ? Theme.textPrimary : Qt.alpha(Theme.textPrimary, 0.65)

                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: Theme.radiusSmall
                                color: selected ? QS.cardActiveBg
                                     : navMouse.pressed ? QS.cardBgHover
                                     : navMouse.containsMouse ? QS.cardBg : "transparent"

                                Behavior on color { ColorAnimation { duration: Theme.hoverAnimDuration } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 12

                                    Loader {
                                        id: speaker
                                        active: settingsNavRow.modelData.id === "sound"
                                        visible: active
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 14
                                        sourceComponent: Components.VolumeIcon {
                                            volumePercent: 100
                                            iconColor: settingsNavRow.iconColor
                                        }
                                    }
                                    Shape {
                                        visible: !speaker.active
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 20
                                        preferredRendererType: Shape.CurveRenderer

                                        ShapePath {
                                            strokeColor: settingsNavRow.iconColor
                                            strokeWidth: 1.5
                                            capStyle: ShapePath.RoundCap
                                            joinStyle: ShapePath.RoundJoin
                                            fillColor: "transparent"
                                            PathSvg { path: settingsNavRow.modelData.icon || "" }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: settingsNavRow.modelData.label
                                        font.family: Theme.fontUi
                                        font.pixelSize: 14
                                        font.weight: settingsNavRow.selected ? Font.DemiBold : Font.Medium
                                        color: settingsNavRow.highlighted
                                               ? Theme.textPrimary : Qt.alpha(Theme.textPrimary, 0.84)
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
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
                        id: pageTitle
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
