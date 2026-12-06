import QtQuick
import "../theme/Theme.js" as Theme

Row {
    id: root

    required property var detailsService
    property int barHeight: 34
    property bool cpuMenuOpen: false
    property bool ramMenuOpen: false
    readonly property int cpuPct: detailsService.barCpuPct
    readonly property real ramUsedGb: detailsService.barRamUsedGb
    property alias cpuTriggerItem: cpuTrigger
    property alias ramTriggerItem: ramTrigger

    spacing: 0

    signal cpuClicked()
    signal ramClicked()

    function containsPoint(item, pointX, pointY) {
        const localPoint = item.mapFromItem(root, pointX, pointY);
        return localPoint.x >= 0 && localPoint.x < item.width && localPoint.y >= 0 && localPoint.y < item.height;
    }

    function routeMenuPress(pointX, pointY) {
        if (containsPoint(cpuTrigger, pointX, pointY)) {
            cpuClicked();
            return true;
        }
        if (containsPoint(ramTrigger, pointX, pointY)) {
            ramClicked();
            return true;
        }

        return false;
    }

    // ── CPU display ────────────────────────────────────────────
    Rectangle {
        id: cpuTrigger

        height: Math.min(root.barHeight, Theme.barItemHeight)
        implicitWidth: cpuRow.implicitWidth + 20
        radius: Theme.radiusSmall
        color: cpuHover.hovered || root.cpuMenuOpen ? Theme.hoverBg : "transparent"
        anchors.verticalCenter: parent.verticalCenter

        Row {
            id: cpuRow

            anchors.centerIn: parent
            spacing: 5

            Text {
                text: "󰍛"
                font.family: Theme.fontIcons
                font.pixelSize: 13 + Theme.fontSizeDelta
                font.weight: Font.DemiBold
                color: root.cpuPct >= Theme.cpuCritThreshold ? Theme.red : root.cpuPct >= Theme.cpuWarnThreshold ? Theme.yellow : Theme.textPrimary
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.cpuPct >= 0 ? root.cpuPct + "%" : "…"
                font.family: Theme.fontUi
                font.pixelSize: 13 + Theme.fontSizeDelta
                font.weight: Font.DemiBold
                color: root.cpuPct >= Theme.cpuCritThreshold ? Theme.red : root.cpuPct >= Theme.cpuWarnThreshold ? Theme.yellow : Theme.textPrimary
                anchors.verticalCenter: parent.verticalCenter
            }

        }
        HoverHandler {
            id: cpuHover

            blocking: false
            cursorShape: Qt.ArrowCursor
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cpuClicked()
        }

        Behavior on color {
            ColorAnimation {
                duration: Theme.hoverAnimDuration
            }

        }

    }
    // ── RAM display ────────────────────────────────────────────
    Rectangle {
        id: ramTrigger

        height: Math.min(root.barHeight, Theme.barItemHeight)
        implicitWidth: ramRow.implicitWidth + 20
        radius: Theme.radiusSmall
        color: ramHover.hovered || root.ramMenuOpen ? Theme.hoverBg : "transparent"
        anchors.verticalCenter: parent.verticalCenter

        Row {
            id: ramRow

            anchors.centerIn: parent
            spacing: 5

            Text {
                text: "󰒋"
                font.family: Theme.fontIcons
                font.pixelSize: 13 + Theme.fontSizeDelta
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.ramUsedGb >= 0 ? root.ramUsedGb.toFixed(1) + "GB" : "…"
                font.family: Theme.fontUi
                font.pixelSize: 13 + Theme.fontSizeDelta
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                anchors.verticalCenter: parent.verticalCenter
            }

        }

        HoverHandler {
            id: ramHover

            blocking: false
            cursorShape: Qt.ArrowCursor
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.ramClicked()
        }

        Behavior on color {
            ColorAnimation {
                duration: Theme.hoverAnimDuration
            }

        }
    }
}
