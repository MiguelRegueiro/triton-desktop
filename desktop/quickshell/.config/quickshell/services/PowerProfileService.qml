import QtQuick
import Quickshell.Io

// qmllint disable missing-property
Item {
    id: root

    required property var platformService

    readonly property string mode: backend.status === Loader.Ready ? backend.item["mode"] : ""
    readonly property bool hasPerformanceProfile: backend.status === Loader.Ready && backend.item["hasPerformanceProfile"]

    function setMode(nextMode) {
        if (backend.status === Loader.Ready)
            backend.item["setMode"](nextMode);
    }

    // Activating the optional Linux daemon can take a D-Bus timeout. Let a
    // child process wait before constructing Quickshell's PowerProfiles object.
    property bool linuxServiceReady: false

    Process {
        id: probe
        command: ["busctl", "--system", "get-property", "org.freedesktop.UPower.PowerProfiles",
            "/org/freedesktop/UPower/PowerProfiles", "org.freedesktop.UPower.PowerProfiles", "ActiveProfile"]
        running: root.platformService.isLinux && root.platformService.hasPowerProfilesAdapter
        onExited: (code) => {
            root.linuxServiceReady = code === 0;
            if (code !== 0)
                retry.start();
        }
    }

    Timer {
        id: retry
        interval: 60000
        onTriggered: probe.running = true
    }

    Loader {
        id: backend

        asynchronous: true
        active: root.platformService.hasPowerProfilesAdapter && (!root.platformService.isLinux || root.linuxServiceReady)
        source: !active ? "" : root.platformService.isLinux
            ? Qt.resolvedUrl("backends/power-profile/linux/PowerProfileBackend.qml")
            : Qt.resolvedUrl("backends/power-profile/freebsd/PowerProfileBackend.qml")
    }
}
// qmllint enable missing-property
