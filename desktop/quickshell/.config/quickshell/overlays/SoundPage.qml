pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import "../quicksettings/QuickSettingsStyle.js" as QS
import "../theme/Theme.js" as Theme
import "../theme" as ThemePrefs

Item {
    id: root

    required property var audioService
    property var editingDevice: null
    readonly property string editingKey: audioService.deviceKey(editingDevice)
    property string draftName: ""
    readonly property bool canSave: audioService.preferencesReady && !audioService.preferencesReadError

    function saveName() {
        nameSaveTimer.stop();
        if (editingDevice)
            audioService.updateDevicePreference(editingDevice, { name: draftName });
    }

    function editDevice(choice) {
        const closing = editingKey === audioService.deviceKey(choice);
        saveName();
        editingDevice = closing ? null : choice;
        draftName = closing ? "" : audioService.devicePreference(choice).name || "";
    }

    onVisibleChanged: {
        if (!visible) {
            saveName();
            editingDevice = null;
        }
    }

    Timer {
        id: nameSaveTimer
        interval: 250
        onTriggered: root.saveName()
    }

    component ActionButton: Controls.Button {
        id: button
        required property string glyph
        required property string tooltip
        property bool excluded: false
        implicitHeight: 34
        leftPadding: 8
        rightPadding: 8
        hoverEnabled: true
        Controls.ToolTip.text: tooltip
        Controls.ToolTip.visible: hovered && enabled
        Controls.ToolTip.delay: 450
        background: Rectangle {
            radius: 8
            color: button.excluded
                ? (button.hovered && button.enabled ? QS.cardBg : "transparent")
                : (button.hovered && button.enabled ? QS.chipBgHover : QS.chipBg)
            border.width: button.visualFocus || button.excluded ? 1 : 0
            border.color: button.visualFocus ? ThemePrefs.AccentService.accent
                : button.hovered && button.enabled ? QS.chipBorderHover : QS.chipBorder
        }
        contentItem: Text {
            text: button.glyph
            color: button.enabled ? Theme.textPrimary : Theme.textDisabled
            font.family: Theme.fontIcons
            font.pixelSize: 16
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        clip: true

        Controls.ScrollBar.vertical: Controls.ScrollBar {
            policy: Controls.ScrollBar.AsNeeded
        }

        ColumnLayout {
            id: content
            width: Math.max(0, scroll.width - 16)
            spacing: 16

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.audioService.preferencesReadError || root.audioService.preferencesSaveError
                wrapMode: Text.WordWrap
                color: Theme.red
                font.family: Theme.fontUi
                font.pixelSize: 13
            }

            DeviceSection { input: false }
            DeviceSection { input: true }
        }
    }

    component DeviceSection: ColumnLayout {
        id: section
        required property bool input
        readonly property var choices: root.audioService.deviceChoices.filter(choice => !!choice.input === input)
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: section.input ? "Input devices" : "Output devices"
            color: Theme.settingsSectionHeading.color
            font.family: Theme.settingsSectionHeading.fontFamily
            font.pixelSize: Theme.settingsSectionHeading.fontPixelSize
            font.weight: Theme.settingsSectionHeading.fontWeight
        }

        Text {
            Layout.fillWidth: true
            visible: section.choices.length === 0
            text: section.input ? "No input devices found" : "No output devices found"
            color: Theme.textDim
            font.family: Theme.fontUi
            font.pixelSize: 13
        }

        Repeater {
            model: section.choices

            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property var preference: root.audioService.devicePreference(modelData)
                readonly property bool hiddenDevice: preference.hidden === true
                readonly property bool activeDevice: root.audioService.deviceIsActive(modelData)
                readonly property bool selectable: root.audioService.outputSelectable(modelData)
                readonly property bool editing: !!modelData.node && root.editingKey === root.audioService.deviceKey(modelData)
                readonly property string name: root.audioService.outputDisplayName(modelData)
                readonly property string originalName: root.audioService.defaultDeviceName(modelData)
                readonly property string details: {
                    const deviceName = modelData.node?.description || root.audioService.outputDeviceName(modelData.node);
                    return [activeDevice ? "Default" : "",
                        selectable ? "" : "Unavailable", originalName !== name ? originalName : "",
                        deviceName !== name && deviceName !== originalName ? deviceName : ""].filter(Boolean).join(" · ");
                }

                Layout.fillWidth: true
                implicitHeight: cardContent.implicitHeight + 20
                radius: 14
                color: QS.cardBg
                border.width: 1
                border.color: QS.cardBorder

                ColumnLayout {
                    id: cardContent
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.preferredWidth: 34
                            horizontalAlignment: Text.AlignHCenter
                            text: root.audioService.outputIconText(card.modelData)
                            color: card.hiddenDevice ? Theme.textDim : Theme.textPrimary
                            font.family: Theme.fontIcons
                            font.pixelSize: 20
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: card.name
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                elide: Text.ElideRight
                                text: card.details
                                color: Theme.textDim
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                            }
                        }
                        ActionButton {
                            Layout.preferredWidth: 34
                            enabled: root.canSave
                            glyph: card.hiddenDevice ? "󰈉" : "󰈈"
                            tooltip: "Toggle visibility"
                            excluded: card.hiddenDevice
                            Accessible.name: "Toggle visibility for " + card.name
                            Accessible.description: card.hiddenDevice ? "Excluded" : "Visible"
                            onClicked: root.audioService.updateDevicePreference(card.modelData, { hidden: !card.hiddenDevice })
                        }
                        ActionButton {
                            Layout.preferredWidth: 34
                            glyph: card.editing ? "󰅖" : "󰏫"
                            tooltip: card.editing ? "Close editor" : "Edit device"
                            Accessible.name: tooltip + " " + card.name
                            onClicked: root.editDevice(card.modelData)
                        }
                    }

                    Rectangle {
                        visible: card.editing
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: QS.cardBorder
                    }

                    ColumnLayout {
                        visible: card.editing
                        Layout.fillWidth: true
                        spacing: 6

                        Controls.TextField {
                            id: nameField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            leftPadding: 12
                            rightPadding: 12
                            text: card.editing ? root.draftName : ""
                            placeholderText: "Custom name (optional)"
                            Accessible.name: "Custom device name"
                            maximumLength: 100
                            color: Theme.textPrimary
                            placeholderTextColor: Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: 13
                            enabled: root.canSave
                            onTextEdited: {
                                root.draftName = text;
                                nameSaveTimer.restart();
                            }
                            onEditingFinished: if (card.editing) root.saveName()
                            background: Rectangle {
                                radius: 8
                                color: QS.chipBg
                                border.width: 1
                                border.color: nameField.activeFocus ? ThemePrefs.AccentService.accent : QS.chipBorder
                            }
                        }

                        Text {
                            text: "Device icon"
                            color: Theme.textDim
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: root.audioService.deviceIcons

                                delegate: Controls.Button {
                                    id: iconButton
                                    required property var modelData
                                    readonly property string currentIcon: root.audioService.deviceIcons.some(
                                        option => option.id === card.preference.icon) ? card.preference.icon : ""
                                    readonly property bool selected: modelData.id === currentIcon
                                    width: modelData.glyph ? 40 : implicitWidth
                                    height: 36
                                    enabled: root.canSave
                                    hoverEnabled: true
                                    Accessible.name: modelData.label
                                    Controls.ToolTip.text: modelData.label
                                    Controls.ToolTip.visible: hovered
                                    Controls.ToolTip.delay: 450
                                    onClicked: root.audioService.updateDevicePreference(card.modelData, { icon: modelData.id })

                                    background: Rectangle {
                                        radius: 8
                                        color: iconButton.selected ? ThemePrefs.AccentService.tileActiveBg
                                            : iconButton.hovered ? QS.chipBgHover : QS.chipBg
                                        border.width: iconButton.visualFocus ? 1 : 0
                                        border.color: ThemePrefs.AccentService.accent
                                    }
                                    contentItem: Text {
                                        text: iconButton.modelData.glyph || iconButton.modelData.label
                                        color: iconButton.enabled ? Theme.textPrimary : Theme.textDisabled
                                        font.family: iconButton.modelData.glyph ? Theme.fontIcons : Theme.fontUi
                                        font.pixelSize: iconButton.modelData.glyph ? 18 : 13
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
