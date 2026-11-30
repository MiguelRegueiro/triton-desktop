import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme

Item {
    id: root

    required property var platformService
    required property var compositorService
    required property var systemDetailsService
    property real scrollbarRightOffset: 0

    property string desktopVersion: "Loading…"
    property string quickshellVersion: "Loading…"
    property string compositorVersion: compositorLabel
    readonly property string compositorName: {
        const name = compositorService && compositorService.backendName ? String(compositorService.backendName) : "unknown";
        return name.length > 0 ? name.charAt(0).toUpperCase() + name.slice(1) : "Unknown";
    }
    readonly property string compositorLabel: compositorName

    function refresh() {
        if (systemDetailsService) {
            systemDetailsService.refreshAbout();
            systemDetailsService.refreshCpu();
            systemDetailsService.refreshRam();
        }

        desktopVersionProcess.running = true;
        quickshellVersionProcess.running = true;
        if (compositorService && compositorService.backendName === "hyprland") {
            compositorVersionProcess.command = ["Hyprland", "--version"];
            compositorVersionProcess.running = true;
        } else if (compositorService && compositorService.backendName === "niri") {
            compositorVersionProcess.command = ["niri", "--version"];
            compositorVersionProcess.running = true;
        } else {
            root.compositorVersion = root.compositorName;
        }
    }

    onVisibleChanged: if (visible) Qt.callLater(root.refresh)

    Process {
        id: desktopVersionProcess

        command: [
            "sh", "-c",
            "asset=$(realpath \"$1\") || exit 1; git -C \"$(dirname \"$asset\")\" describe --tags --always --dirty",
            "triton-about-version",
            Quickshell.shellPath("assets/triton-desktop-logo.png")
        ]

        stdout: StdioCollector {
            id: desktopVersionOutput
            waitForEnd: true
            onStreamFinished: {
                const revision = desktopVersionOutput.text.trim();
                if (revision.length > 0)
                    root.desktopVersion = /^v?\d+\.\d+/.test(revision) ? revision : `Git · ${revision}`;
            }
        }

        onExited: (exitCode) => {
            if (exitCode !== 0)
                root.desktopVersion = "Git checkout";
        }
    }

    Process {
        id: quickshellVersionProcess

        command: ["qs", "--version"]

        stdout: StdioCollector {
            id: quickshellVersionOutput
            waitForEnd: true
            onStreamFinished: {
                const output = quickshellVersionOutput.text.trim();
                const match = output.match(/Quickshell\s+([^\s]+)/i);
                root.quickshellVersion = match ? match[1] : (output.split(/\r?\n/)[0] || "Unavailable");
            }
        }

        onExited: (exitCode) => {
            if (exitCode !== 0)
                root.quickshellVersion = "Unavailable";
        }
    }

    Process {
        id: compositorVersionProcess

        stdout: StdioCollector {
            id: compositorVersionOutput
            waitForEnd: true
            onStreamFinished: {
                const firstLine = compositorVersionOutput.text.trim().split(/\r?\n/)[0] || "";
                const version = firstLine.match(/\b\d+\.\d+(?:\.\d+)?\b/);
                root.compositorVersion = version ? `${root.compositorName} ${version[0]}` : root.compositorName;
            }
        }

        onExited: (exitCode) => {
            if (exitCode !== 0)
                root.compositorVersion = root.compositorName;
        }
    }

    Flickable {
        id: aboutScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: aboutContent.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        ColumnLayout {
            id: aboutContent

            width: Math.max(0, aboutScroll.width - 28)
            spacing: 16

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 128
                radius: 18
                color: QS.cardBg
                border.width: 1
                border.color: QS.cardBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 10

                    Image {
                        Layout.preferredWidth: 112
                        Layout.preferredHeight: 112
                        source: Quickshell.shellPath("assets/triton-desktop-logo.png")
                        sourceSize.width: 236
                        sourceSize.height: 300
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Triton Desktop"
                            color: Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 22
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "An opinionated desktop environment for Linux and FreeBSD."
                            color: Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: 13
                            wrapMode: Text.WordWrap
                        }

                    }

                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    Layout.bottomMargin: -6
                    text: "Software information"
                    color: Theme.settingsSectionHeading.color
                    font.family: Theme.settingsSectionHeading.fontFamily
                    font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                    font.weight: Theme.settingsSectionHeading.fontWeight
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: softwareInfo.implicitHeight + 32
                    radius: 16
                    color: QS.cardBg
                    border.width: 1
                    border.color: QS.cardBorder

                    ColumnLayout {
                        id: softwareInfo
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 0

                        Repeater {
                            id: softwareRows
                            model: [
                                { label: "Triton Desktop", value: root.desktopVersion },
                                { label: "Compositor", value: root.compositorVersion },
                                { label: "Quickshell", value: root.quickshellVersion }
                            ]
                            delegate: Item {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.bottomMargin: 1
                                    spacing: 12
                                    Text {
                                        text: modelData.label
                                        Layout.preferredWidth: 140
                                        Layout.minimumWidth: 140
                                        color: Theme.textDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.value
                                        color: Theme.textPrimary
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        horizontalAlignment: Text.AlignLeft
                                        elide: Text.ElideMiddle
                                        wrapMode: Text.NoWrap
                                    }
                                }
                                Rectangle {
                                    visible: index < softwareRows.count - 1
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: QS.cardBorder
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.topMargin: 4
                    Layout.bottomMargin: -6
                    text: "Hardware information"
                    color: Theme.settingsSectionHeading.color
                    font.family: Theme.settingsSectionHeading.fontFamily
                    font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                    font.weight: Theme.settingsSectionHeading.fontWeight
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: hardwareInfo.implicitHeight + 32
                    radius: 16
                    color: QS.cardBg
                    border.width: 1
                    border.color: QS.cardBorder

                    ColumnLayout {
                        id: hardwareInfo
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 0

                        Repeater {
                            id: hardwareRows
                            model: [
                                { label: "Processor", value: root.systemDetailsService.aboutCpuModel || root.systemDetailsService.cpuModel || "Loading…" }
                            ].concat(root.systemDetailsService.gpuModels.map((gpu, index) => ({
                                label: root.systemDetailsService.gpuModels.length > 1 ? `Graphics ${index + 1}` : "Graphics",
                                value: gpu
                            }))).concat([
                                { label: "CPU cores", value: root.systemDetailsService.cpuCores || "Loading…" },
                                { label: "Memory", value: root.systemDetailsService.ramTotalGb > 0 ? root.systemDetailsService.formatGb(root.systemDetailsService.ramTotalGb) : "Loading…" }
                            ])
                            delegate: Item {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.bottomMargin: 1
                                    spacing: 12
                                    Text {
                                        text: modelData.label
                                        Layout.preferredWidth: 140
                                        Layout.minimumWidth: 140
                                        color: Theme.textDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.value
                                        color: Theme.textPrimary
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        horizontalAlignment: Text.AlignLeft
                                        elide: Text.ElideMiddle
                                        wrapMode: Text.NoWrap
                                    }
                                }
                                Rectangle {
                                    visible: index < hardwareRows.count - 1
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: QS.cardBorder
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.topMargin: 4
                    Layout.bottomMargin: -6
                    text: "Operating system"
                    color: Theme.settingsSectionHeading.color
                    font.family: Theme.settingsSectionHeading.fontFamily
                    font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                    font.weight: Theme.settingsSectionHeading.fontWeight
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: osInfo.implicitHeight + 32
                    radius: 16
                    color: QS.cardBg
                    border.width: 1
                    border.color: QS.cardBorder

                    ColumnLayout {
                        id: osInfo
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 0

                        Repeater {
                            id: osRows
                            model: [
                                { label: "Distribution", value: root.systemDetailsService.osName || root.platformService.name },
                                { label: "Kernel", value: root.systemDetailsService.kernelVersion || "Loading…" },
                                { label: "Architecture", value: root.systemDetailsService.architecture || "Loading…" }
                            ]
                            delegate: Item {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.bottomMargin: 1
                                    spacing: 12
                                    Text {
                                        text: modelData.label
                                        Layout.preferredWidth: 140
                                        Layout.minimumWidth: 140
                                        color: Theme.textDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.value
                                        color: Theme.textPrimary
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                        horizontalAlignment: Text.AlignLeft
                                        elide: Text.ElideMiddle
                                        wrapMode: Text.NoWrap
                                    }
                                }
                                Rectangle {
                                    visible: index < osRows.count - 1
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: QS.cardBorder
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: aboutScrollTrack
        width: 14
        z: 10
        visible: aboutScroll.contentHeight > aboutScroll.height + 1
        readonly property real thumbHeight: Math.max(28, height * aboutScroll.visibleArea.heightRatio)
        readonly property real maxContentY: Math.max(0, aboutScroll.contentHeight - aboutScroll.height)

        function moveTo(pointerY) {
            const travel = Math.max(1, height - thumbHeight);
            const next = Math.max(0, Math.min(travel, pointerY - thumbHeight / 2));
            aboutScroll.contentY = maxContentY * next / travel;
        }

        anchors {
            top: aboutScroll.top
            bottom: aboutScroll.bottom
            right: aboutScroll.right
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
            id: aboutScrollThumb
            width: aboutScrollDrag.containsMouse || aboutScrollDrag.pressed ? 9 : 5
            height: aboutScrollTrack.thumbHeight
            radius: width / 2
            color: Qt.rgba(0.851, 0.867, 0.902, aboutScrollDrag.containsMouse || aboutScrollDrag.pressed ? 0.68 : 0.42)
            x: (parent.width - width) / 2
            y: aboutScrollTrack.maxContentY > 0
               ? (parent.height - height) * aboutScroll.contentY / aboutScrollTrack.maxContentY
               : 0
            Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: aboutScrollDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => aboutScrollTrack.moveTo(mouse.y)
            onPositionChanged: mouse => { if (pressed) aboutScrollTrack.moveTo(mouse.y); }
        }
    }
}
