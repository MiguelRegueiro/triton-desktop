import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    required property var compositorService

    readonly property string commandPath: compositorService.displayCommandPath
    readonly property bool available: commandPath.length > 0

    required property bool panelOpen
    onPanelOpenChanged: {
        if (panelOpen && available)
            refresh();
    }

    property bool busy: false
    property bool configured: false
    property bool topologyChanged: false
    readonly property int displayCount: monitors.length
    property string lastError: ""
    property string mode: "extend"
    readonly property string modeLabel: mode === "duplicate" ? "Duplicate" : "Extend"
    property var monitors: []
    property string primary: ""
    property var positions: ({})
    property var outputModes: ({})
    property var scales: ({})
    property var workspaceRanges: []
    property var workspaceAssignments: []
    property string workspaceNumberStyle: "kanji"
    property var secondaryBars: ({})
    property var secondaryBarItems: ({})
    property string secondaryBarDefault: "hidden"
    property var secondaryBarClockDefault: null
    readonly property string secondaryBarSummary: {
        const preferences = monitors.filter(monitor => !monitor.disabled && monitor.name !== primary)
            .map(monitor => secondaryBarFor(monitor.name));
        const first = preferences[0] || "hidden";
        return preferences.every(preference => preference === first) ? first : "mixed";
    }

    signal workspaceAssignmentsApplied()

    function rangesFor(output) {
        return workspaceRanges.filter(range => range.output === output);
    }

    function pinnedWorkspaces(output) {
        const ids = [];
        const limit = output === primary ? 5 : 1;
        for (const range of rangesFor(output)) {
            for (let id = range.start; id <= range.end && ids.length < limit; id++)
                ids.push(id);
        }
        return ids;
    }

    function refresh() {
        if (available && !statusProc.running)
            statusProc.running = true;
    }
    function rotate(output, transform) {
        run("transform", output, String(transform));
    }

    function setLayout(positions) {
        run("layout", JSON.stringify(positions));
    }
    function setOutputMode(output, mode) {
        run("output-mode", output, mode);
    }
    function setScale(output, scale) {
        run("scale", output, String(scale));
    }
    function setBitDepth(output, bitDepth) {
        run("bit-depth", output, bitDepth);
    }
    function setWorkspaceAssignments(assignments) {
        run("workspace-assignments", JSON.stringify(assignments));
    }
    function setWorkspaceNumberStyle(style) {
        run("workspace-number-style", style);
    }
    function setSecondaryBar(output, preference) {
        run("secondary-bar", output, preference);
    }
    function secondaryBarFor(output, isPrimary = output === primary) {
        if (isPrimary)
            return secondaryBars[output] === "hidden" ? "hidden" : "shown";
        return (secondaryBars[output] || secondaryBarDefault) === "hidden" ? "hidden" : "shown";
    }
    function secondaryBarItemsFor(output, isPrimary = output === primary) {
        const items = secondaryBarItems[output] || {};
        if (isPrimary) {
            return Object.assign({
                workspaces: true, clock: true, performance: true, language: true,
                tray: true, notifications: true, quickSettings: true, clipboard: true,
                drives: true, ssh: true, tts: true
            }, items);
        }
        const legacyMode = secondaryBars[output] || secondaryBarDefault;
        const clock = secondaryBarClockDefault ?? (legacyMode === "workspaces-clock" || items.notifications === true);
        return Object.assign({ workspaces: true, clock: clock }, items);
    }
    function setSecondaryBarItem(output, item, enabled) {
        run("secondary-bar-item", output, item, String(enabled));
    }
    function run() {
        if (commandPath.length === 0 || arguments.length === 0 || actionProc.running)
            return;
        actionProc.command = [commandPath].concat(Array.prototype.slice.call(arguments));
        lastError = "";
        busy = true;
        actionProc.running = true;
    }
    function setMode(nextMode) {
        run("mode", nextMode);
    }
    function setPrimary(output) {
        run("primary", output);
    }
    function toggleDpms() {
        run("dpms", "toggle");
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            refreshDelay.restart();
        }
    }

    // Some disabled outputs are absent from Qt's screen list. Reconcile
    // them periodically and keep the original cadence in display settings.
    Timer {
        interval: root.panelOpen ? 5000 : 30000
        repeat: true
        running: root.available
        triggeredOnStart: true

        onTriggered: root.refresh()
    }
    Process {
        id: statusProc

        command: [root.commandPath, "status"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const state = JSON.parse(text);
                    const previousOutputs = root.monitors.map(monitor => monitor.name).sort().join(",");
                    const nextMonitors = state.monitors || [];
                    const nextOutputs = nextMonitors.map(monitor => monitor.name).sort().join(",");
                    root.configured = state.configured === true;
                    root.mode = state.mode === "duplicate" ? "duplicate" : "extend";
                    root.primary = state.primary || "";
                    root.positions = state.positions || {};
                    root.outputModes = state.outputModes || {};
                    root.scales = state.scales || {};
                    root.workspaceRanges = state.workspaceRanges || [];
                    root.workspaceAssignments = state.workspaceAssignments || [];
                    root.workspaceNumberStyle = state.workspaceNumberStyle || "kanji";
                    root.secondaryBars = state.secondaryBars || {};
                    root.secondaryBarItems = state.secondaryBarItems || {};
                    root.secondaryBarDefault = state.secondaryBarDefault || "hidden";
                    root.secondaryBarClockDefault = state.secondaryBarClockDefault ?? null;
                    root.monitors = nextMonitors;
                    if (root.configured && previousOutputs.length > 0 && previousOutputs !== nextOutputs)
                        root.topologyChanged = true;
                    if (root.topologyChanged && !root.busy) {
                        root.topologyChanged = false;
                        root.run("apply");
                    }
                } catch (error) {
                    root.lastError = "Could not read display state";
                }
            }
        }
    }
    Process {
        id: actionProc

        command: ["true"]

        stderr: StdioCollector { id: actionStderr }

        onExited: code => {
            if (code !== 0)
                root.lastError = actionStderr.text.trim() || "Could not apply display settings";
            else if (command[1] === "workspace-assignments")
                root.workspaceAssignmentsApplied();
        }

        onRunningChanged: {
            if (!running && root.busy) {
                root.busy = false;
                refreshDelay.restart();
            }
        }
    }
    Timer {
        id: refreshDelay

        interval: 350

        onTriggered: root.refresh()
    }
}
