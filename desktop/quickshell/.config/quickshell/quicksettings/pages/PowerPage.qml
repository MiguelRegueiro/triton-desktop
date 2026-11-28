import QtQuick
import QtQuick.Layouts
import "../../theme/Theme.js" as Theme
import "../../theme" as ThemePrefs
import "../QuickSettingsStyle.js" as QS

Item {
    id: root

    required property var powerService
    property real scrollbarRightOffset: 0
    readonly property bool available: powerService && powerService.available
    readonly property var policy: powerService || ({ screenOff: 0, lock: 20, suspend: 0, powerButton: "system", keepAwake: false, busy: true, lastError: "", available: false })
    readonly property var timerOptions: [
        { label: "Never", value: "0" },
        { label: "2 minutes", value: "2" },
        { label: "5 minutes", value: "5" },
        { label: "10 minutes", value: "10" },
        { label: "15 minutes", value: "15" },
        { label: "20 minutes", value: "20" },
        { label: "30 minutes", value: "30" },
        { label: "45 minutes", value: "45" },
        { label: "1 hour", value: "60" },
        { label: "90 minutes", value: "90" },
        { label: "2 hours", value: "120" }
    ]
    readonly property var buttonOptions: [
        { label: "System default", value: "system" },
        { label: "Lock", value: "lock" },
        { label: "Suspend", value: "suspend" },
        { label: "Shut down", value: "shutdown" },
        { label: "Restart", value: "reboot" },
        { label: "Do nothing", value: "nothing" }
    ]

    function timerLabel(value) {
        const option = timerOptions.find(item => Number(item.value) === value);
        return option ? option.label : "Never";
    }

    function buttonLabel(value) {
        const option = buttonOptions.find(item => item.value === value);
        return option ? option.label : "System default";
    }

    Flickable {
        id: powerScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: powerContent.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        ColumnLayout {
            id: powerContent
            width: Math.max(0, powerScroll.width - 28)
            spacing: 12
            visible: root.available

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            radius: 16
            color: root.policy.keepAwake ? ThemePrefs.AccentService.tileActiveBg : QS.cardBg
            border.width: 1
            border.color: root.policy.keepAwake ? ThemePrefs.AccentService.tileActiveBorder : QS.cardBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 16
                spacing: 12
                Text {
                    text: "\uf0f4"
                    font.family: Theme.fontIcons
                    font.pixelSize: 22
                    color: Theme.textPrimary
                }
                Text {
                    Layout.fillWidth: true
                    text: "Keep awake"
                    font.family: Theme.fontUi
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                }
                Rectangle {
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 28
                    radius: 14
                    color: root.policy.keepAwake ? "#e6efff" : QS.chipBg
                    Rectangle {
                        width: 20; height: 20; radius: 10
                        x: root.policy.keepAwake ? parent.width - width - 4 : 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.policy.keepAwake ? ThemePrefs.AccentService.tileActiveBg : Theme.textDim
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.powerService !== undefined && !root.policy.busy
                cursorShape: Qt.PointingHandCursor
                onClicked: root.powerService.toggleKeepAwake()
            }
        }

        Text {
            Layout.topMargin: 12
            text: "When idle"
            color: Theme.settingsSectionHeading.color
            font.family: Theme.settingsSectionHeading.fontFamily
            font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
            font.weight: Theme.settingsSectionHeading.fontWeight
        }

        DisplayOptionRow {
            label: "Turn screens off"
            valueText: root.timerLabel(root.policy.screenOff)
            currentValue: String(root.policy.screenOff)
            options: root.timerOptions
            busy: root.policy.busy
            openBelow: true
            onChosen: value => root.powerService.setTimer("screenOff", value)
        }
        DisplayOptionRow {
            label: "Lock screen"
            valueText: root.timerLabel(root.policy.lock)
            currentValue: String(root.policy.lock)
            options: root.timerOptions
            busy: root.policy.busy
            openBelow: true
            onChosen: value => root.powerService.setTimer("lock", value)
        }
        DisplayOptionRow {
            label: "Suspend"
            valueText: root.timerLabel(root.policy.suspend)
            currentValue: String(root.policy.suspend)
            options: root.timerOptions
            busy: root.policy.busy
            openBelow: true
            onChosen: value => root.powerService.setTimer("suspend", value)
        }

        Text {
            Layout.topMargin: 16
            text: "Hardware"
            color: Theme.settingsSectionHeading.color
            font.family: Theme.settingsSectionHeading.fontFamily
            font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
            font.weight: Theme.settingsSectionHeading.fontWeight
        }
        DisplayOptionRow {
            label: "Power button"
            valueText: root.buttonLabel(root.policy.powerButton)
            currentValue: root.policy.powerButton
            options: root.buttonOptions
            busy: root.policy.busy
            onChosen: value => root.powerService.setPowerButton(value)
        }

        Text {
            visible: root.policy.lastError !== ""
            Layout.fillWidth: true
            text: root.policy.lastError
            color: "#f2a6a6"
            font.family: Theme.fontUi
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        }
    }

    Item {
        id: powerScrollTrack
        width: 14
        z: 10
        visible: powerScroll.contentHeight > powerScroll.height + 1
        readonly property real thumbHeight: Math.max(28, height * powerScroll.visibleArea.heightRatio)
        readonly property real maxContentY: Math.max(0, powerScroll.contentHeight - powerScroll.height)

        function moveTo(pointerY) {
            const travel = Math.max(1, height - thumbHeight);
            const next = Math.max(0, Math.min(travel, pointerY - thumbHeight / 2));
            powerScroll.contentY = maxContentY * next / travel;
        }

        anchors {
            top: powerScroll.top
            bottom: powerScroll.bottom
            right: powerScroll.right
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
            id: powerScrollThumb
            width: powerScrollDrag.containsMouse || powerScrollDrag.pressed ? 9 : 5
            height: powerScrollTrack.thumbHeight
            radius: width / 2
            color: Qt.rgba(0.851, 0.867, 0.902, powerScrollDrag.containsMouse || powerScrollDrag.pressed ? 0.68 : 0.42)
            x: (parent.width - width) / 2
            y: powerScrollTrack.maxContentY > 0
               ? (parent.height - height) * powerScroll.contentY / powerScrollTrack.maxContentY
               : 0
            Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: powerScrollDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => powerScrollTrack.moveTo(mouse.y)
            onPositionChanged: mouse => { if (pressed) powerScrollTrack.moveTo(mouse.y); }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !root.available
        width: Math.min(parent.width - 48, 480)
        text: "Power policy settings are not available on this platform yet."
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        font.family: Theme.fontUi
        font.pixelSize: 14
        color: Theme.textDim
    }
}
