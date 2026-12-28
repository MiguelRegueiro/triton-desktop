import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../theme/Theme.js" as Theme

Row {
    id: trayRow

    required property var targetScreen
    property int barHeight: 34
    readonly property bool hasVisibleItems: {
        for (let index = 0; index < SystemTray.items.values.length; index++) {
            const item = SystemTray.items.values[index];
            const itemId = (item.id || "").toLowerCase();
            if (!itemId.includes("blueman") && !itemId.includes("fcitx") && (item.status !== Status.Passive || item.onlyMenu))
                return true;
        }

        return false;
    }

    spacing: 2
    leftPadding: hasVisibleItems ? 4 : 0
    rightPadding: hasVisibleItems ? 4 : 0

    // Native QsMenuAnchor popups take focus without a Wayland text-input
    // context. Keep the whole menu tree on one surface, like Quick Settings.
    property Item menuSource: null

    LazyLoader {
        active: trayRow.menuSource !== null

        PanelWindow {
            id: popup

            readonly property var sourceItem: trayRow.menuSource
            readonly property var handle: sourceItem && sourceItem.modelData.hasMenu ? sourceItem.modelData.menu : null
            property var submenus: []

            function dismiss() {
                trayRow.menuSource = null;
            }

            function back() {
                if (!submenus.length) {
                    dismiss();
                    return;
                }
                const previous = submenus[submenus.length - 1];
                submenus = submenus.slice(0, -1);
                previous.destroy();
            }

            function choose(entry) {
                if (!entry || !entry.enabled || entry.isSeparator)
                    return;
                if (entry.hasChildren) {
                    const submenu = opener.createObject(popup, {menu: entry});
                    submenus = submenus.concat([submenu]);
                } else {
                    entry.triggered();
                    dismiss();
                }
            }

            screen: trayRow.targetScreen
            visible: true
            color: "transparent"
            exclusiveZone: 0
            WlrLayershell.namespace: "qs-tray-menu"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            onHandleChanged: if (!handle) dismiss()
            Component.onCompleted: {
                if (!handle)
                    dismiss();
            }

            QsMenuOpener {
                id: rootMenu
                menu: popup.handle
            }

            Component {
                id: opener
                QsMenuOpener {}
            }

            TextInput {
                width: 1
                height: 1
                opacity: 0
                focus: true
                cursorVisible: false
                onTextChanged: clear()
                Keys.onEscapePressed: popup.back()
                Keys.onLeftPressed: popup.back()
                Keys.onDownPressed: entries.incrementCurrentIndex()
                Keys.onUpPressed: entries.decrementCurrentIndex()
                Keys.onReturnPressed: popup.choose(entries.currentItem?.modelData)
                Keys.onEnterPressed: popup.choose(entries.currentItem?.modelData)
                Keys.onRightPressed: {
                    if (entries.currentItem?.modelData.hasChildren)
                        popup.choose(entries.currentItem.modelData);
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: popup.dismiss()
            }

            Rectangle {
                id: panel
                readonly property real center: popup.sourceItem ? popup.sourceItem.mapToItem(null, popup.sourceItem.width / 2, 0).x : 0
                x: Math.max(8, Math.min(center - width / 2, popup.width - width - 8))
                y: trayRow.barHeight + 6
                width: Math.min(320, popup.width - 16)
                height: entries.height + backButton.height + 12
                radius: Theme.qsRadius
                color: Theme.menuBg
                border.color: Theme.menuSurfaceOutline

                MouseArea {
                    id: backButton
                    x: 6
                    y: 6
                    width: parent.width - 12
                    height: visible ? 32 : 0
                    visible: popup.submenus.length > 0
                    hoverEnabled: true
                    onClicked: popup.back()
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        text: "‹  Back"
                        color: backButton.containsMouse ? Theme.textPrimary : Theme.textDim
                    }
                }

                ListView {
                    id: entries
                    x: 6
                    y: backButton.y + backButton.height
                    width: parent.width - 12
                    height: Math.max(0, Math.min(contentHeight, popup.height - panel.y - y - 16))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationWraps: true
                    model: popup.submenus.length ? popup.submenus[popup.submenus.length - 1].children : rootMenu.children

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: entries.width
                        height: modelData.isSeparator ? 9 : 32
                        radius: Theme.radiusSmall
                        color: ListView.isCurrentItem && modelData.enabled && !modelData.isSeparator ? Theme.hoverBgStrong : "transparent"

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            visible: row.modelData.isSeparator
                            color: Theme.menuSurfaceOutline
                        }

                        Image {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            source: row.modelData.icon
                            visible: row.modelData.buttonType === QsMenuButtonType.None
                        }

                        Text {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.checkState === Qt.PartiallyChecked ? "−" : row.modelData.checkState === Qt.Checked ? (row.modelData.buttonType === QsMenuButtonType.RadioButton ? "●" : "✓") : ""
                            color: Theme.textPrimary
                        }

                        Text {
                            x: 32
                            width: parent.width - 56
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.text.replace(/&&|&/g, match => match === "&&" ? "&" : "")
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: Theme.fontUi
                            font.pixelSize: 14
                            color: row.modelData.enabled ? Theme.textPrimary : Theme.textDisabled
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.hasChildren ? "›" : ""
                            color: Theme.textDim
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: entries.currentIndex = row.index
                            onClicked: popup.choose(row.modelData)
                        }
                    }
                }
            }
        }
    }

    Repeater {
        model: SystemTray.items

        delegate: Rectangle {
            id: trayItem

            required property SystemTrayItem modelData
            readonly property string itemId: (modelData.id || "").toLowerCase()
            readonly property bool hovered: hover.hovered

            visible: !itemId.includes("blueman") && !itemId.includes("fcitx") && (modelData.status !== Status.Passive || modelData.onlyMenu)
            height: Math.min(trayRow.barHeight, Theme.barItemHeight)
            width: height
            radius: Theme.radiusSmall
            color: hovered ? Theme.hoverBg : "transparent"

            Image {
                anchors.centerIn: parent
                width: 16
                height: 16
                source: trayItem.modelData.icon
                smooth: true
                mipmap: true
                opacity: (trayItem.itemId === "triton-connect"
                    || trayItem.modelData.status === Status.NeedsAttention) ? 1 : 0.85
            }

            HoverHandler {
                id: hover

                blocking: false
                cursorShape: Qt.ArrowCursor
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton) {
                        trayItem.modelData.secondaryActivate();
                    } else if (mouse.button === Qt.RightButton) {
                        if (trayItem.modelData.hasMenu)
                            trayRow.menuSource = trayItem;
                        else
                            trayItem.modelData.activate();
                    } else {
                        if (trayItem.modelData.onlyMenu && trayItem.modelData.hasMenu)
                            trayRow.menuSource = trayItem;
                        else
                            trayItem.modelData.activate();
                    }
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Theme.hoverAnimDuration
                }

            }

        }

    }

}
