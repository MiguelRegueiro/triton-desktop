import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../../theme/Theme.js" as Theme
import "../../theme" as ThemePrefs
import "../QuickSettingsStyle.js" as QS

Item {
    id: root

    required property var displayService
    property real scrollbarRightOffset: 0
    property bool menuOpen: false
    property bool showHeader: true
    property bool showAdvanced: false
    property string selectedOutput: ""
    property bool dragActive: false
    property var dragPosition: null
    property var dropPreview: null
    property var pendingPositions: null
    readonly property var selectedMonitor: displayService.monitors.find(m => m.name === (selectedOutput || displayService.primary)) || displayService.monitors[0] || null
    readonly property bool selectedIsPrimary: selectedMonitor !== null && selectedMonitor.name === displayService.primary
    readonly property bool selectedHasSecondaryBar: selectedMonitor !== null && !selectedMonitor.disabled && !selectedIsPrimary
        && displayService.mode === "extend" && displayService.displayCount > 1
    readonly property bool selectedBarVisible: selectedHasSecondaryBar
        && displayService.secondaryBarFor(selectedMonitor.name) !== "hidden"
    property bool editingBarItems: false
    onSelectedBarVisibleChanged: {
        if (!selectedBarVisible)
            editingBarItems = false;
    }
    onSelectedOutputChanged: editingBarItems = false
    readonly property var secondaryBarOptions: [
        { label: "Hidden", value: "hidden" },
        { label: "Shown", value: "shown" }
    ]
    readonly property var secondaryBarItems: [
        { label: "Workspaces", key: "workspaces" },
        { label: "Clock", key: "clock" },
        { label: "Performance (CPU and RAM)", key: "performance" },
        { label: "Input language", key: "language" },
        { label: "System tray", key: "tray" },
        { label: "Notification center", key: "notifications" },
        { label: "Quick Settings", key: "quickSettings" },
        { label: "Clipboard", key: "clipboard" },
        { label: "External drives", key: "drives" },
        { label: "SSH sessions", key: "ssh" },
        { label: "Text to speech", key: "tts" }
    ]
    readonly property real layoutMinX: displayService.monitors.length > 0 ? Math.min.apply(null, displayService.monitors.map(monitor => monitorX(monitor))) : 0
    readonly property real layoutMinY: displayService.monitors.length > 0 ? Math.min.apply(null, displayService.monitors.map(monitor => monitorY(monitor))) : 0
    readonly property real layoutMaxX: displayService.monitors.length > 0 ? Math.max.apply(null, displayService.monitors.map(monitor => monitorX(monitor) + logicalWidth(monitor))) : 1
    readonly property real layoutMaxY: displayService.monitors.length > 0 ? Math.max.apply(null, displayService.monitors.map(monitor => monitorY(monitor) + logicalHeight(monitor))) : 1
    readonly property real stackedHeight: displayService.monitors.reduce((sum, monitor) => sum + logicalHeight(monitor), 0)
    readonly property real layoutScale: Math.min(0.14, (layoutCanvas.width - 64) / Math.max(1, layoutMaxX - layoutMinX), (layoutCanvas.height - 86) / Math.max(1, layoutMaxY - layoutMinY, displayService.monitors.length === 2 ? stackedHeight : 1))
    readonly property real layoutOffsetX: Math.max(16, (layoutCanvas.width - (layoutMaxX - layoutMinX) * layoutScale) / 2)
    readonly property real layoutOffsetY: Math.max(16, (layoutCanvas.height - (layoutMaxY - layoutMinY) * layoutScale) / 2)
    readonly property var orientations: [
        { transform: 0, label: "Landscape (0°)" },
        { transform: 2, label: "Landscape (180°)" },
        { transform: 1, label: "Portrait (90°)" },
        { transform: 3, label: "Portrait (270°)" }
    ]
    readonly property var advertisedModes: modesFor(selectedMonitor)
    readonly property string selectedResolution: {
        if (!selectedMonitor)
            return "";
        const direct = selectedMonitor.width + "x" + selectedMonitor.height;
        if (advertisedModes.some(mode => mode.resolution === direct))
            return direct;
        const rotated = selectedMonitor.height + "x" + selectedMonitor.width;
        return advertisedModes.some(mode => mode.resolution === rotated) ? rotated : direct;
    }
    readonly property var resolutionOptions: {
        const resolutions = [];
        for (const mode of advertisedModes) {
            if (!resolutions.some(item => item.value === mode.resolution))
                resolutions.push({ label: mode.width + " × " + mode.height, value: mode.resolution, area: mode.width * mode.height });
        }
        return resolutions.sort((a, b) => b.area - a.area || b.value.localeCompare(a.value));
    }
    readonly property var refreshOptions: advertisedModes.filter(mode => mode.resolution === selectedResolution)
        .sort((a, b) => b.rate - a.rate)
        .map(mode => ({ label: (Number.isInteger(mode.rate) ? mode.rate : mode.rate.toFixed(2)) + " Hz", value: mode.value }))
    readonly property string selectedMode: {
        if (!selectedMonitor)
            return "";
        const match = advertisedModes.find(mode => mode.resolution === selectedResolution && Math.abs(mode.rate - selectedMonitor.refreshRate) < 0.15);
        return match ? match.value : "";
    }
    readonly property var scaleOptions: {
        const values = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 1.8, 2, 2.25, 2.5, 3];
        if (selectedMonitor && !values.some(value => Math.abs(value - selectedMonitor.scale) < 0.001))
            values.push(selectedMonitor.scale);
        return values.sort((a, b) => a - b).map(value => ({ label: Math.round(value * 100) + "%", value: String(value) }));
    }

    signal backClicked

    function modesFor(monitor) {
        const result = [];
        for (const advertised of (monitor && monitor.availableModes || [])) {
            const match = /^(\d+)x(\d+)@(\d+(?:\.\d+)?)Hz?$/.exec(advertised);
            if (!match)
                continue;
            const value = match[1] + "x" + match[2] + "@" + match[3];
            if (!result.some(mode => mode.value === value))
                result.push({ width: Number(match[1]), height: Number(match[2]), resolution: match[1] + "x" + match[2], rate: Number(match[3]), value: value });
        }
        return result;
    }

    function setResolution(resolution) {
        const matching = advertisedModes.filter(mode => mode.resolution === resolution).sort((a, b) => b.rate - a.rate);
        if (selectedMonitor && matching.length > 0)
            displayService.setOutputMode(selectedMonitor.name, matching[0].value);
    }

    function monitorX(monitor) {
        return pendingPositions && pendingPositions[monitor.name] ? pendingPositions[monitor.name].x : monitor.x;
    }

    function monitorY(monitor) {
        return pendingPositions && pendingPositions[monitor.name] ? pendingPositions[monitor.name].y : monitor.y;
    }

    function monitorScale(monitor) {
        const scale = Number(monitor && monitor.scale);
        return Number.isFinite(scale) && scale > 0 ? scale : 1;
    }

    function swapsAxes(monitor) {
        return [1, 3, 5, 7].indexOf(Number(monitor && monitor.transform) || 0) !== -1;
    }

    function logicalWidth(monitor) {
        return (swapsAxes(monitor) ? monitor.height : monitor.width) / monitorScale(monitor);
    }

    function logicalHeight(monitor) {
        return (swapsAxes(monitor) ? monitor.width : monitor.height) / monitorScale(monitor);
    }

    function workspaceLabel(output) {
        const ranges = displayService.rangesFor(output);
        if (ranges.length === 0)
            return "";
        return "Workspaces " + ranges.map(range => range.end === 99 ? range.start + "+"
            : range.start === range.end ? String(range.start) : range.start + "–" + range.end).join(", ");
    }

    function secondaryBarLabel(preference) {
        if (preference === "mixed")
            return "Mixed";
        return secondaryBarOptions.find(option => option.value === preference)?.label || "Hidden";
    }

    function orientationLabel(transform) {
        const option = orientations.find(item => item.transform === transform);
        if (option)
            return option.label;
        if (transform >= 4 && transform <= 7)
            return "Flipped (" + [0, 90, 180, 270][transform - 4] + "°)";
        return "Orientation";
    }

    function guidedOffset(desired, start, otherSize, movedSize) {
        // Only attract to an alignment when the pointer is actually near it.
        const guides = [start, start + (otherSize - movedSize) / 2, start + otherSize - movedSize];
        const nearest = guides.reduce((best, value) => Math.abs(value - desired) < Math.abs(best - desired) ? value : best, guides[0]);
        return Math.abs(nearest - desired) * layoutScale <= 5 ? nearest : desired;
    }

    function connectedPlacement(moved, candidate, monitors) {
        const rects = monitors.map(monitor => ({
            x: monitor.name === moved.name ? candidate.x : monitorX(monitor),
            y: monitor.name === moved.name ? candidate.y : monitorY(monitor),
            w: logicalWidth(monitor),
            h: logicalHeight(monitor)
        }));
        const seen = [0];
        for (let index = 0; index < seen.length; index++) {
            const a = rects[seen[index]];
            for (let next = 0; next < rects.length; next++) {
                if (seen.includes(next))
                    continue;
                const b = rects[next];
                const horizontal = (Math.abs(a.x + a.w - b.x) <= 1 || Math.abs(b.x + b.w - a.x) <= 1)
                    && a.y < b.y + b.h - 1 && b.y < a.y + a.h - 1;
                const vertical = (Math.abs(a.y + a.h - b.y) <= 1 || Math.abs(b.y + b.h - a.y) <= 1)
                    && a.x < b.x + b.w - 1 && b.x < a.x + a.w - 1;
                if (horizontal || vertical)
                    seen.push(next);
            }
        }
        return seen.length === rects.length;
    }

    function placementForDrag(moved, dragX, dragY) {
        if (Math.max(Math.abs(dragX), Math.abs(dragY)) < 4)
            return null;
        const monitors = displayService.monitors;
        const width = logicalWidth(moved);
        const height = logicalHeight(moved);
        const desiredX = monitorX(moved) + dragX / layoutScale;
        const desiredY = monitorY(moved) + dragY / layoutScale;
        const others = monitors.filter(monitor => monitor.name !== moved.name);
        let best = null;
        // Keep at least a small usable passage between screens. The other
        // coordinate remains free except near optional alignment guides.
        const minOverlap = 12 / layoutScale;
        for (const other of others) {
            const ow = logicalWidth(other);
            const oh = logicalHeight(other);
            const ox = monitorX(other);
            const oy = monitorY(other);
            const vertical = Math.min(minOverlap, height / 2, oh / 2);
            const horizontal = Math.min(minOverlap, width / 2, ow / 2);
            const guidedY = guidedOffset(desiredY, oy, oh, height);
            const guidedX = guidedOffset(desiredX, ox, ow, width);
            const y = Math.max(oy - height + vertical, Math.min(guidedY, oy + oh - vertical));
            const x = Math.max(ox - width + horizontal, Math.min(guidedX, ox + ow - horizontal));
            const candidates = [
                { x: ox - width, y: y, direction: "left" },
                { x: ox + ow, y: y, direction: "right" },
                { x: x, y: oy - height, direction: "above" },
                { x: x, y: oy + oh, direction: "below" }
            ];
            for (const candidate of candidates) {
                const collides = others.some(monitor => {
                    const mx = monitorX(monitor);
                    const my = monitorY(monitor);
                    const mw = logicalWidth(monitor);
                    const mh = logicalHeight(monitor);
                    return candidate.x < mx + mw - 1 && mx < candidate.x + width - 1 &&
                           candidate.y < my + mh - 1 && my < candidate.y + height - 1;
                });
                if (collides || !connectedPlacement(moved, candidate, monitors))
                    continue;
                const distance = (candidate.x - desiredX) ** 2 + (candidate.y - desiredY) ** 2;
                if (!best || distance < best.distance)
                    best = { x: candidate.x, y: candidate.y, direction: candidate.direction, target: other.name, distance: distance };
            }
        }
        return best;
    }

    function snapLayout(moved, best) {
        if (!best)
            return;
        const monitors = displayService.monitors;
        const positions = {};
        const pending = {};
        const minX = Math.min(best.x, ...monitors.filter(m => m.name !== moved.name).map(m => m.x));
        const minY = Math.min(best.y, ...monitors.filter(m => m.name !== moved.name).map(m => m.y));
        for (const monitor of monitors) {
            const x = monitor.name === moved.name ? best.x : monitor.x;
            const y = monitor.name === moved.name ? best.y : monitor.y;
            pending[monitor.name] = { x: x, y: y };
            positions[monitor.name] = Math.round(x - minX) + "x" + Math.round(y - minY);
        }
        pendingPositions = pending;
        displayService.setLayout(positions);
    }

    function finishDrag(moved, commit) {
        if (!dragActive)
            return;
        if (commit && dropPreview)
            snapLayout(moved, dropPreview);
        dragActive = false;
        dragPosition = null;
        dropPreview = null;
    }

    Connections {
        target: root.displayService
        function onMonitorsChanged() {
            if (root.pendingPositions && !root.displayService.busy)
                root.pendingPositions = null;
        }
    }

    implicitHeight: 620

    Flickable {
        id: displaysScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: displayContent.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        ColumnLayout {
            id: displayContent
            width: Math.max(0, displaysScroll.width - 28)
            height: implicitHeight
            spacing: 10

        Rectangle {
            visible: root.showHeader
            Layout.fillWidth: true
            border.color: QS.cardBorder
            border.width: 1
            color: QS.cardBg
            Layout.preferredHeight: 52
            radius: 18

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 12
                spacing: 8

                Rectangle {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 44
                    radius: 22
                    color: backHover.hovered ? QS.chipBgHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        color: Theme.textPrimary
                        font.family: Theme.fontIcons
                        font.pixelSize: 18
                        text: "󰁍"
                    }
                    HoverHandler { id: backHover; blocking: false; cursorShape: Qt.ArrowCursor }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.ArrowCursor; onClicked: root.backClicked() }
                }
                Text {
                    Layout.fillWidth: true
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    text: "Settings"
                }
                Text {
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    text: root.displayService.displayCount + " connected"
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    {
                        label: "Extend",
                        mode: "extend",
                        icon: "󰹑",
                        iconSize: 17
                    },
                    {
                        label: "Duplicate",
                        mode: "duplicate",
                        icon: "󰌢",
                        iconSize: 20
                    }
                ]

                delegate: Rectangle {
                    readonly property bool active: root.displayService.mode === modelData.mode
                    required property var modelData

                    Layout.fillWidth: true
                    border.color: active ? ThemePrefs.AccentService.tileActiveBorder : QS.cardBorder
                    border.width: 1
                    color: active ? ThemePrefs.AccentService.tileActiveBg : QS.cardBg
                    height: 54
                    radius: 16

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            color: parent.parent.active ? "white" : Theme.textPrimary
                            font.family: Theme.fontIcons
                            font.pixelSize: parent.parent.modelData.iconSize
                            text: parent.parent.modelData.icon
                        }
                        Text {
                            color: parent.parent.active ? "white" : Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            text: parent.parent.modelData.label
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.ArrowCursor
                        enabled: !root.displayService.busy

                        onClicked: root.displayService.setMode(parent.modelData.mode)
                    }
                }
            }
        }
        Rectangle {
            id: layoutCanvas

            Layout.fillWidth: true
            Layout.preferredHeight: root.showAdvanced ? 360 : 400
            clip: true
            color: QS.cardBg
            radius: 16
            border.width: 1
            border.color: QS.cardBorder

            Repeater {
                model: root.displayService.monitors

                delegate: Rectangle {
                    id: layoutMonitor

                    required property int index
                    required property var modelData
                    readonly property bool primary: modelData.name === root.displayService.primary
                    readonly property bool selected: root.selectedMonitor && modelData.name === root.selectedMonitor.name
                    readonly property real logicalWidth: root.logicalWidth(modelData)
                    readonly property real logicalHeight: root.logicalHeight(modelData)
                    readonly property real baseX: root.layoutOffsetX + (root.monitorX(modelData) - root.layoutMinX) * root.layoutScale
                    readonly property real baseY: root.layoutOffsetY + (root.monitorY(modelData) - root.layoutMinY) * root.layoutScale

                    x: Math.round(baseX + (root.dragPosition && root.dragPosition.name === modelData.name ? root.dragPosition.dx : 0))
                    y: Math.round(baseY + (root.dragPosition && root.dragPosition.name === modelData.name ? root.dragPosition.dy : 0))
                    visible: root.displayService.mode === "extend"
                    width: Math.max(80, Math.round(logicalWidth * root.layoutScale))
                    height: Math.max(72, Math.round(logicalHeight * root.layoutScale))
                    radius: 12
                    color: selected ? ThemePrefs.AccentService.tileActiveBg : Qt.rgba(0.22, 0.22, 0.23, 0.95)
                    border.width: selected ? 2 : 1
                    border.color: selected ? Qt.lighter(ThemePrefs.AccentService.accent, 1.3) : QS.cardBorderHover
                    z: dragArea.pressed ? 2 : 1

                    Behavior on x { enabled: !dragArea.pressed; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: !dragArea.pressed; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                    Text {
                        visible: layoutMonitor.primary
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 9
                        anchors.rightMargin: 11
                        text: "Primary"
                        color: layoutMonitor.selected ? Theme.textPrimary : ThemePrefs.AccentService.accent
                        font.family: Theme.fontUi
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: layoutMonitor.index + 1
                            font.family: Theme.fontUi
                            font.pixelSize: 29
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: layoutMonitor.modelData.name
                            font.family: Theme.fontUi
                            font.pixelSize: 10
                            color: Theme.textDim
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        visible: workspaceText.text.length > 0
                        width: Math.min(workspaceText.implicitWidth + 14, parent.width - 12)
                        height: 18
                        radius: 9
                        color: primary ? Qt.rgba(1, 1, 1, 0.16) : QS.cardBg

                        Text {
                            id: workspaceText

                            anchors.centerIn: parent
                            text: root.workspaceLabel(modelData.name)
                            width: parent.width - 14
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.family: Theme.fontUi
                            font.pixelSize: 9
                            font.weight: Font.Medium
                            color: primary ? "white" : Theme.textDim
                        }
                    }

                    MouseArea {
                        id: dragArea

                        property var pressPoint: null

                        anchors.fill: parent
                        enabled: root.displayService.mode === "extend" && !root.displayService.busy
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        onPressed: mouse => {
                            pressPoint = layoutMonitor.mapToItem(layoutCanvas, mouse.x, mouse.y);
                            root.dragActive = true;
                            root.selectedOutput = modelData.name;
                            root.dragPosition = { name: modelData.name, dx: 0, dy: 0 };
                            root.dropPreview = null;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed || !pressPoint)
                                return;
                            const point = layoutMonitor.mapToItem(layoutCanvas, mouse.x, mouse.y);
                            const dx = point.x - pressPoint.x;
                            const dy = point.y - pressPoint.y;
                            root.dragPosition = { name: modelData.name, dx: dx, dy: dy };
                            root.dropPreview = root.placementForDrag(modelData, dx, dy);
                        }
                        function finish(commit) {
                            root.finishDrag(modelData, commit);
                            pressPoint = null;
                        }
                        onReleased: finish(true)
                        onCanceled: finish(false)
                        onPressedChanged: if (!pressed && root.dragActive) finish(true)
                    }

                    // Recover if a release is lost while the delegate is being
                    // moved under the pointer. This prevents a stale drag
                    // offset or drop hint from becoming the map's resting UI.
                    Timer {
                        interval: 60
                        repeat: true
                        running: root.dragActive && root.dragPosition && root.dragPosition.name === layoutMonitor.modelData.name
                        onTriggered: if (!dragArea.pressed) root.finishDrag(layoutMonitor.modelData, true)
                    }
                }
            }

            Rectangle {
                visible: root.displayService.mode === "duplicate" && root.displayService.monitors.length > 0
                width: Math.min(280, parent.width - 64)
                height: 150
                x: Math.round((parent.width - width) / 2)
                y: Math.round((parent.height - height) / 2 + 8)
                radius: 14
                color: ThemePrefs.AccentService.tileActiveBg
                border.width: 2
                border.color: ThemePrefs.AccentService.accent

                Row {
                    anchors.centerIn: parent
                    spacing: 12

                    Repeater {
                        model: root.displayService.monitors.length

                        delegate: Row {
                            required property int index
                            spacing: 12

                            Item {
                                visible: parent.index > 0
                                width: visible ? 1 : 0
                                height: 40

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 1
                                    height: 19
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                }
                            }
                            Text {
                                text: parent.index + 1
                                font.family: Theme.fontUi
                                font.pixelSize: 33
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                width: dropHint.implicitWidth + 24
                height: 26
                radius: 13
                color: ThemePrefs.AccentService.tileActiveBg
                border.color: ThemePrefs.AccentService.accent
                border.width: 1
                visible: root.displayService.mode === "extend" && root.dragActive && root.dropPreview !== null
                z: 3

                Text {
                    id: dropHint
                    anchors.centerIn: parent
                    text: root.dropPreview ? "Place " + root.dropPreview.direction + " " + root.dropPreview.target : ""
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: root.displayService.mode === "duplicate" && root.displayService.monitors.length > 1

            Repeater {
                model: root.displayService.monitors

                delegate: Rectangle {
                    required property int index
                    required property var modelData
                    readonly property bool selected: root.selectedMonitor && root.selectedMonitor.name === modelData.name
                    readonly property bool primary: modelData.name === root.displayService.primary

                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 12
                    color: selected ? ThemePrefs.AccentService.tileActiveBg : QS.cardBg
                    border.width: 1
                    border.color: selected ? ThemePrefs.AccentService.accent : QS.cardBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 6

                        Text {
                            text: (parent.parent.index + 1) + "  " + parent.parent.modelData.name
                            color: Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: parent.parent.selected ? Font.DemiBold : Font.Normal
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: parent.parent.primary
                            text: "Primary"
                            color: parent.parent.selected ? Theme.textPrimary : ThemePrefs.AccentService.accent
                            font.family: Theme.fontUi
                            font.pixelSize: 10
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedOutput = parent.modelData.name
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            visible: root.selectedMonitor !== null
            spacing: 8

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    const monitor = root.selectedMonitor;
                    if (!monitor)
                        return "";
                    const name = monitor.name.startsWith("eDP-") ? "Built-in display" : monitor.model || monitor.name;
                    return "Selected display · " + name;
                }
                color: Theme.settingsSectionHeading.color
                font.family: Theme.settingsSectionHeading.fontFamily
                font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                font.weight: Theme.settingsSectionHeading.fontWeight
            }
            Rectangle {
                visible: root.displayService.monitors.length > 1 && !root.selectedIsPrimary
                Layout.preferredWidth: 112
                Layout.preferredHeight: 30
                radius: 10
                color: primaryHover.hovered ? QS.chipBgHover : QS.chipBg

                Text {
                    anchors.centerIn: parent
                    text: "Make primary"
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                }
                HoverHandler { id: primaryHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    enabled: parent.visible && root.selectedMonitor !== null && !root.displayService.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.displayService.setPrimary(root.selectedMonitor.name)
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: barCardContent.implicitHeight
            visible: root.showAdvanced && root.selectedHasSecondaryBar
            radius: 16
            color: QS.cardBg
            border.width: 1
            border.color: QS.cardBorder

            ColumnLayout {
                id: barCardContent
                anchors.fill: parent
                spacing: 8

                GridLayout {
                    id: barCardHeader
                    Layout.fillWidth: true
                    columns: width >= 700 && root.selectedBarVisible ? 2 : 1
                    uniformCellWidths: true
                    columnSpacing: 8
                    rowSpacing: 0

                    DisplayOptionRow {
                        readonly property string preference: root.selectedMonitor ? root.displayService.secondaryBarFor(root.selectedMonitor.name) : "hidden"
                        label: "Top bar"
                        embedded: true
                        valueText: root.secondaryBarLabel(preference)
                        options: root.secondaryBarOptions
                        currentValue: preference
                        busy: root.displayService.busy
                        onChosen: value => root.displayService.setSecondaryBar(root.selectedMonitor.name, value)
                    }
                    Controls.Button {
                        id: barItemsButton
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.bottomMargin: barCardHeader.columns === 1 ? 10 : 0
                        visible: root.selectedBarVisible
                        leftPadding: 14
                        rightPadding: 14
                        hoverEnabled: true
                        text: "Top bar items"
                        Accessible.description: root.editingBarItems ? "Collapse top bar items" : "Expand top bar items"
                        onClicked: root.editingBarItems = !root.editingBarItems

                        background: Rectangle {
                            radius: 10
                            color: barItemsButton.hovered || root.editingBarItems ? QS.chipBgHover : QS.chipBg
                            border.width: 1
                            border.color: barItemsButton.visualFocus ? ThemePrefs.AccentService.accent : QS.chipBorder
                        }
                        contentItem: RowLayout {
                            Text {
                                Layout.fillWidth: true
                                text: barItemsButton.text
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                            }
                            Text {
                                text: root.editingBarItems ? "󰅃" : "󰅀"
                                color: Theme.textDim
                                font.family: Theme.fontIcons
                                font.pixelSize: 14
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 14
                    Layout.rightMargin: 14
                    Layout.preferredHeight: 1
                    visible: root.selectedBarVisible && root.editingBarItems
                    color: QS.cardBorder
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 14
                    Layout.rightMargin: 14
                    Layout.topMargin: 2
                    Layout.bottomMargin: 14
                    visible: root.selectedBarVisible && root.editingBarItems
                    columns: width >= 620 ? 3 : width >= 400 ? 2 : 1
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: root.secondaryBarItems

                        delegate: Controls.CheckBox {
                            id: barItemToggle
                            required property var modelData
                            readonly property var items: root.selectedMonitor
                                ? root.displayService.secondaryBarItemsFor(root.selectedMonitor.name) : ({})
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 34
                            leftPadding: 10
                            rightPadding: 10
                            hoverEnabled: true
                            text: modelData.label
                            font.family: Theme.fontUi
                            font.pixelSize: 13
                            enabled: !root.displayService.busy
                            checked: items[modelData.key] === true
                            nextCheckState: function() {
                                root.displayService.setSecondaryBarItem(root.selectedMonitor.name, modelData.key, !checked);
                                return checkState;
                            }
                            background: Rectangle {
                                radius: 8
                                color: barItemToggle.hovered ? QS.chipBgHover : QS.chipBg
                            }
                            contentItem: Text {
                                text: barItemToggle.text
                                font: barItemToggle.font
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                                leftPadding: barItemToggle.indicator.width + barItemToggle.spacing
                            }
                            indicator: Rectangle {
                                implicitWidth: 18
                                implicitHeight: 18
                                x: barItemToggle.leftPadding
                                y: Math.round((barItemToggle.height - height) / 2)
                                radius: 5
                                color: barItemToggle.checked ? ThemePrefs.AccentService.tileActiveBg : QS.cardBg
                                border.width: 1
                                border.color: barItemToggle.visualFocus ? ThemePrefs.AccentService.accent : QS.cardBorder

                                Text {
                                    anchors.centerIn: parent
                                    visible: barItemToggle.checked
                                    text: "✓"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }
                }
            }
        }
        GridLayout {
            Layout.fillWidth: true
            visible: root.selectedMonitor !== null
            columns: root.showAdvanced ? 2 : 1
            columnSpacing: 8
            rowSpacing: 8

            DisplayOptionRow {
                label: "Orientation"
                valueText: root.orientationLabel(root.selectedMonitor ? root.selectedMonitor.transform : 0)
                options: root.orientations.map(item => ({ label: item.label, value: String(item.transform) }))
                currentValue: root.selectedMonitor ? String(root.selectedMonitor.transform) : ""
                busy: root.displayService.busy
                visible: root.selectedMonitor !== null
                onChosen: transform => root.displayService.rotate(root.selectedMonitor.name, Number(transform))
            }
            DisplayOptionRow {
                label: "Resolution"
                valueText: root.selectedResolution.replace("x", " × ")
                options: root.resolutionOptions
                currentValue: root.selectedResolution
                busy: root.displayService.busy
                visible: root.showAdvanced && root.selectedMonitor !== null
                onChosen: resolution => root.setResolution(resolution)
            }
            DisplayOptionRow {
                label: "Refresh rate"
                valueText: root.selectedMonitor ? (Number.isInteger(root.selectedMonitor.refreshRate)
                           ? root.selectedMonitor.refreshRate : root.selectedMonitor.refreshRate.toFixed(2)) + " Hz" : ""
                options: root.refreshOptions
                currentValue: root.selectedMode
                busy: root.displayService.busy
                visible: root.showAdvanced && root.selectedMonitor !== null
                onChosen: mode => root.displayService.setOutputMode(root.selectedMonitor.name, mode)
            }
            DisplayOptionRow {
                label: "Scale"
                valueText: root.selectedMonitor ? Math.round(root.selectedMonitor.scale * 100) + "%" : ""
                options: root.scaleOptions
                currentValue: root.selectedMonitor ? String(root.selectedMonitor.scale) : ""
                busy: root.displayService.busy
                visible: root.showAdvanced && root.selectedMonitor !== null
                onChosen: scale => root.displayService.setScale(root.selectedMonitor.name, scale)
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 8
            Layout.preferredHeight: 1
            visible: root.showAdvanced && root.selectedMonitor !== null
            color: QS.cardBorder
        }
        Text {
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            visible: root.showAdvanced
            text: "Shared display settings"
            color: Theme.settingsSectionHeading.color
            font.family: Theme.settingsSectionHeading.fontFamily
            font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
            font.weight: Theme.settingsSectionHeading.fontWeight
        }
        GridLayout {
            Layout.fillWidth: true
            visible: root.showAdvanced
            columns: width >= 700 ? 2 : 1
            columnSpacing: 8
            rowSpacing: 8

            DisplayOptionRow {
                readonly property string preference: root.displayService.secondaryBarSummary
                label: "Secondary top bars"
                valueText: root.secondaryBarLabel(preference)
                options: root.secondaryBarOptions
                currentValue: preference
                busy: root.displayService.busy
                visible: root.displayService.mode === "extend" && root.displayService.displayCount > 1
                onChosen: value => root.displayService.setSecondaryBar("all", value)
            }
            DisplayOptionRow {
                label: "Workspace numbers"
                currentValue: root.displayService.workspaceNumberStyle
                options: [
                    { label: "Arabic (1, 2, 3)", value: "arabic" },
                    { label: "Kanji (一、二、三)", value: "kanji" },
                    { label: "Kanji 1–9, Arabic 10+", value: "mixed" }
                ]
                valueText: options.find(option => option.value === currentValue)?.label || "Kanji (一、二、三)"
                busy: root.displayService.busy
                onChosen: value => root.displayService.setWorkspaceNumberStyle(value)
            }
        }
        WorkspaceAssignmentsEditor {
            Layout.fillWidth: true
            visible: root.showAdvanced && root.displayService.mode === "extend" && root.displayService.displayCount > 1
            displayService: root.displayService
        }
        Text {
            Layout.fillWidth: true
            color: "#ef8d8d"
            font.family: Theme.fontUi
            font.pixelSize: 11
            text: root.displayService.lastError
            visible: root.displayService.lastError.length > 0
        }
    }
    }
    Item {
        id: displaysScrollTrack
        width: 14
        z: 10
        visible: displaysScroll.contentHeight > displaysScroll.height + 1
        readonly property real thumbHeight: Math.max(28, height * displaysScroll.visibleArea.heightRatio)
        readonly property real maxContentY: Math.max(0, displaysScroll.contentHeight - displaysScroll.height)

        function moveTo(pointerY) {
            const travel = Math.max(1, height - thumbHeight);
            const next = Math.max(0, Math.min(travel, pointerY - thumbHeight / 2));
            displaysScroll.contentY = maxContentY * next / travel;
        }

        anchors {
            top: displaysScroll.top
            bottom: displaysScroll.bottom
            right: displaysScroll.right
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
            id: displaysScrollThumb
            width: displaysScrollDrag.containsMouse || displaysScrollDrag.pressed ? 9 : 5
            height: displaysScrollTrack.thumbHeight
            radius: width / 2
            color: Qt.rgba(0.851, 0.867, 0.902, displaysScrollDrag.containsMouse || displaysScrollDrag.pressed ? 0.68 : 0.42)
            x: (parent.width - width) / 2
            y: displaysScrollTrack.maxContentY > 0
               ? (parent.height - height) * displaysScroll.contentY / displaysScrollTrack.maxContentY
               : 0
            Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: displaysScrollDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => displaysScrollTrack.moveTo(mouse.y)
            onPositionChanged: mouse => { if (pressed) displaysScrollTrack.moveTo(mouse.y); }
        }
    }
}
