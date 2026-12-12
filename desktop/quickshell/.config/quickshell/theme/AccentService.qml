pragma Singleton

import QtQuick
import QtCore
import Quickshell

QtObject {
    id: root

    property color accent: "#3f6fd5"
    property bool classicBatteryIndicator: false
    readonly property color tileActiveBg: Qt.rgba(accent.r * 0.78, accent.g * 0.78, accent.b * 0.78, 1)
    readonly property color tileActiveBgHover: Qt.rgba(accent.r * 0.92, accent.g * 0.92, accent.b * 0.92, 1)
    readonly property color tileActiveBorder: Qt.rgba(accent.r, accent.g, accent.b, 0.42)
    readonly property color tileActiveBorderHover: Qt.rgba(accent.r, accent.g, accent.b, 0.62)

    readonly property var presets: [
        { name: "Blue", color: "#3f6fd5" },
        { name: "Purple", color: "#8b5cf6" },
        { name: "Teal", color: "#14a89a" },
        { name: "Green", color: "#28a36a" },
        { name: "Amber", color: "#d99019" },
        { name: "Rose", color: "#df5277" }
    ]

    function normalizeHex(value) {
        let hex = String(value || "").trim().replace(/^#/, "");
        if (/^[0-9a-fA-F]{3}$/.test(hex))
            hex = hex.split("").map(character => character + character).join("");
        if (!/^[0-9a-fA-F]{6}$/.test(hex))
            return "";
        return `#${hex.toLowerCase()}`;
    }

    function setAccent(value) {
        const normalized = normalizeHex(value);
        if (!normalized)
            return false;
        root.accent = normalized;
        root.appearanceSettings.setValue("accent", normalized);
        return true;
    }

    function setClassicBatteryIndicator(enabled: bool): void {
        root.classicBatteryIndicator = enabled;
        root.appearanceSettings.setValue("batteryIndicator", enabled ? "classic" : "pill");
    }

    Component.onCompleted: {
        const saved = normalizeHex(root.appearanceSettings.value("accent", "#3f6fd5"));
        if (saved)
            root.accent = saved;
        root.classicBatteryIndicator = root.appearanceSettings.value("batteryIndicator", "pill") === "classic";
    }

    property Settings appearanceSettings: Settings {
        category: "Appearance"
        location: Qt.resolvedUrl(Quickshell.statePath("appearance.ini"))
    }
}
