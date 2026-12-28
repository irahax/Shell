pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower

// Session and power actions: the quick settings power row and the power menu (CTRL+ALT+Delete, the power button),
// and the power modes.
Singleton {
    id: root

    // Keep awake (quick settings): every screen's line holds an idle inhibitor, which hypridle honours,
    // so nothing dims, locks or suspends. For this session only.
    property bool keepAwake: false

    function lock() {
        Lock.lock();
    }

    function logout() {
        Hyprland.dispatch("hl.dsp.exit()");   // Hyprland 0.55 Lua dispatcher
    }

    // elogind's loginctl has these verbs, systemd's does not: there they are systemctl's.
    function system(verb) {
        Quickshell.execDetached(["sh", "-c", "[ -d /run/systemd/system ] && exec systemctl \"$1\"; exec loginctl \"$1\"", "sh", verb]);
    }

    function suspend() {
        system("suspend");
    }

    function restart() {
        system("reboot");
    }

    function poweroff() {
        system("poweroff");
    }

    // Power modes, from power-profiles-daemon (kira-power-profiles on Kira): "power-saver", "balanced", "performance".
    // No daemon, no modes (quick settings shows no row). Some machines have no performance mode.
    property bool modesFound: false
    readonly property var modes: !modesFound ? [] : PowerProfiles.hasPerformanceProfile ? ["power-saver", "balanced", "performance"] : ["power-saver", "balanced"]
    readonly property string mode: PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver"
        : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    readonly property var modeNames: ({ "power-saver": "Power saver", "balanced": "Balanced", "performance": "Performance" })

    function setMode(name) {
        PowerProfiles.profile = name === "power-saver" ? PowerProfile.PowerSaver : name === "performance" ? PowerProfile.Performance : PowerProfile.Balanced;
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v powerprofilesctl"]
        onExited: code => root.modesFound = code === 0
    }
}
