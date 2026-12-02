import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: outputs

    readonly property var desktops: String(Quickshell.env("XDG_CURRENT_DESKTOP") || "").toLowerCase().split(":")
    readonly property bool isHyprland: desktops.includes("hyprland") || Boolean(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
    readonly property bool isNiri: !isHyprland && (desktops.includes("niri") || Boolean(Quickshell.env("NIRI_SOCKET")))
    readonly property string focusedName: isHyprland ? Hyprland.focusedMonitor?.name || "" : niriFocusedName
    property string niriFocusedName: ""
    property var workspaces: ({})

    function handleNiriEvent(line) {
        let event;
        try { event = JSON.parse(line); } catch (_) { return; }
        if (event.WorkspacesChanged) {
            const next = {};
            for (const workspace of event.WorkspacesChanged.workspaces) {
                next[workspace.id] = workspace.output;
                if (workspace.is_focused && workspace.output) niriFocusedName = workspace.output;
            }
            workspaces = next;
        } else if (event.WorkspaceActivated?.focused) {
            const name = workspaces[event.WorkspaceActivated.id];
            if (name) niriFocusedName = name;
        }
    }

    Process {
        id: niriEvents
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser { onRead: line => outputs.handleNiriEvent(line) }
        onExited: reconnect.restart()
    }

    Timer { id: reconnect; interval: 2000; onTriggered: niriEvents.running = outputs.isNiri }
    Component.onCompleted: niriEvents.running = outputs.isNiri
}
