import QtQuick
import Quickshell
import Quickshell.Io

// One session for the entire shell, including secondary bars. Only the picker
// owns discovery. A confirmed share outlives the picker, never the shell.
Item {
    id: root

    required property string helper
    required property string primary
    property var outputs: Quickshell.screens.map(screen => screen.name)
    readonly property bool supported: helper.length > 0
    readonly property bool scanning: scan.running
    readonly property bool busy: phase !== "idle"
    readonly property bool sharing: phase === "sharing" || (phase === "stopping" && resolution > 0)
    property string phase: "idle"
    property string errorMessage: ""
    property var devices: []
    property string displayName: ""
    property string audioSink: ""
    property string output: ""
    property int resolution: 0
    property bool password: false
    property bool pickerOpen: false
    property bool rescan: false

    function browse() {
        if (busy || !pickerOpen || !supported)
            return;
        if (scan.running) {
            rescan = true;
            return;
        }
        devices = [];
        errorMessage = "";
        scan.running = true;
    }

    function closePicker() {
        pickerOpen = false;
        rescan = false;
        scan.running = false;
        devices = [];
        if (busy && !sharing)
            stop();
    }

    function start(device, screen) {
        if (busy || !pickerOpen || !outputs.includes(screen)
                || !devices.some(d => d.address === device.address && d.protocol === device.protocol))
            return;
        rescan = false;
        errorMessage = "";
        displayName = device.name || device.host;
        output = screen;
        phase = "connecting";
        scan.running = false;
        session.command = ["sh", "-c", 'exec "$@"', "mirror", helper, device.protocol, device.address, output, displayName];
        session.running = true;
    }

    function pair(code) {
        if (phase !== "pairing" || !code.length || /[\r\n]/.test(code))
            return;
        phase = "connecting";
        session.write("pin " + code + "\n");
    }

    function stop() {
        if (!busy || phase === "stopping")
            return;
        phase = "stopping";
        audioSink = "";
        session.write("stop\n");
    }

    onOutputsChanged: {
        if (busy && !outputs.includes(output)) {
            errorMessage = "The shared display was disconnected.";
            stop();
        }
    }

    onPhaseChanged: {
        if (phase === "idle" || phase === "sharing")
            timeout.stop();
        else
            timeout.restart();
    }

    Timer {
        id: timeout
        interval: root.phase === "stopping" ? 2000 : root.phase === "pairing" ? 90000 : 25000
        onTriggered: {
            if (root.phase === "stopping") {
                session.signal(9);
            } else {
                root.errorMessage = "Connection timed out. Check the TV and try again.";
                root.stop();
            }
        }
    }

    Process {
        id: scan

        command: ["sh", "-c", 'exec "$@"', "discover", root.helper, "discover"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                if (!root.pickerOpen || root.busy || root.rescan)
                    return;
                try {
                    const d = JSON.parse(line);
                    if (d.address && (d.protocol === "airplay" || d.protocol === "cast"))
                        root.devices = root.devices.concat([d]);
                } catch (_) {}
            }
        }
        onExited: code => {
            if (!root.pickerOpen || root.busy)
                return;
            if (root.rescan) {
                root.rescan = false;
                Qt.callLater(root.browse);
            } else if (code !== 0) {
                root.errorMessage = code === 127 || code === 126 ? "Install Triton’s mirroring helper using the capture package group." : "Can’t search this network. Check your connection and try again.";
            }
        }
    }

    Process {
        id: session

        stdinEnabled: true
        onStarted: {
            if (root.phase === "stopping")
                write("stop\n");
        }
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                if (root.phase === "stopping")
                    return;
                try {
                    const message = JSON.parse(line);
                    if (message.audioSink !== undefined)
                        root.audioSink = message.audioSink || "";
                    if (message.error) {
                        root.errorMessage = message.error;
                    } else if (message.state === "sharing") {
                        root.resolution = message.height;
                        root.phase = "sharing";
                    } else if (message.state === "pairing" || message.state === "connecting") {
                        root.password = !!message.password;
                        root.phase = message.state;
                    }
                } catch (_) {}
            }
        }
        onExited: code => {
            if (root.phase !== "stopping" && !root.errorMessage)
                root.errorMessage = "The TV ended the connection.";
            root.audioSink = "";
            root.phase = "idle";
            root.output = "";
            root.displayName = "";
            root.resolution = 0;
            if (root.pickerOpen && !root.errorMessage)
                root.browse();
        }
    }
}
