import QtQuick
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
        anchors.fill: parent
        contentWidth: width
        contentHeight: aboutContent.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: aboutContent

            width: parent.width
            spacing: 16

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 190
                radius: 18
                color: QS.cardBg
                border.width: 1
                border.color: QS.cardBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 24

                    Image {
                        Layout.preferredWidth: 118
                        Layout.preferredHeight: 150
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
                            font.pixelSize: 28
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "An opinionated desktop environment for Linux and FreeBSD."
                            color: Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: 15
                            wrapMode: Text.WordWrap
                        }

                        Rectangle {
                            Layout.topMargin: 4
                            Layout.preferredWidth: buildVersion.implicitWidth + 24
                            Layout.preferredHeight: 30
                            radius: 15
                            color: QS.chipBg
                            border.width: 1
                            border.color: QS.chipBorder

                            Text {
                                id: buildVersion
                                anchors.centerIn: parent
                                text: root.desktopVersion
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 14
                rowSpacing: 14

                Rectangle {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: softwareInfo.implicitHeight + 32
                    radius: 16
                    color: QS.cardBg
                    border.width: 1
                    border.color: QS.cardBorder

                    ColumnLayout {
                        id: softwareInfo
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "Desktop"
                            color: Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }

                        Repeater {
                            model: [
                                { label: "Compositor", value: root.compositorVersion },
                                { label: "Quickshell", value: root.quickshellVersion }
                            ]

                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 12

                                Text {
                                    text: `${modelData.label}:`
                                    Layout.preferredWidth: 118
                                    Layout.minimumWidth: 118
                                    color: Theme.textDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: 240
                                    text: modelData.value
                                    color: Theme.textPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    horizontalAlignment: Text.AlignLeft
                                    elide: Text.ElideMiddle
                                    wrapMode: Text.NoWrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: systemInfo.implicitHeight + 32
                    radius: 16
                    color: QS.cardBg
                    border.width: 1
                    border.color: QS.cardBorder

                    ColumnLayout {
                        id: systemInfo
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "System"
                            color: Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }

                        Repeater {
                            model: [
                                { label: "Operating system", value: root.systemDetailsService.osName || root.platformService.name },
                                { label: "Kernel", value: root.systemDetailsService.kernelVersion || "Loading…" },
                                { label: "Architecture", value: root.systemDetailsService.architecture || "Loading…" },
                                { label: "Processor", value: root.systemDetailsService.cpuModel || "Loading…" },
                                { label: "CPU cores", value: root.systemDetailsService.cpuCores || "Loading…" },
                                { label: "Memory", value: root.systemDetailsService.ramTotalGb > 0 ? root.systemDetailsService.formatGb(root.systemDetailsService.ramTotalGb) : "Loading…" }
                            ]

                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 12

                                Text {
                                    text: `${modelData.label}:`
                                    Layout.preferredWidth: 118
                                    Layout.minimumWidth: 118
                                    color: Theme.textDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: 280
                                    text: modelData.value
                                    color: Theme.textPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    horizontalAlignment: Text.AlignLeft
                                    elide: Text.ElideMiddle
                                    wrapMode: Text.NoWrap
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
