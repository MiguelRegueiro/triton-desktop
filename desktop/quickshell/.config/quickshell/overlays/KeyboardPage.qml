import QtCore
import QtQml
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme
import "../theme" as ThemePrefs

Item {
    id: root

    required property var inputService
    required property var compositorService
    required property var platformService
    property bool windowOpen: true
    property var restoreInputContext: null
    property real scrollbarRightOffset: 0
    property string recordingId: ""
    property string recordingPreview: ""
    property var drafts: ({})
    property string shortcutStatus: ""
    property var languageItems: []
    property var selectedLanguageIds: []
    property var originalLanguageIds: []
    property var languagePickerSelectionIds: []
    property var languagePickerBaseIds: []
    property string languageSearch: ""
    property string languageStatus: ""
    property string languagePickerStatus: ""
    property bool languagePickerOpen: false
    property bool closePickerAfterApply: false
    property string draggingLanguageId: ""
    property int languageDropIndex: -1
    readonly property bool supportsShortcuts: compositorService && compositorService.backendName === "hyprland"
    readonly property bool supportsLanguageSelection: platformService && platformService.inputLanguagesCommandPath.length > 0
    readonly property bool languageSelectionChanged: JSON.stringify(selectedLanguageIds) !== JSON.stringify(originalLanguageIds)
    readonly property var visibleLanguageIds: languagePickerOpen ? languagePickerSelectionIds : selectedLanguageIds
    readonly property var selectedLanguageItems: visibleLanguageIds.map(id => {
        const found = languageItems.find(item => item.id === id);
        return found || { id: id, name: id, kind: "unavailable" };
    })
    readonly property var filteredLanguageItems: languageItems.filter(item =>
        item.kind !== "unavailable"
        && languagePickerSelectionIds.indexOf(item.id) < 0
        && (languageSearch.trim().length === 0 || item.name.toLocaleLowerCase().includes(languageSearch.trim().toLocaleLowerCase()))
    )
    readonly property bool languagePickerSelectionChanged: JSON.stringify(languagePickerSelectionIds) !== JSON.stringify(originalLanguageIds)
    readonly property var languagePickerRows: {
        const rows = [];
        const groups = [
            { kind: "layout", title: "Keyboard layouts" },
            { kind: "engine", title: "Input method engines" }
        ];
        for (const group of groups) {
            const items = filteredLanguageItems.filter(item => item.kind === group.kind);
            if (items.length === 0)
                continue;
            rows.push({ section: true, title: group.title });
            for (const item of items)
                rows.push(item);
        }
        return rows;
    }
    readonly property var shortcutDefinitions: [
        { id: "launcher", label: "App launcher", defaultValue: "SUPER + A", command: "~/.local/bin/triton-launcher-toggle" },
        { id: "quick_settings", label: "Quick Settings", defaultValue: "SUPER + CTRL + S", command: "qs ipc call quicksettings toggle" },
        { id: "clipboard", label: "Clipboard history", defaultValue: "SUPER + V", command: "qs ipc call clipboard toggle" },
        { id: "input_language", label: "Change input method", defaultValue: "SUPER + SPACE", command: "~/.config/hypr/scripts/input-toggle.sh" }
    ]
    property var pendingShortcutChanges: ({})

    onVisibleChanged: if (!visible) stopShortcutCapture()
    onWindowOpenChanged: if (!windowOpen) stopShortcutCapture()

    function loadLanguages() {
        if (supportsLanguageSelection)
            listLanguages.running = true;
    }

    function toggleLanguage(id) {
        const next = selectedLanguageIds.slice();
        const index = next.indexOf(id);
        if (index >= 0)
            next.splice(index, 1);
        else
            next.push(id);
        selectedLanguageIds = next;
        languageStatus = "";
    }

    function moveLanguage(sourceId, targetId) {
        const next = visibleLanguageIds.slice();
        const sourceIndex = next.indexOf(sourceId);
        const targetIndex = next.indexOf(targetId);
        if (sourceIndex < 0 || targetIndex < 0 || sourceIndex === targetIndex)
            return;
        const moved = next.splice(sourceIndex, 1)[0];
        next.splice(targetIndex, 0, moved);
        if (languagePickerOpen)
            languagePickerSelectionIds = next;
        else
            selectedLanguageIds = next;
        languageStatus = "";
    }

    function finishLanguageDrag() {
        if (!draggingLanguageId)
            return;
        const sourceId = draggingLanguageId;
        const targetId = visibleLanguageIds[languageDropIndex];
        draggingLanguageId = "";
        languageDropIndex = -1;
        if (targetId && targetId !== sourceId)
            moveLanguage(sourceId, targetId);
    }

    function removeLanguage(id) {
        if (visibleLanguageIds.length <= 1) {
            if (languagePickerOpen)
                languagePickerStatus = "Keep at least one input method selected.";
            else
                languageStatus = "Keep at least one input method selected.";
            return;
        }
        if (languagePickerOpen) {
            languagePickerSelectionIds = languagePickerSelectionIds.filter(itemId => itemId !== id);
            languagePickerStatus = "";
        } else {
            toggleLanguage(id);
        }
    }

    function openLanguagePicker() {
        languageSearch = "";
        languagePickerSelectionIds = selectedLanguageIds.slice();
        languagePickerBaseIds = selectedLanguageIds.slice();
        languagePickerStatus = "";
        languagePickerOpen = true;
    }

    function cancelLanguagePicker() {
        if (applyLanguageSettings.running)
            return;
        languagePickerOpen = false;
        languagePickerStatus = "";
    }

    function togglePickerLanguage(id) {
        const next = languagePickerSelectionIds.slice();
        const index = next.indexOf(id);
        if (index >= 0)
            next.splice(index, 1);
        else
            next.push(id);
        languagePickerSelectionIds = next;
        languagePickerStatus = "";
    }

    function applyLanguages(fromPicker) {
        if (fromPicker) {
            if (languagePickerSelectionIds.length === 0) {
                languagePickerStatus = "Keep at least one input method selected.";
                return;
            }
            selectedLanguageIds = languagePickerSelectionIds.slice();
            closePickerAfterApply = true;
        }
        if (selectedLanguageIds.length === 0) {
            if (fromPicker)
                languagePickerStatus = "Keep at least one input method selected.";
            else
                languageStatus = "Keep at least one input method selected.";
            return;
        }
        applyLanguageSettings.command = [platformService.inputLanguagesCommandPath, "apply", JSON.stringify(selectedLanguageIds)];
        if (fromPicker)
            languagePickerStatus = "Applying input methods…";
        else
            languageStatus = "Saving input sources…";
        applyLanguageSettings.running = true;
    }

    Component.onCompleted: loadLanguages()

    function shortcutValue(id, fallback) {
        return drafts[id] || shortcutSettings.value(id, fallback);
    }

    function shortcutModifierName(key) {
        if (key === Qt.Key_Meta || key === Qt.Key_Super_L || key === Qt.Key_Super_R)
            return "SUPER";
        if (key === Qt.Key_Control)
            return "CTRL";
        if (key === Qt.Key_Alt)
            return "ALT";
        if (key === Qt.Key_Shift)
            return "SHIFT";
        return "";
    }

    function shortcutModifiersFromEvent(event, includePressedKey) {
        const active = {};
        if (event.modifiers & Qt.MetaModifier) active.SUPER = true;
        if (event.modifiers & Qt.ControlModifier) active.CTRL = true;
        if (event.modifiers & Qt.AltModifier) active.ALT = true;
        if (event.modifiers & Qt.ShiftModifier) active.SHIFT = true;
        const eventModifier = shortcutModifierName(event.key);
        if (eventModifier) {
            if (includePressedKey)
                active[eventModifier] = true;
            else
                delete active[eventModifier];
        }
        return ["SUPER", "CTRL", "ALT", "SHIFT"].filter(name => active[name]);
    }

    function shortcutKeyName(key) {
        let keyName = "";
        if (key >= Qt.Key_A && key <= Qt.Key_Z)
            keyName = String.fromCharCode(key);
        else if (key >= Qt.Key_0 && key <= Qt.Key_9)
            keyName = String.fromCharCode(key);
        else if (key >= Qt.Key_F1 && key <= Qt.Key_F35)
            keyName = "F" + (key - Qt.Key_F1 + 1);
        else {
            const names = {};
            names[Qt.Key_Space] = "SPACE";
            names[Qt.Key_Return] = "RETURN";
            names[Qt.Key_Enter] = "KP_ENTER";
            names[Qt.Key_Tab] = "TAB";
            names[Qt.Key_Escape] = "ESCAPE";
            names[Qt.Key_Backspace] = "BACKSPACE";
            names[Qt.Key_Delete] = "DELETE";
            names[Qt.Key_Insert] = "INSERT";
            names[Qt.Key_Home] = "HOME";
            names[Qt.Key_End] = "END";
            names[Qt.Key_PageUp] = "PAGE_UP";
            names[Qt.Key_PageDown] = "PAGE_DOWN";
            names[Qt.Key_Left] = "LEFT";
            names[Qt.Key_Right] = "RIGHT";
            names[Qt.Key_Up] = "UP";
            names[Qt.Key_Down] = "DOWN";
            keyName = names[key] || "";
        }
        return keyName;
    }

    function shortcutPreviewFromEvent(event) {
        const modifiers = shortcutModifiersFromEvent(event, true);
        const keyName = shortcutKeyName(event.key);
        if (shortcutModifierName(event.key))
            return modifiers.join(" + ");
        return keyName ? modifiers.concat([keyName]).join(" + ") : modifiers.join(" + ");
    }

    function shortcutFromEvent(event) {
        const keyName = shortcutKeyName(event.key);
        const modifiers = shortcutModifiersFromEvent(event, true);
        if (!keyName || modifiers.length === 0)
            return "";
        return modifiers.concat([keyName]).join(" + ");
    }

    function startShortcutCapture(id) {
        if (recordingId === id) {
            stopShortcutCapture();
            return;
        }
        recordingId = id;
        recordingPreview = "";
        shortcutStatus = "Starting shortcut capture…";
        enterShortcutCaptureSubmap.running = true;
    }

    function stopShortcutCapture() {
        if (recordingId.length === 0)
            return;
        recordingId = "";
        recordingPreview = "";
        leaveShortcutCaptureSubmap.running = true;
        if (windowOpen && restoreInputContext)
            Qt.callLater(restoreInputContext);
    }

    function handleShortcutCaptureKey(event) {
        if (recordingId.length === 0)
            return false;

        if (event.key === Qt.Key_Escape) {
            stopShortcutCapture();
            event.accepted = true;
            return true;
        }

        const preview = shortcutPreviewFromEvent(event);
        if (preview.length > 0)
            recordingPreview = preview;
        if (shortcutModifierName(event.key)) {
            event.accepted = true;
            return true;
        }

        const value = shortcutFromEvent(event);
        if (value.length > 0) {
            const nextDrafts = Object.assign({}, drafts);
            nextDrafts[recordingId] = value;
            drafts = nextDrafts;
            shortcutStatus = "";
            stopShortcutCapture();
        }
        event.accepted = true;
        return true;
    }

    function handleShortcutCaptureKeyRelease(event) {
        if (recordingId.length === 0)
            return false;

        recordingPreview = shortcutModifiersFromEvent(event, false).join(" + ");
        event.accepted = true;
        return true;
    }

    function shortcutConflict(id, value) {
        for (const item of shortcutDefinitions) {
            if (item.id !== id && shortcutValue(item.id, item.defaultValue) === value)
                return item.label;
        }
        return "";
    }

    function luaString(value) {
        return '"' + value.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
    }

    function applyShortcuts() {
        if (recordingId.length > 0 || applyShortcutBindings.running)
            return;
        for (const item of shortcutDefinitions) {
            const value = drafts[item.id];
            if (!value)
                continue;
            const conflict = shortcutConflict(item.id, value);
            if (conflict) {
                shortcutStatus = "That shortcut is already assigned to " + conflict + ".";
                return;
            }
        }
        const changes = {};
        const statements = [];
        for (const item of shortcutDefinitions) {
            const nextValue = drafts[item.id];
            if (!nextValue)
                continue;
            const currentValue = shortcutSettings.value(item.id, item.defaultValue);
            if (currentValue === nextValue)
                continue;
            changes[item.id] = nextValue;
            statements.push("hl.unbind(" + luaString(currentValue) + ")");
            statements.push("hl.bind(" + luaString(nextValue) + ", hl.dsp.exec_cmd(" + luaString(item.command) + "))");
        }
        if (statements.length === 0) {
            drafts = ({});
            shortcutStatus = "Shortcuts are already up to date.";
            return;
        }
        statements.unshift('hl.dispatch(hl.dsp.submap("reset"))');
        pendingShortcutChanges = changes;
        applyShortcutBindings.command = ["hyprctl", "eval", statements.join("; ")];
        shortcutStatus = "Applying shortcuts…";
        Qt.callLater(() => applyShortcutBindings.running = true);
    }

    Settings {
        id: shortcutSettings
        category: "KeyboardShortcuts"
        location: Qt.resolvedUrl((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/hypr/triton-keyboard.ini")
    }

    Process {
        id: applyShortcutBindings
        command: ["hyprctl", "eval", ""]

        stdout: StdioCollector { id: shortcutApplyOutput }
        stderr: StdioCollector { id: shortcutApplyError }

        onExited: (exitCode) => {
            if (exitCode === 0 && shortcutApplyOutput.text.trim() === "ok") {
                for (const id in root.pendingShortcutChanges)
                    shortcutSettings.setValue(id, root.pendingShortcutChanges[id]);
                root.drafts = ({});
                root.shortcutStatus = "Shortcuts applied.";
            } else {
                const details = shortcutApplyError.text.trim() || shortcutApplyOutput.text.trim();
                root.shortcutStatus = details.length > 0
                                      ? "Could not apply shortcuts: " + details
                                      : "Could not apply shortcuts.";
            }
            root.pendingShortcutChanges = ({});
        }
    }

    Process {
        id: enterShortcutCaptureSubmap
        command: ["hyprctl", "dispatch", 'hl.dsp.submap("triton-shortcut-capture")']
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                root.shortcutStatus = "Could not start shortcut capture.";
                root.recordingId = "";
                root.recordingPreview = "";
                return;
            }
            root.shortcutStatus = "";
            if (root.windowOpen && root.restoreInputContext)
                Qt.callLater(root.restoreInputContext);
        }
    }

    Process {
        id: leaveShortcutCaptureSubmap
        command: ["hyprctl", "dispatch", 'hl.dsp.submap("reset")']
        onExited: (exitCode) => {
            if (exitCode !== 0)
                root.shortcutStatus = "Could not restore Hyprland shortcuts.";
        }
    }

    Process {
        id: listLanguages
        command: [root.platformService.inputLanguagesCommandPath, "list"]
        stdout: StdioCollector {
            id: languageListOutput
            waitForEnd: true
            onStreamFinished: {
                try {
                    const result = JSON.parse(languageListOutput.text);
                    root.languageItems = result.items || [];
                    root.selectedLanguageIds = result.selected || [];
                    root.originalLanguageIds = root.selectedLanguageIds.slice();
                    root.languageStatus = "";
                } catch (error) {
                    root.languageStatus = "Could not read the Fcitx input sources.";
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0)
                root.languageStatus = "Fcitx language settings are unavailable.";
        }
    }

    Process {
        id: applyLanguageSettings
        stdout: StdioCollector {
            id: applyLanguageOutput
            waitForEnd: true
            onStreamFinished: {
                try {
                    const result = JSON.parse(applyLanguageOutput.text);
                    if (result.ok) {
                        root.originalLanguageIds = root.selectedLanguageIds.slice();
                        root.languageStatus = result.reloaded
                                ? "Input methods applied."
                                : "Saved. Fcitx will use these sources when it starts.";
                        root.languagePickerStatus = "";
                        if (root.closePickerAfterApply) {
                            root.languagePickerOpen = false;
                            root.closePickerAfterApply = false;
                        }
                        root.inputService.refresh();
                        root.loadLanguages();
                    } else {
                        root.languageStatus = result.error || "Could not save the input source selection.";
                        if (root.closePickerAfterApply) {
                            root.selectedLanguageIds = root.languagePickerBaseIds.slice();
                            root.languagePickerStatus = root.languageStatus;
                            root.closePickerAfterApply = false;
                        }
                    }
                } catch (error) {
                    if (root.closePickerAfterApply) {
                        root.selectedLanguageIds = root.languagePickerBaseIds.slice();
                        root.languagePickerStatus = "Could not read the input-method response.";
                        root.closePickerAfterApply = false;
                    }
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                root.languageStatus = "Could not save the input source selection.";
                if (root.closePickerAfterApply) {
                    root.selectedLanguageIds = root.languagePickerBaseIds.slice();
                    root.languagePickerStatus = root.languageStatus;
                    root.closePickerAfterApply = false;
                }
            }
        }
    }

    Flickable {
        id: keyboardPageScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: keyboardContent.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        ColumnLayout {
            id: keyboardContent
            width: Math.max(0, keyboardPageScroll.width - 28)
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: -6
                Text {
                    Layout.fillWidth: true
                    text: "Input methods"
                    color: Theme.settingsSectionHeading.color
                    font.family: Theme.settingsSectionHeading.fontFamily
                    font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                    font.weight: Theme.settingsSectionHeading.fontWeight
                }
                Text {
                    text: root.visibleLanguageIds.length + " selected"
                    color: Theme.textDim
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: inputContent.implicitHeight + 32
                radius: 16
                color: QS.cardBg
                border.width: 1
                border.color: QS.cardBorder

                ColumnLayout {
                    id: inputContent
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Item {
                        id: selectedMethodList
                        Layout.fillWidth: true
                        implicitHeight: selectedMethodColumn.implicitHeight

                        Column {
                            id: selectedMethodColumn
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: root.selectedLanguageItems

                                delegate: Rectangle {
                                    id: selectedMethodRow
                                    required property var modelData
                                    required property int index
                                    readonly property string methodId: modelData.id
                                    readonly property real rowStep: height + selectedMethodColumn.spacing
                                    readonly property int dragSourceIndex: root.visibleLanguageIds.indexOf(root.draggingLanguageId)
                                    readonly property int dragTargetIndex: root.languageDropIndex
                                    width: selectedMethodColumn.width
                                    height: 48
                                    radius: 10
                                    color: root.draggingLanguageId === methodId ? "#3b3d43" : QS.cardBgHover
                                    border.width: root.draggingLanguageId === methodId || (root.draggingLanguageId.length > 0 && index === root.languageDropIndex) ? 1 : 0
                                    border.color: QS.cardBorderHover
                                    z: root.draggingLanguageId === methodId ? 5 : 0

                                    Binding {
                                        target: selectedMethodRow
                                        property: "y"
                                        when: !methodDragArea.drag.active
                                        value: {
                                            if (root.draggingLanguageId.length === 0 || selectedMethodRow.methodId === root.draggingLanguageId)
                                                return selectedMethodRow.index * selectedMethodRow.rowStep;
                                            if (selectedMethodRow.dragSourceIndex < selectedMethodRow.dragTargetIndex
                                                    && selectedMethodRow.index > selectedMethodRow.dragSourceIndex
                                                    && selectedMethodRow.index <= selectedMethodRow.dragTargetIndex)
                                                return (selectedMethodRow.index - 1) * selectedMethodRow.rowStep;
                                            if (selectedMethodRow.dragSourceIndex > selectedMethodRow.dragTargetIndex
                                                    && selectedMethodRow.index >= selectedMethodRow.dragTargetIndex
                                                    && selectedMethodRow.index < selectedMethodRow.dragSourceIndex)
                                                return (selectedMethodRow.index + 1) * selectedMethodRow.rowStep;
                                            return selectedMethodRow.index * selectedMethodRow.rowStep;
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 10

                                        Item {
                                            Layout.preferredWidth: 30
                                            Layout.fillHeight: true
                                            Grid {
                                                anchors.centerIn: parent
                                                columns: 2
                                                spacing: 3
                                                Repeater {
                                                    model: 6
                                                    delegate: Rectangle {
                                                        required property int index
                                                        width: 3
                                                        height: 3
                                                        radius: 1.5
                                                        color: Theme.textDim
                                                    }
                                                }
                                            }
                                            MouseArea {
                                                id: methodDragArea
                                                anchors.fill: parent
                                                preventStealing: true
                                                cursorShape: root.draggingLanguageId === selectedMethodRow.methodId ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                drag.target: selectedMethodRow
                                                drag.axis: Drag.YAxis
                                                drag.threshold: 4
                                                drag.minimumY: 0
                                                drag.maximumY: Math.max(0, selectedMethodList.height - selectedMethodRow.height)
                                                onPositionChanged: {
                                                    if (!drag.active)
                                                        return;
                                                    if (root.draggingLanguageId !== selectedMethodRow.methodId) {
                                                        root.draggingLanguageId = selectedMethodRow.methodId;
                                                        root.languageDropIndex = selectedMethodRow.index;
                                                    }
                                                    const nextIndex = Math.max(0, Math.min(root.visibleLanguageIds.length - 1,
                                                        Math.round(selectedMethodRow.y / selectedMethodRow.rowStep)));
                                                    root.languageDropIndex = nextIndex;
                                                }
                                                onReleased: {
                                                    root.finishLanguageDrag();
                                                    selectedMethodRow.x = 0;
                                                }
                                                onCanceled: {
                                                    root.draggingLanguageId = "";
                                                    root.languageDropIndex = -1;
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Text {
                                                Layout.fillWidth: true
                                                text: selectedMethodRow.modelData.name
                                                elide: Text.ElideRight
                                                color: Theme.textPrimary
                                                font.family: Theme.fontUi
                                                font.pixelSize: 13
                                            }
                                            Text {
                                                text: selectedMethodRow.modelData.kind === "layout" ? "Keyboard layout" : "Input method engine"
                                                color: Theme.textDim
                                                font.family: Theme.fontUi
                                                font.pixelSize: 10
                                            }
                                        }

                                        Rectangle {
                                            visible: root.visibleLanguageIds.length > 1
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            radius: 8
                                            color: removeMethodMouse.containsMouse ? QS.cardBg : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "×"
                                                color: Theme.textDim
                                                font.family: Theme.fontUi
                                                font.pixelSize: 20
                                            }
                                            MouseArea {
                                                id: removeMethodMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.removeLanguage(selectedMethodRow.methodId)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.visibleLanguageIds.length === 0
                        text: "No input methods selected"
                        color: Theme.textDim
                        font.family: Theme.fontUi
                        font.pixelSize: 13
                    }

                    Rectangle {
                        visible: !root.languagePickerOpen
                        Layout.preferredWidth: 190
                        Layout.preferredHeight: 38
                        radius: 10
                        color: QS.cardBgHover
                        border.width: 1
                        border.color: QS.cardBorder
                        Row {
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                text: "+"
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 18
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Add input method"
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: root.supportsLanguageSelection
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.openLanguagePicker()
                        }
                    }

                    ColumnLayout {
                        visible: root.languagePickerOpen
                        Layout.fillWidth: true
                        spacing: 10

                        TextField {
                            id: languagePickerSearch
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            placeholderText: "Search methods to add"
                            text: root.languageSearch
                            color: Theme.textPrimary
                            placeholderTextColor: Theme.textPrimary
                            selectionColor: ThemePrefs.AccentService.accent
                            selectedTextColor: "white"
                            font.family: Theme.fontUi
                            font.pixelSize: 13
                            leftPadding: 40
                            rightPadding: 12
                            background: Rectangle {
                                radius: 16
                                color: QS.cardBgHover
                                border.width: 1
                                border.color: QS.cardBorderHover

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 15
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰍉"
                                    font.family: Theme.fontIcons
                                    font.pixelSize: 14
                                    color: Theme.textPrimary
                                }

                            }
                            onTextChanged: root.languageSearch = text
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(250, Math.max(56, languagePickerList.contentHeight))
                            spacing: 8

                            ListView {
                                id: languagePickerList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.languagePickerRows
                                spacing: 4

                                delegate: Rectangle {
                                    required property var modelData
                                    width: languagePickerList.width
                                    height: modelData.section ? 28 : 42
                                    radius: modelData.section ? 0 : 9
                                    color: modelData.section ? "transparent" : methodOptionMouse.containsMouse ? QS.cardActiveBg : QS.cardBgHover
                                    border.width: modelData.section ? 0 : 1
                                    border.color: methodOptionMouse.containsMouse ? QS.cardBorderHover : QS.cardBorder

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: modelData.section ? 2 : 12
                                        anchors.right: parent.right
                                        anchors.rightMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.section ? modelData.title : modelData.name
                                        color: modelData.section ? Theme.textDim : Theme.textPrimary
                                        font.family: Theme.fontUi
                                        font.pixelSize: modelData.section ? 11 : 13
                                        font.weight: modelData.section ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                    }
                                    MouseArea {
                                        id: methodOptionMouse
                                        anchors.fill: parent
                                        enabled: !modelData.section
                                        hoverEnabled: true
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: root.togglePickerLanguage(modelData.id)
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: root.languagePickerRows.length === 0
                                    text: "No matching input methods"
                                    color: Theme.textDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                }
                            }

                            Item {
                                id: languagePickerScrollBar
                                readonly property bool canScroll: languagePickerList.contentHeight > languagePickerList.height + 1
                                readonly property real thumbHeight: Math.max(28, height * languagePickerList.visibleArea.heightRatio)
                                readonly property real contentRange: Math.max(0, languagePickerList.contentHeight - languagePickerList.height)
                                readonly property real thumbTravel: Math.max(0, height - thumbHeight)
                                readonly property real scrollProgress: contentRange > 0
                                    ? Math.max(0, Math.min(1, languagePickerList.contentY / contentRange))
                                    : 0
                                Layout.fillHeight: true
                                Layout.preferredWidth: canScroll ? 14 : 0
                                visible: canScroll

                                function moveTo(pointerY) {
                                    const next = Math.max(0, Math.min(thumbTravel, pointerY - thumbHeight / 2));
                                    const progress = thumbTravel > 0 ? next / thumbTravel : 0;
                                    languagePickerList.contentY = contentRange * progress;
                                }

                                Rectangle {
                                    anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                                    width: 3
                                    radius: width / 2
                                    color: Qt.rgba(0.851, 0.867, 0.902, 0.16)
                                }
                                Rectangle {
                                    id: languagePickerScrollThumb
                                    width: languagePickerScrollDrag.containsMouse || languagePickerScrollDrag.pressed ? 9 : 5
                                    height: languagePickerScrollBar.thumbHeight
                                    radius: width / 2
                                    color: Qt.rgba(0.851, 0.867, 0.902,
                                        languagePickerScrollDrag.containsMouse || languagePickerScrollDrag.pressed ? 0.68 : 0.42)
                                    x: (parent.width - width) / 2
                                    y: languagePickerScrollBar.thumbTravel * languagePickerScrollBar.scrollProgress
                                    Behavior on width {
                                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                                    }
                                }
                                MouseArea {
                                    id: languagePickerScrollDrag
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    onPressed: mouse => languagePickerScrollBar.moveTo(mouse.y)
                                    onPositionChanged: mouse => {
                                        if (pressed)
                                            languagePickerScrollBar.moveTo(mouse.y);
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: root.languagePickerStatus.length > 0
                                      ? root.languagePickerStatus
                                      : applyLanguageSettings.running ? "Applying input methods…" : ""
                                visible: text.length > 0
                                color: text.startsWith("Keep") || text.startsWith("Could not") ? Theme.yellow : Theme.textDim
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                            }
                            Rectangle {
                                visible: !applyLanguageSettings.running
                                Layout.preferredWidth: 92
                                Layout.preferredHeight: 36
                                radius: 9
                                color: QS.cardBgHover
                                border.width: 1
                                border.color: QS.cardBorder
                                Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: 13 }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !applyLanguageSettings.running
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.cancelLanguagePicker()
                                }
                            }
                            Rectangle {
                                visible: !applyLanguageSettings.running
                                Layout.preferredWidth: 108
                                Layout.preferredHeight: 36
                                radius: 9
                                color: ThemePrefs.AccentService.tileActiveBg
                                border.width: 1
                                border.color: ThemePrefs.AccentService.tileActiveBorder
                                opacity: root.languagePickerSelectionIds.length === 0 ? 0.55 : 1
                                Text { anchors.centerIn: parent; text: "Apply"; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: 13; font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.supportsLanguageSelection && !applyLanguageSettings.running && root.languagePickerSelectionIds.length > 0
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.applyLanguages(true)
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            visible: root.languageSelectionChanged && !applyLanguageSettings.running && !root.languagePickerOpen
                            Layout.preferredWidth: 110
                            Layout.preferredHeight: 36
                            radius: 9
                            color: ThemePrefs.AccentService.tileActiveBg
                            border.width: 1
                            border.color: ThemePrefs.AccentService.tileActiveBorder
                            Text {
                                anchors.centerIn: parent
                                text: "Apply"
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.supportsLanguageSelection && !applyLanguageSettings.running
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.applyLanguages()
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.languageStatus
                            visible: text.length > 0
                            color: root.languageStatus.startsWith("Could not") || root.languageStatus.startsWith("Keep at least") ? Theme.yellow : Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            Text {
                Layout.bottomMargin: -6
                text: "Shortcuts"
                color: Theme.settingsSectionHeading.color
                font.family: Theme.settingsSectionHeading.fontFamily
                font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
                font.weight: Theme.settingsSectionHeading.fontWeight
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: shortcutsContent.implicitHeight + 32
                radius: 16
                color: QS.cardBg
                border.width: 1
                border.color: QS.cardBorder

                ColumnLayout {
                    id: shortcutsContent
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Repeater {
                        model: root.shortcutDefinitions
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            radius: 12
                            color: QS.cardBgHover
                            border.width: 1
                            border.color: root.recordingId === modelData.id ? ThemePrefs.AccentService.accent : QS.cardBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 10
                                spacing: 12
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    color: Theme.textPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 14
                                }
                                Text {
                                    text: root.recordingId === modelData.id
                                          ? (root.recordingPreview || "Press a shortcut…")
                                          : root.shortcutValue(modelData.id, modelData.defaultValue)
                                    color: root.recordingId === modelData.id ? ThemePrefs.AccentService.accent : Theme.textDim
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                }
                                Rectangle {
                                    Layout.preferredWidth: 84
                                    Layout.preferredHeight: 36
                                    radius: 9
                                    color: root.recordingId === modelData.id ? ThemePrefs.AccentService.tileActiveBg : QS.cardBg
                                    border.width: 1
                                    border.color: root.recordingId === modelData.id ? ThemePrefs.AccentService.tileActiveBorder : QS.cardBorder
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.recordingId === modelData.id ? "Cancel" : "Change"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: root.supportsShortcuts
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            root.startShortcutCapture(modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: root.shortcutStatus
                            visible: text.length > 0
                            color: root.shortcutStatus.startsWith("Could not") || root.shortcutStatus.startsWith("That shortcut") ? Theme.yellow : Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                        }
                        Rectangle {
                            visible: Object.keys(root.drafts).length > 0
                            Layout.preferredWidth: 126
                            Layout.preferredHeight: 38
                            radius: 10
                            color: ThemePrefs.AccentService.tileActiveBg
                            border.width: 1
                            border.color: ThemePrefs.AccentService.tileActiveBorder
                            Text {
                                anchors.centerIn: parent
                                text: "Apply changes"
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.supportsShortcuts && !applyShortcutBindings.running
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.applyShortcuts()
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: keyboardPageScrollTrack
        width: 14
        z: 10
        visible: keyboardPageScroll.contentHeight > keyboardPageScroll.height + 1
        readonly property real thumbHeight: Math.max(28, height * keyboardPageScroll.visibleArea.heightRatio)
        readonly property real maxContentY: Math.max(0, keyboardPageScroll.contentHeight - keyboardPageScroll.height)

        function moveTo(pointerY) {
            const travel = Math.max(1, height - thumbHeight);
            const next = Math.max(0, Math.min(travel, pointerY - thumbHeight / 2));
            keyboardPageScroll.contentY = maxContentY * next / travel;
        }

        anchors {
            top: keyboardPageScroll.top
            bottom: keyboardPageScroll.bottom
            right: keyboardPageScroll.right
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
            id: keyboardPageScrollThumb
            width: keyboardPageScrollDrag.containsMouse || keyboardPageScrollDrag.pressed ? 9 : 5
            height: keyboardPageScrollTrack.thumbHeight
            radius: width / 2
            color: Qt.rgba(0.851, 0.867, 0.902, keyboardPageScrollDrag.containsMouse || keyboardPageScrollDrag.pressed ? 0.68 : 0.42)
            x: (parent.width - width) / 2
            y: keyboardPageScrollTrack.maxContentY > 0
               ? (parent.height - height) * keyboardPageScroll.contentY / keyboardPageScrollTrack.maxContentY
               : 0
            Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            id: keyboardPageScrollDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => keyboardPageScrollTrack.moveTo(mouse.y)
            onPositionChanged: mouse => { if (pressed) keyboardPageScrollTrack.moveTo(mouse.y); }
        }
    }
}
