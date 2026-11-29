import QtQuick
import Quickshell.Services.UPower

Item {
    readonly property var device: UPower.displayDevice
    // UPower exposes displayDevice before its first statistics query. Its
    // percentage can read as 0 during that window, so don't publish a battery
    // value until the device is initialized.
    readonly property bool present: device && device.ready && device.isPresent && device.percentage >= 0
    readonly property int percent: present ? Math.min(100, Math.round(device.percentage * 100)) : -1
    readonly property bool charging: present && (device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.FullyCharged)
    readonly property bool full: present && device.state === UPowerDeviceState.FullyCharged
    readonly property bool discharging: present && device.state === UPowerDeviceState.Discharging
    readonly property bool onBattery: UPower.onBattery
    readonly property real secondsLeft: present && discharging ? device.timeToEmpty : 0
}
