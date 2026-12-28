pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell.Io
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme
import "../theme" as ThemePrefs

ColumnLayout {
    id: root

    required property bool pageOpen
    property var profiles: []
    property bool loaded: false
    property bool unavailable: false
    property string pending: ""
    property string message: ""
    spacing: 16

    function refresh() {
        if (pageOpen && !query.running && !action.running)
            query.running = true;
    }

    onPageOpenChanged: if (pageOpen) Qt.callLater(refresh)
    Component.onCompleted: refresh()

    Timer {
        interval: 4000
        repeat: true
        running: root.pageOpen
        onTriggered: root.refresh()
    }

    Process {
        id: query
        property bool superseded: false
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-e", "no", "-f",
                  "UUID,TYPE,ACTIVE,NAME", "connection", "show"]
        stdout: StdioCollector { id: output }
        stderr: StdioCollector {}
        onExited: code => {
            // A click during polling makes the pre-click status stale.
            if (superseded) {
                superseded = false;
                Qt.callLater(root.refresh);
                return;
            }
            root.loaded = true;
            root.unavailable = code !== 0;
            const next = [];
            if (!root.unavailable) {
                // NAME is last so colons in profile names are preserved.
                for (const line of output.text.split("\n")) {
                    const match = /^([a-f0-9-]{36}):(vpn|wireguard):(yes|no):(.*)$/i.exec(line);
                    if (match)
                        next.push({ uuid: match[1], active: match[3] === "yes", name: match[4] });
                }
            }
            if (JSON.stringify(next) !== JSON.stringify(root.profiles))
                root.profiles = next;
            root.pending = "";
        }
    }

    Process {
        id: action
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0)
                root.message = "Couldn’t change the VPN connection. Check the profile and authentication.";
            if (root.pageOpen)
                root.refresh();
            else
                root.pending = "";
        }
    }

    Process {
        id: editor
        command: ["env", "nm-connection-editor"]
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0)
                root.message = "Couldn’t open the NetworkManager connection editor.";
            root.refresh();
        }
    }

    component ActionButton: Controls.Button {
        id: button
        implicitHeight: 36
        horizontalPadding: 16
        hoverEnabled: true
        background: Rectangle {
            radius: 10
            color: button.hovered && button.enabled ? QS.chipBgHover : QS.chipBg
            border.color: button.visualFocus ? ThemePrefs.AccentService.accent : QS.chipBorder
        }
        contentItem: Text {
            text: button.text
            color: button.enabled ? Theme.textPrimary : Theme.textDisabled
            font.family: Theme.fontUi
            font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "VPN"
            font.family: Theme.fontUi
            font.pixelSize: 25
            font.weight: Font.DemiBold
            color: Theme.textPrimary
        }
        ActionButton {
            text: "Manage connections"
            enabled: !editor.running
            onClicked: {
                root.message = "";
                editor.running = true;
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.unavailable ? "VPN status unavailable. Check that NetworkManager and nmcli are installed and running."
            : root.message || (!root.loaded ? "Checking connections…" : root.profiles.length ? "" : "No VPN profiles. Use Manage connections to add one.")
        color: Theme.textDim
        font.family: Theme.fontUi
        font.pixelSize: 15
        wrapMode: Text.Wrap
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 10
        model: root.profiles
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        delegate: Rectangle {
            id: card
            required property var modelData
            readonly property bool busy: root.pending === modelData.uuid
            width: ListView.view.width - 12
            height: 80
            radius: 16
            color: QS.cardBg
            border.color: QS.cardBorder

            RowLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14
                Rectangle {
                    implicitWidth: 10
                    implicitHeight: 10
                    radius: 5
                    color: card.modelData.active ? ThemePrefs.AccentService.accent : Theme.textDisabled
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: card.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Theme.fontUi
                        font.pixelSize: 16
                        color: Theme.textPrimary
                    }
                    Text {
                        text: card.modelData.active ? "Connected" : "Disconnected"
                        font.family: Theme.fontUi
                        font.pixelSize: 13
                        color: Theme.textDim
                    }
                }
                ActionButton {
                    text: card.busy ? "Please wait…" : card.modelData.active ? "Disconnect" : "Connect"
                    enabled: !root.pending
                    onClicked: {
                        root.message = "";
                        query.superseded = query.running;
                        root.pending = card.modelData.uuid;
                        action.command = ["env", "nmcli", "--wait", "30", "connection",
                                          card.modelData.active ? "down" : "up", "uuid", root.pending];
                        action.running = true;
                    }
                }
            }
        }
    }
}
