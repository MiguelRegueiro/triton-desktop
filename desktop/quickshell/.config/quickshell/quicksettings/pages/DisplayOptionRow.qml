import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
pragma ComponentBehavior: Bound
import "../../theme/Theme.js" as Theme
import "../../theme" as ThemePrefs
import "../QuickSettingsStyle.js" as QS

Rectangle {
    id: root

    required property string label
    property string valueText: ""
    property var options: []
    property string currentValue: ""
    property bool visibilityToggle: false
    property bool busy: false
    property bool openBelow: false
    property alias action: actionLoader.sourceComponent
    signal chosen(string value)

    Layout.fillWidth: true
    Layout.preferredHeight: 56
    color: QS.cardBg
    radius: 16
    border.width: 1
    border.color: QS.cardBorder

    onVisibleChanged: if (!visible) menu.close()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 10
        spacing: 10

        Text {
            Layout.fillWidth: true
            text: root.label
            color: Theme.textPrimary
            font.family: Theme.fontUi
            font.pixelSize: 13
        }
        Loader {
            id: actionLoader

            visible: item !== null
        }
        Rectangle {
            id: trigger

            visible: !root.visibilityToggle
            Layout.preferredWidth: 194
            Layout.preferredHeight: 38
            radius: 10
            color: hover.hovered ? QS.chipBgHover : QS.chipBg
            border.width: 1
            border.color: hover.hovered ? QS.chipBorderHover : QS.chipBorder

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: chevron.left
                anchors.rightMargin: 8
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.valueText
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Canvas {
                id: chevron
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 8
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.strokeStyle = Theme.textDim;
                    ctx.lineWidth = 1.7;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.beginPath();
                    ctx.moveTo(1.5, 2);
                    ctx.lineTo(6, 6);
                    ctx.lineTo(10.5, 2);
                    ctx.stroke();
                }
            }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                enabled: !root.busy && root.options.length > 0
                cursorShape: Qt.PointingHandCursor
                onClicked: menu.opened ? menu.close() : menu.open()
            }
        }
        Controls.Button {
            id: eyeButton

            readonly property bool barShown: root.currentValue === "shown"
            readonly property string actionText: (barShown ? "Hide " : "Show ") + root.label.toLowerCase()

            visible: root.visibilityToggle
            Layout.preferredWidth: 42
            Layout.preferredHeight: 38
            enabled: !root.busy
            hoverEnabled: true
            Accessible.name: actionText
            Accessible.description: root.currentValue === "mixed" ? "Some secondary top bars are shown" : ""
            Controls.ToolTip.visible: hovered
            Controls.ToolTip.delay: 450
            Controls.ToolTip.text: actionText
            onClicked: root.chosen(barShown ? "hidden" : "shown")

            background: Rectangle {
                radius: 10
                color: eyeButton.hovered ? QS.chipBgHover : QS.chipBg
                border.width: 1
                border.color: eyeButton.visualFocus ? ThemePrefs.AccentService.accent : QS.chipBorder
            }
            contentItem: Text {
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: eyeButton.barShown ? "󰈈" : root.currentValue === "mixed" ? "󰛐" : "󰈉"
                color: eyeButton.enabled ? Theme.textPrimary : Theme.textDim
                font.family: Theme.fontIcons
                font.pixelSize: 18
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }

    Controls.Popup {
        id: menu
        parent: trigger
        x: 0
        y: root.openBelow ? trigger.height + 6 : -height - 6
        width: trigger.width
        height: Math.min(288, root.options.length * 40 + 12)
        padding: 6
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent

        background: Rectangle {
            radius: 12
            color: Qt.rgba(QS.surfaceBg.r, QS.surfaceBg.g, QS.surfaceBg.b, 1)
            border.width: 1
            border.color: QS.cardBorderHover
        }
        contentItem: ListView {
            clip: true
            model: root.options
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                required property var modelData
                readonly property bool selected: String(modelData.value) === root.currentValue
                width: ListView.view.width
                height: 40
                radius: 8
                color: selected ? QS.cardActiveBg
                                : optionHover.hovered ? QS.chipBgHover : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: checkmark.visible ? checkmark.left : parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: parent.modelData.label
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                }
                Text {
                    id: checkmark

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: parent.selected
                    text: "✓"
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                }
                HoverHandler { id: optionHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        menu.close();
                        if (!parent.selected)
                            root.chosen(String(parent.modelData.value));
                    }
                }
            }
        }
    }
}
