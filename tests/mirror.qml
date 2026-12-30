import QtQuick
import Quickshell
import "."

ShellRoot {
    id: suite

    property int step: 0

    MirrorService {
        id: service

        primary: "eDP-1"
        outputs: ["eDP-1", "DP-1"]
        helper: Quickshell.env("XDG_RUNTIME_DIR") + "/helper"
    }

    function check(ok) {
        if (!ok) {
            console.error("Mirroring assertion failed at step", step);
            Qt.exit(1);
        }
    }

    Timer {
        interval: 25
        running: true
        repeat: true
        onTriggered: {
            switch (suite.step) {
            case 0:
                suite.check(!service.busy && !service.scanning);
                service.pickerOpen = true;
                service.browse();
                break;
            case 1:
            case 5:
            case 8:
                if (service.scanning)
                    return;
                suite.check(service.devices.length === 2);
                service.start(service.devices[0], "missing");
                suite.check(!service.busy);
                service.start(service.devices[suite.step === 5 ? 1 : 0], suite.step === 1 ? "DP-1" : service.primary);
                service.start(service.devices[1], service.primary);
                break;
            case 2:
                if (service.phase !== "pairing")
                    return;
                suite.check(!service.sharing);
                service.pair("1234");
                break;
            case 3:
                if (!service.sharing)
                    return;
                service.closePicker();
                suite.check(service.audioSink === "triton-mirror-123");
                suite.check(service.output === "DP-1" && service.resolution === 720 && service.sharing);
                service.outputs = ["eDP-1"];
                break;
            case 4:
            case 7:
                if (service.busy)
                    return;
                suite.check(!service.sharing && !service.output && !service.audioSink);
                service.pickerOpen = true;
                service.browse();
                break;
            case 6:
                if (!service.sharing)
                    return;
                service.closePicker();
                service.stop();
                service.stop();
                break;
            case 9:
                if (service.phase !== "pairing")
                    return;
                service.closePicker();
                break;
            case 10:
                if (service.busy)
                    return;
                suite.check(!service.scanning && !service.sharing && !service.devices.length);
                Qt.quit();
                return;
            }
            suite.step++;
        }
    }
}
