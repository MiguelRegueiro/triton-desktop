pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../../theme/Theme.js" as Theme
import "../../components" as Components
import "../../theme" as ThemePrefs
import "../QuickSettingsStyle.js" as QS
import "../widgets" as Widgets

FocusScope {
    id: root

    required property var service
    required property bool menuOpen
    property string selected: ""
    property bool choosing: false
    // Keep the last rows during the slide out, even though discovery stops immediately.
    property var devices: []
    Binding on devices {
        when: root.menuOpen || !root.visible
        value: root.menuOpen ? root.service.devices : []
        restoreMode: Binding.RestoreNone
    }
    readonly property string source: service.outputs.includes(selected) ? selected : service.primary
    readonly property bool pairing: service.phase === "pairing"
    readonly property bool stopping: service.phase === "stopping"
    signal backClicked

    implicitHeight: content.implicitHeight
    enabled: menuOpen
    Keys.onEscapePressed: {
        if (choosing)
            choosing = false;
        else
            backClicked();
    }

    onMenuOpenChanged: {
        if (menuOpen) {
            selected = "";
            choosing = false;
            service.pickerOpen = true;
            if (!service.busy)
                service.browse();
            forceActiveFocus();
        } else {
            code.clear();
            service.closePicker();
        }
    }

    onPairingChanged: {
        code.clear();
        if (pairing && menuOpen)
            code.forceActiveFocus();
    }

    component Label: Text {
        font.family: Theme.fontUi
        font.pixelSize: 13
        color: Theme.textPrimary
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Action: Controls.Button {
        id: action

        property string glyph: ""
        property string detail: ""
        property string trailing: ""
        property bool highlight: false

        implicitHeight: detail ? 58 : 40
        padding: 10
        hoverEnabled: true
        Accessible.name: text
        background: Rectangle {
            radius: Math.min(height / 2, 17)
            color: action.highlight ? (action.hovered ? ThemePrefs.AccentService.tileActiveBgHover : ThemePrefs.AccentService.tileActiveBg)
                : action.hovered ? QS.cardBgHover : QS.cardBg
            border.width: 1
            border.color: action.visualFocus ? Theme.textPrimary : QS.cardBorder
            Behavior on color { ColorAnimation { duration: Theme.hoverAnimDuration } }
        }
        contentItem: RowLayout {
            spacing: 10
            opacity: action.enabled ? 1 : 0.6
            Label {
                visible: !!action.glyph
                Layout.preferredWidth: 20
                horizontalAlignment: Text.AlignHCenter
                text: action.glyph
                font.family: Theme.fontIcons
                font.pixelSize: 17
            }
            ColumnLayout {
                Layout.fillWidth: true
                visible: !!action.text
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: action.text
                    font.weight: Font.Medium
                    horizontalAlignment: action.glyph ? Text.AlignLeft : Text.AlignHCenter
                }
                Label {
                    visible: !!action.detail
                    Layout.fillWidth: true
                    text: action.detail
                    color: Theme.textDim
                    font.pixelSize: 12
                }
            }
            Label {
                visible: !!action.trailing
                text: action.trailing
                font.family: Theme.fontIcons
                font.pixelSize: 16
                color: Theme.textDim
            }
        }
    }

    ColumnLayout {
        id: content

        width: parent.width
        spacing: 10

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            radius: 18
            color: QS.cardBg
            border.width: 1
            border.color: QS.cardBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 0

                Widgets.PageHeaderButton {
                    onClicked: root.backClicked()
                }

                Label {
                    Layout.leftMargin: 8
                    Layout.preferredWidth: 24
                    horizontalAlignment: Text.AlignHCenter
                    text: root.service.sharing ? "󰄙" : "󰄘"
                    font.family: Theme.fontIcons
                    font.pixelSize: 20
                    color: root.service.sharing ? ThemePrefs.AccentService.accent : Theme.textDim
                }

                Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    text: "Screen Mirroring"
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                Controls.BusyIndicator {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    Layout.rightMargin: 6
                    visible: running
                    running: root.menuOpen && (root.service.scanning || root.service.phase === "connecting" || root.stopping)
                }

                Widgets.PageHeaderButton {
                    visible: !root.service.busy && !root.service.scanning
                    glyph: "󰑐"
                    Accessible.name: "Search again"
                    onClicked: root.service.browse()
                }
            }
        }

        Action {
            Layout.fillWidth: true
            visible: !root.service.busy && root.service.outputs.length > 1
            glyph: "󰍹"
            text: root.source + (root.source === root.service.primary ? "  ·  Main display" : "")
            detail: "Screen to share"
            trailing: root.choosing ? "󰅃" : "󰅀"
            onClicked: root.choosing = !root.choosing
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 248)
            visible: !root.service.busy && count > 0
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: root.choosing ? root.service.outputs : root.devices
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Action {
                required property var modelData

                width: ListView.view.width
                readonly property bool isOutput: typeof modelData === "string"
                glyph: isOutput ? "󰍹" : "󰔂"
                text: isOutput ? modelData : (modelData.name || modelData.host)
                detail: isOutput ? "" : (modelData.protocol === "cast" ? "Google Cast" : "AirPlay") + "  ·  " + modelData.host
                trailing: isOutput && root.source === modelData ? "󰄬" : ""
                highlight: isOutput && root.source === modelData
                onClicked: {
                    if (root.choosing) {
                        root.selected = modelData;
                        root.choosing = false;
                    } else {
                        root.service.start(modelData, root.source);
                    }
                }
            }
        }

        ColumnLayout {
            visible: root.service.busy || (root.menuOpen && !root.choosing && root.devices.length === 0)
            Layout.fillWidth: true
            spacing: 6
            Item { implicitHeight: 6 }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: root.service.sharing ? "󰄙" : "󰄘"
                font.family: Theme.fontIcons
                font.pixelSize: 32
                color: root.service.sharing ? Theme.blue : Theme.textDim
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 15
                font.weight: Font.DemiBold
                text: root.service.busy ? root.service.displayName : root.service.errorMessage ? "Mirroring unavailable" : root.service.scanning ? "Looking for TVs…" : "No displays found"
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: Theme.textDim
                text: {
                    if (root.stopping)
                        return "Stopping…";
                    if (root.service.sharing)
                        return "Sharing " + root.service.output + "  ·  " + root.service.resolution + "p  ·  Auto"
                            + (root.service.audioSink ? "\nChoose where sound plays in Quick Settings." : "\nTV audio unavailable. Sound stays on this computer.");
                    if (root.pairing)
                        return root.service.password ? "Enter the TV’s AirPlay password." : "Enter the code shown on the TV.";
                    if (root.service.busy)
                        return "Connecting " + root.service.output + "…";
                    return root.service.errorMessage || "Turn on Google Cast or AirPlay and connect the TV to this network.";
                }
            }
            Item { implicitHeight: 6 }
        }

        Label {
            visible: !root.service.busy && !root.choosing && root.devices.length > 0 && text.length > 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: Theme.red
            wrapMode: Text.WordWrap
            text: root.service.errorMessage
        }

        RowLayout {
            visible: root.pairing
            Controls.TextField {
                id: code

                Layout.fillWidth: true
                Layout.preferredHeight: 40
                maximumLength: 128
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                placeholderText: root.service.password ? "Password" : "Pairing code"
                color: Theme.textPrimary
                placeholderTextColor: Theme.textDim
                font.family: Theme.fontUi
                leftPadding: 14
                onAccepted: root.service.pair(text)
                background: Rectangle {
                    radius: 16
                    color: QS.cardBg
                    border.color: code.activeFocus ? Theme.blue : QS.cardBorder
                }
            }
            Action {
                text: "Connect"
                enabled: code.length > 0
                highlight: true
                onClicked: root.service.pair(code.text)
            }
        }

        Components.MirrorStopButton {
            Layout.alignment: Qt.AlignHCenter
            service: root.service
        }

        Action {
            visible: root.service.busy && !root.service.sharing
            Layout.fillWidth: true
            text: "Cancel"
            enabled: !root.stopping
            onClicked: root.service.stop()
        }
    }
}
