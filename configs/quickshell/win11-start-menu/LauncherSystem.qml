import QtQuick
import Quickshell
import Quickshell.Io
import "LauncherLogic.js" as Logic

Scope {
    id: system

    required property bool isHyprland
    required property bool isNiri
    required property string userName
    property var configuredPowerActions: []
    property var brightnessMonitors: []
    property var shortcutRows: []
    readonly property bool shortcutsLoading: shortcutsProcess.running
    readonly property var powerActions: {
        const labels = {lock: "Заблокировать", logout: "Выйти из сеанса", restart: "Перезагрузить", shutdown: "Выключить"};
        const actions = configuredPowerActions.map(action => ({
            id: action.id,
            label: labels[action.id] || action.label || action.id,
            command: action.command
        }));
        if (isNiri) actions.push({id: "screens-off", label: "Выключить экраны", command: ["niri", "msg", "action", "power-off-monitors"]});
        return actions;
    }
    property var pendingBrightness: ({})

    function execute(action) {
        if (!Array.isArray(action?.command) || action.command.length === 0) return;
        spawn("start-menu-" + (action.id || "action"), action.command.map(part => String(part).replace("__USER__", userName)));
    }

    function spawn(id, command, workingDirectory) {
        const suffix = Date.now().toString(36) + Math.floor(Math.random() * 0x10000).toString(16);
        const context = {command: Logic.scopedCommand(id, command, suffix)};
        if (workingDirectory) context.workingDirectory = workingDirectory;
        Quickshell.execDetached(context);
    }

    function refreshShortcuts() {
        if (isHyprland && !shortcutsProcess.running) shortcutsProcess.running = true;
    }

    function shortcutRow(binding) {
        const keyNames = {
            Return: "Enter", Escape: "Esc", Left: "←", Right: "→", Up: "↑", Down: "↓",
            Page_Up: "Page Up", Page_Down: "Page Down", mouse_up: "Колесо ↑", mouse_down: "Колесо ↓",
            XF86AudioRaiseVolume: "Громкость +", XF86AudioLowerVolume: "Громкость −",
            XF86AudioMute: "Mute", XF86AudioMicMute: "Mic Mute", XF86AudioPlay: "Play/Pause",
            XF86AudioStop: "Stop", XF86AudioPrev: "Prev", XF86AudioNext: "Next",
            XF86MonBrightnessUp: "Яркость +", XF86MonBrightnessDown: "Яркость −"
        };
        const keys = [];
        if (binding.modmask & 64) keys.push("Super");
        if (binding.modmask & 4) keys.push("Ctrl");
        if (binding.modmask & 8) keys.push("Alt");
        if (binding.modmask & 1) keys.push("Shift");
        const key = String(binding.key || "");
        keys.push(keyNames[key] || (key.length === 1 ? key.toUpperCase() : key || String(binding.keycode || "")));
        const chord = keys.join("+");
        return {label: binding.description, chord, searchable: Logic.normalize(binding.description + " " + chord)};
    }

    Process {
        id: shortcutsProcess
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector { id: shortcutsOutput }
        onExited: exitCode => {
            try {
                const bindings = exitCode === 0 ? JSON.parse(shortcutsOutput.text) : [];
                system.shortcutRows = bindings.filter(binding => binding.description && (!binding.submap || binding.submap === "default"))
                    .map(binding => system.shortcutRow(binding));
            } catch (_) { system.shortcutRows = []; }
        }
    }

    function refreshBrightness() {
        if (!brightnessReader.running) brightnessReader.running = true;
    }

    function setBrightness(output, value) {
        pendingBrightness[output] = value;
        brightnessDebounce.restart();
    }

    function writeBrightness() {
        if (brightnessWriter.running) return;
        const output = Object.keys(pendingBrightness)[0];
        if (!output) return;
        const value = pendingBrightness[output];
        delete pendingBrightness[output];
        brightnessWriter.command = ["monitor-brightness", "set", output, String(value)];
        brightnessWriter.running = true;
    }

    Process {
        id: brightnessReader
        command: ["monitor-brightness", "list"]
        stdout: StdioCollector { id: brightnessOutput }
        onExited: exitCode => {
            const monitors = [];
            if (exitCode === 0) {
                for (const line of brightnessOutput.text.split("\n")) {
                    const [name, current, limit] = line.split(":");
                    const value = Number.parseInt(current, 10);
                    const max = Number.parseInt(limit, 10);
                    if (name && Number.isFinite(value) && max > 0) monitors.push({name, value, max});
                }
            }
            system.brightnessMonitors = monitors;
        }
    }

    Timer { id: brightnessDebounce; interval: 120; onTriggered: system.writeBrightness() }
    Process {
        id: brightnessWriter
        onExited: { if (!brightnessDebounce.running) system.writeBrightness(); }
    }
}
