import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "LauncherLogic.js" as Logic

Scope {
    id: root

    readonly property string userName: String(Quickshell.env("USER") || "user")
    readonly property string stateHome: String(Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
    readonly property string stateDir: stateHome + "/win11-start-menu"
    property bool stateDirReady: false
    property string stateError: ""
    property string activeOutput: ""
    property string lastOutput: ""

    property string profileName: userName
    property string profileGlyph: userName.slice(0, 1).toUpperCase()
    property var quickActions: []
    property var pinnedIds: []
    property var recentIds: []
    property var catalog: []
    readonly property var pinnedEntries: {
        const indexed = new Map(catalog.map(row => [row.id, row.entry]));
        return pinnedIds.map(id => indexed.get(id)).filter(Boolean);
    }
    readonly property bool isHyprland: outputs.isHyprland
    readonly property var powerActions: system.powerActions
    readonly property var brightnessMonitors: system.brightnessMonitors
    readonly property var shortcutRows: system.shortcutRows
    readonly property bool shortcutsLoading: system.shortcutsLoading

    function refreshCatalog() {
        catalog = Logic.indexApplications(DesktopEntries.applications.values || []);
    }

    function iconSource(entry) {
        return Quickshell.iconPath(entry.icon || "application-x-executable", "application-x-executable");
    }

    function loadConfiguration() {
        let defaults = {};
        try { defaults = JSON.parse(defaultsFile.text()) || {}; } catch (_) {}
        profileName = String(defaults.profile?.name || userName);
        profileGlyph = String(defaults.profile?.glyph || profileGlyph);
        quickActions = Array.isArray(defaults.quickActions) ? defaults.quickActions : [];
        system.configuredPowerActions = Array.isArray(defaults.powerActions) ? defaults.powerActions : [];
        const state = Logic.decodeState(stateFile.text(), defaults.pinned);
        pinnedIds = state.pinned;
        recentIds = state.recent;
    }

    function persist() {
        if (stateDirReady) stateFile.setText(JSON.stringify({version: 2, pinned: pinnedIds, recent: recentIds}, null, 2) + "\n");
        else if (!makeStateDir.running) makeStateDir.running = true;
    }

    function reportWriteFailure() {
        stateDirReady = false;
        stateError = "Не удалось сохранить закрепления и историю запусков.";
    }

    function togglePin(id) {
        const index = pinnedIds.indexOf(id);
        pinnedIds = index < 0 ? pinnedIds.concat(id) : pinnedIds.filter(current => current !== id);
        persist();
    }

    function movePinned(id, index) {
        const order = Logic.reorderPins(pinnedIds, pinnedEntries.map(entry => entry.id), id, index);
        if (order !== pinnedIds) {
            pinnedIds = order;
            persist();
        }
    }

    function launch(entry) {
        if (!entry) return;
        hideMenu();
        recentIds = Logic.recordRecent(recentIds, entry.id);
        const command = Array.from(entry.command || []);
        if (command.length === 0) {
            entry.execute();
        } else {
            system.spawn(entry.id, entry.runInTerminal ? ["kitty", "-e"].concat(command) : command,
                entry.workingDirectory);
        }
        persist();
    }

    function executeAction(action) {
        if (!Array.isArray(action?.command) || action.command.length === 0) return;
        hideMenu();
        system.execute(action);
    }

    function refreshBrightness() { system.refreshBrightness(); }
    function setBrightness(output, value) { system.setBrightness(output, value); }
    function refreshShortcuts() { system.refreshShortcuts(); }

    function showMenu() {
        if (activeOutput) return;
        const names = Quickshell.screens.map(screen => screen.name);
        if (!names.length) return;
        const focused = outputs.focusedName;
        activeOutput = names.includes(focused) ? focused : names.includes(lastOutput) ? lastOutput : names[0];
        lastOutput = activeOutput;
    }

    function hideMenu() { activeOutput = ""; }
    function toggleMenu() { if (activeOutput) hideMenu(); else showMenu(); }

    LauncherOutputs { id: outputs }
    LauncherSystem { id: system; isHyprland: outputs.isHyprland; isNiri: outputs.isNiri; userName: root.userName }

    FileView {
        id: defaultsFile
        path: Qt.resolvedUrl("./defaults.json")
        blockLoading: true
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/state.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaved: root.stateError = ""
        onSaveFailed: root.reportWriteFailure()
    }

    Process {
        id: makeStateDir
        command: ["mkdir", "-p", root.stateDir]
        onExited: exitCode => {
            if (exitCode !== 0) root.reportWriteFailure();
            else {
                root.stateDirReady = true;
                root.persist();
            }
        }
    }

    IpcHandler {
        target: "start-menu"
        function toggle(): void { root.toggleMenu(); }
        function show(): void { root.showMenu(); }
        function hide(): void { root.hideMenu(); }
        function brightness(): void { root.refreshBrightness(); }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { root.refreshCatalog(); }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.activeOutput && !Quickshell.screens.some(screen => screen.name === root.activeOutput)) root.hideMenu();
        }
    }

    Component.onCompleted: {
        loadConfiguration();
        refreshCatalog();
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel
            required property var modelData
            readonly property bool selected: root.activeOutput === modelData.name
            screen: modelData
            visible: true
            color: "transparent"
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "win11-start-menu"
            WlrLayershell.keyboardFocus: selected ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: panel.selected ? view : null }

            LauncherView {
                id: view
                anchors.fill: parent
                controller: root
                shown: panel.selected
            }
        }
    }
}
