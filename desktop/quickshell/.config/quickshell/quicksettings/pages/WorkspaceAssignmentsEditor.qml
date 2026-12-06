pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../../theme/Theme.js" as Theme
import "../../theme" as ThemePrefs
import "../QuickSettingsStyle.js" as QS

ColumnLayout {
    id: root

    required property var displayService
    property bool editing: false
    readonly property var connectedOutputs: displayService.monitors.filter(monitor => !monitor.disabled).map(monitor => monitor.name)
    readonly property bool validDraft: {
        const sorted = draft.slice().sort((a, b) => a.start - b.start);
        return sorted.length > 0 && sorted[0].start === 1 && sorted[sorted.length - 1].end === 99
            && sorted.every((range, index) => range.start > 0 && range.end <= 99 && range.start <= range.end
                && (index === 0 || range.start === sorted[index - 1].end + 1))
            && connectedOutputs.every(output => sorted.some(range => range.output === output));
    }
    property var draft: []

    spacing: 8
    onVisibleChanged: if (!visible) editing = false

    function openEditor() {
        const saved = displayService.workspaceAssignments;
        const useSaved = connectedOutputs.every(output => saved.some(range => range.output === output));
        draft = (useSaved ? saved : displayService.workspaceRanges).slice();
        editing = true;
    }

    function updateBoundary(row, boundary, value) {
        const next = draft.slice();
        const range = Object.assign({}, next[row]);
        range[boundary] = Number(value);
        next[row] = range;
        draft = next;
    }

    function outputLabel(output) {
        const monitor = displayService.monitors.find(item => item.name === output && !item.disabled);
        if (!monitor)
            return output + " (disconnected)";
        if (output.startsWith("eDP-"))
            return "Built-in display";
        return monitor.model || output;
    }

    component ActionButton: Controls.Button {
        id: button
        property bool prominent: false
        leftPadding: 14
        rightPadding: 14
        implicitHeight: 36
        hoverEnabled: true
        background: Rectangle {
            radius: 8
            color: button.prominent && button.enabled ? ThemePrefs.AccentService.tileActiveBg
                : button.hovered && button.enabled ? QS.chipBgHover : QS.chipBg
        }
        contentItem: Text {
            text: button.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: button.enabled ? Theme.textPrimary : Theme.textDisabled
            font.family: Theme.fontUi
            font.pixelSize: 13
        }
    }

    component BoundaryField: Controls.TextField {
        Layout.preferredWidth: 54
        implicitHeight: 34
        horizontalAlignment: TextInput.AlignHCenter
        color: Theme.textPrimary
        selectionColor: ThemePrefs.AccentService.tileActiveBg
        font.family: Theme.fontUi
        font.pixelSize: 13
        selectByMouse: true
        inputMethodHints: Qt.ImhDigitsOnly
        validator: IntValidator { bottom: 1; top: 99 }
        background: null
    }

    Connections {
        target: root.displayService
        function onWorkspaceAssignmentsApplied() { root.editing = false; }
    }

    Rectangle {
        visible: !root.editing
        Layout.fillWidth: true
        Layout.preferredHeight: 56
        radius: 16
        color: QS.cardBg
        border.width: 1
        border.color: QS.cardBorder

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: "Workspace assignments"
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: 13
            }
            ActionButton {
                enabled: !root.displayService.busy && root.displayService.workspaceRanges.length > 1
                text: "Edit"
                Accessible.name: "Edit workspace assignments"
                onClicked: root.openEditor()
            }
        }
    }

    ColumnLayout {
        visible: root.editing
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: "Workspace assignments"
            color: Theme.settingsSectionHeading.color
            font.family: Theme.settingsSectionHeading.fontFamily
            font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
            font.weight: Theme.settingsSectionHeading.fontWeight
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: rangeGrid.implicitHeight + 24
            radius: 12
            color: QS.cardBg
            border.width: 1
            border.color: QS.cardBorder

            GridLayout {
                id: rangeGrid

                anchors.fill: parent
                anchors.margins: 12
                columns: Math.max(1, Math.min(root.draft.length, Math.floor(width / 154)))
                uniformCellWidths: true
                columnSpacing: 0
                rowSpacing: 12

                Repeater {
                    model: root.editing ? root.draft.length : 0

                    delegate: Item {
                        id: displayRange

                        required property int index
                        readonly property var range: root.draft[index]
                        Layout.fillWidth: true
                        implicitHeight: rangeFields.implicitHeight + 8

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: parent.height - 8
                            visible: (displayRange.index + 1) % rangeGrid.columns !== 0
                                && displayRange.index + 1 < root.draft.length
                            color: QS.cardBorder
                        }

                        ColumnLayout {
                            id: rangeFields

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.outputLabel(displayRange.range.output)
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: workspaceFields.implicitWidth + 4
                                implicitHeight: workspaceFields.implicitHeight
                                radius: 8
                                color: QS.chipBg
                                border.width: firstWorkspace.activeFocus || lastWorkspace.activeFocus ? 1 : 0
                                border.color: Theme.textDim

                                RowLayout {
                                    id: workspaceFields

                                    anchors.centerIn: parent
                                    spacing: 0

                                    BoundaryField {
                                        id: firstWorkspace
                                        Accessible.name: "First workspace for " + displayRange.range.output
                                        Component.onCompleted: text = String(displayRange.range.start)
                                        onTextEdited: root.updateBoundary(displayRange.index, "start", text)
                                    }
                                    Text {
                                        text: "–"
                                        color: Theme.textDim
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                    }
                                    BoundaryField {
                                        id: lastWorkspace
                                        Accessible.name: "Last workspace for " + displayRange.range.output
                                        Component.onCompleted: text = String(displayRange.range.end)
                                        onTextEdited: root.updateBoundary(displayRange.index, "end", text)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: !root.validDraft
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Assign workspaces 1–99 once, with no gaps or overlaps."
            color: Theme.textDim
            font.family: Theme.fontUi
            font.pixelSize: 12
        }

        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                text: "Use automatic assignments"
                visible: root.displayService.workspaceAssignments.length > 0
                enabled: !root.displayService.busy
                onClicked: root.displayService.setWorkspaceAssignments([])
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: "Cancel"
                enabled: !root.displayService.busy
                onClicked: root.editing = false
            }
            ActionButton {
                text: "Apply"
                prominent: true
                enabled: root.validDraft && !root.displayService.busy
                onClicked: root.displayService.setWorkspaceAssignments(root.draft)
            }
        }
    }
}
