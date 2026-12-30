import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme/Theme.js" as Theme
import "../components" as Components

PanelWindow {
    id: bar

    required property var targetScreen
    required property var compositorService
    required property var notificationStore
    required property var audioService
    required property var batteryService
    required property var brightnessService
    required property var mirrorService
    required property var networkService
    required property var systemDetailsService
    required property var inputService
    required property var externalDrivesService
    required property var sshSessionsService
    readonly property var externalDrives: externalDrivesService && externalDrivesService.drives ? externalDrivesService.drives : []
    property bool showBar: true
    required property var barItems
    readonly property bool notificationsEnabled: showsItem("notifications")

    property var pinnedWorkspaceIds: [1, 2, 3, 4, 5]
    property string workspaceNumberStyle: "kanji"
    property bool forceOverlay: false
    property bool quickSettingsOpen: false
    property bool notificationCenterOpen: false
    property bool clipboardOpen: false
    property bool externalDrivesOpen: false
    property bool cpuStatsOpen: false
    property bool ramStatsOpen: false
    property bool sshSessionsOpen: false
    property bool ttsOpen: false
    property var routedHoverItem: null
    readonly property point routedHoverPosition: routedHoverItem ? routedHoverItem.mapToItem(barContent, 0, 0) : Qt.point(0, 0)

    signal quickSettingsClicked
    signal notificationCenterClicked
    signal clipboardClicked
    signal externalDrivesClicked
    signal cpuStatsClicked
    signal ramStatsClicked
    signal sshSessionsClicked
    signal ttsClicked
    signal quickSettingsHoveredChanged(bool hovered)
    signal notificationCenterHoveredChanged(bool hovered)

    function showsItem(key) {
        return barItems[key] === true;
    }

    function containsBarPoint(item, pointX, pointY) {
        if (!item.visible)
            return false;
        const localPoint = item.mapFromItem(barContent, pointX, pointY);
        return localPoint.x >= 0 && localPoint.x < item.width && localPoint.y >= 0 && localPoint.y < item.height;
    }

    function routeMenuPress(pointX, pointY) {
        if (!showBar)
            return false;
        if (containsBarPoint(mirrorStop, pointX, pointY)) {
            mirrorService.stop();
            return true;
        }
        if (notificationsEnabled && containsBarPoint(dateTimeTrigger, pointX, pointY)) {
            notificationCenterClicked();
            return true;
        }
        if (containsBarPoint(quickSettingsTrigger, pointX, pointY)) {
            quickSettingsClicked();
            return true;
        }
        if (containsBarPoint(clipboardTrigger, pointX, pointY)) {
            clipboardClicked();
            return true;
        }
        if (containsBarPoint(ttsTrigger, pointX, pointY)) {
            ttsClicked();
            return true;
        }
        if (containsBarPoint(sshSessionsTrigger, pointX, pointY)) {
            sshSessionsClicked();
            return true;
        }
        if (containsBarPoint(externalDrivesTrigger, pointX, pointY)) {
            externalDrivesClicked();
            return true;
        }
        if (containsBarPoint(systemStats, pointX, pointY)) {
            const statsPoint = systemStats.mapFromItem(barContent, pointX, pointY);
            return systemStats.routeMenuPress(statsPoint.x, statsPoint.y);
        }

        return false;
    }

    function routeMenuHover(pointX, pointY) {
        if (!showBar)
            return false;
        let target = null;
        if (containsBarPoint(mirrorStop, pointX, pointY))
            target = mirrorStop;
        else if (notificationsEnabled && containsBarPoint(dateTimeTrigger, pointX, pointY))
            target = dateTimeTrigger;
        else if (containsBarPoint(quickSettingsTrigger, pointX, pointY))
            target = quickSettingsTrigger;
        else if (containsBarPoint(clipboardTrigger, pointX, pointY))
            target = clipboardTrigger;
        else if (containsBarPoint(ttsTrigger, pointX, pointY))
            target = ttsTrigger;
        else if (containsBarPoint(sshSessionsTrigger, pointX, pointY))
            target = sshSessionsTrigger;
        else if (containsBarPoint(externalDrivesTrigger, pointX, pointY))
            target = externalDrivesTrigger;
        else if (containsBarPoint(systemStats.cpuTriggerItem, pointX, pointY))
            target = systemStats.cpuTriggerItem;
        else if (containsBarPoint(systemStats.ramTriggerItem, pointX, pointY))
            target = systemStats.ramTriggerItem;

        routedHoverItem = target;
        return target !== null;
    }

    function clearMenuHover() {
        routedHoverItem = null;
    }

    screen: targetScreen
    visible: showBar
    exclusiveZone: Theme.barHeight
    WlrLayershell.layer: bar.forceOverlay ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "qs-bar-blur"
    implicitHeight: Theme.barHeight
    color: Theme.barBg

    anchors {
        top: true
        left: true
        right: true
    }

    Item {
        id: barContent

        anchors.fill: parent

        // Handle unused right-clicks before Qt synthesizes a context-menu event.
        // Its context-menu delivery can crash on an unfocused layer-shell window.
        // Stay behind the controls so their own right-click actions take priority.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onWheel: wheel => {
                wheel.accepted = false;
            }
        }

        Rectangle {
            x: Math.round(bar.routedHoverPosition.x)
            y: Math.round(bar.routedHoverPosition.y)
            width: bar.routedHoverItem ? Math.round(bar.routedHoverItem.width) : 0
            height: bar.routedHoverItem ? Math.round(bar.routedHoverItem.height) : 0
            visible: bar.routedHoverItem !== null
            radius: Theme.radiusSmall
            color: Theme.hoverBg
        }

        Row {
            id: leftRow

            spacing: 0

            anchors {
                left: parent.left
                top: parent.top
            }

            WorkspaceStrip {
                visible: bar.showsItem("workspaces")
                compositorService: bar.compositorService
                targetScreen: bar.targetScreen
                screenName: bar.targetScreen ? bar.targetScreen.name : ""
                pinnedWorkspaceIds: bar.pinnedWorkspaceIds
                numberStyle: bar.workspaceNumberStyle
                barHeight: Theme.barHeight
            }

            SystemStats {
                id: systemStats

                visible: bar.showsItem("performance")
                detailsService: bar.systemDetailsService
                barHeight: Theme.barHeight
                cpuMenuOpen: bar.cpuStatsOpen
                ramMenuOpen: bar.ramStatsOpen
                onCpuClicked: bar.cpuStatsClicked()
                onRamClicked: bar.ramStatsClicked()
            }
        }

        DateTimeNotificationTrigger {
            id: dateTimeTrigger

            visible: bar.notificationsEnabled || showClock
            showClock: bar.showsItem("clock")
            showNotifications: bar.notificationsEnabled
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
            }

            barHeight: Theme.barHeight
            menuOpen: bar.notificationCenterOpen
            notificationStore: bar.notificationStore
            onNotificationCenterClicked: bar.notificationCenterClicked()
            onHoveredChanged: bar.notificationCenterHoveredChanged(hovered)
        }

        RowLayout {
            id: rightRow

            spacing: 0

            anchors {
                right: parent.right
                top: parent.top
            }

            BarIconButton {
                id: ttsTrigger

                visible: bar.showsItem("tts")

                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
                iconText: "󰔊"
                iconSize: 15
                menuOpen: bar.ttsOpen
                onClicked: bar.ttsClicked()
            }

            ExternalDriveButton {
                id: externalDrivesTrigger

                visible: bar.showsItem("drives")

                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
                menuOpen: bar.externalDrivesOpen
                onClicked: bar.externalDrivesClicked()
                onRightClicked: {
                    if (bar.externalDrivesService)
                        bar.externalDrivesService.refresh();
                }
            }

            SshSessionsButton {
                id: sshSessionsTrigger

                visible: bar.showsItem("ssh")

                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
                menuOpen: bar.sshSessionsOpen
                sshService: bar.sshSessionsService
                onClicked: bar.sshSessionsClicked()
                onRightClicked: {
                    if (bar.sshSessionsService)
                        bar.sshSessionsService.refresh();
                }
            }

            BarIconButton {
                id: clipboardTrigger

                visible: bar.showsItem("clipboard")

                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
                iconText: "󰅌"
                menuOpen: bar.clipboardOpen
                onClicked: bar.clipboardClicked()
            }

            Components.MirrorStopButton {
                id: mirrorStop

                service: bar.mirrorService
                compact: true
                routedHover: bar.routedHoverItem === mirrorStop
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            SystemTrayItems {
                targetScreen: bar.targetScreen
                visible: bar.showsItem("tray")
                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
            }

            InputLanguageIndicator {
                visible: bar.showsItem("language")
                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
                inputService: bar.inputService
            }

            QuickSettingsTrigger {
                id: quickSettingsTrigger

                visible: bar.showsItem("quickSettings")

                Layout.alignment: Qt.AlignVCenter
                barHeight: Theme.barHeight
                menuOpen: bar.quickSettingsOpen
                audioService: bar.audioService
                batteryService: bar.batteryService
                networkService: bar.networkService
                onClicked: bar.quickSettingsClicked()
            }
        }
    }
}
