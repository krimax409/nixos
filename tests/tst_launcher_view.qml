import QtQuick
import QtTest
import "../configs/quickshell/win11-start-menu" as Launcher
import "../configs/quickshell/win11-start-menu/LauncherLogic.js" as Logic

Item {
    id: host
    width: 1024
    height: 768

    QtObject {
        id: fixture
        property string launched: ""
        property string action: ""
        property string moved: ""
        property int closes: 0
        property bool isHyprland: true
        property string profileName: "Krimax"
        property string profileGlyph: "K"
        property string stateError: ""
        property var entries: [
            {id: "firefox", name: "Firefox", icon: ""},
            {id: "developer", name: "Firefox Developer Edition", icon: ""},
            {id: "kitty", name: "Kitty", icon: ""}
        ]
        property var extraEntries: []
        readonly property var catalog: Logic.indexApplications(entries.concat(extraEntries))
        property var pinnedEntries: [entries[0], entries[2]]
        property var quickActions: [{id: "files", label: "Files"}, {id: "power", label: "Power"}]
        property var powerActions: [{id: "lock", label: "Lock"}, {id: "restart", label: "Restart"}]
        property var brightnessMonitors: []
        property bool shortcutsLoading: false
        property var shortcutRows: []

        function iconSource(entry) { return ""; }
        function launch(entry) { launched = entry.id; }
        function togglePin(id) { action = "pin:" + id; }
        function movePinned(id, index) { moved = id + ":" + index; }
        function executeAction(row) { action = row.id; }
        function refreshBrightness() {}
        function setBrightness(output, value) {}
        function refreshShortcuts() {}
        function hideMenu() { closes++; }
    }

    Launcher.LauncherView {
        id: view
        anchors.fill: parent
        controller: fixture
        shown: false
    }

    TestCase {
        name: "LauncherView"
        when: windowShown

        function field() { return findChild(view, "launcher-search"); }
        function grid() { return findChild(view, "launcher-pins"); }
        function panel() { return findChild(view, "launcher-card"); }
        function results() { return findChild(view, "launcher-app-list"); }
        function menu() { return findChild(view, "launcher-popup"); }

        function init() {
            host.width = 1024;
            host.height = 768;
            fixture.extraEntries = [];
            fixture.pinnedEntries = [fixture.entries[0], fixture.entries[2]];
            fixture.launched = "";
            fixture.action = "";
            fixture.moved = "";
            fixture.closes = 0;
            view.shown = false;
            view.shown = true;
            tryVerify(() => field().activeFocus);
            verify(waitForPolish(view.Window.window));
        }

        function test_first_key_and_empty_enter() {
            keyClick(Qt.Key_Return);
            compare(fixture.launched, "");
            keyClick(Qt.Key_F);
            compare(field().text, "f");
        }

        function test_search_enter_agrees_with_selection() {
            field().text = "firefox";
            tryCompare(results(), "count", 2);
            compare(results().currentIndex, 0);
            keyClick(Qt.Key_Down);
            compare(results().currentIndex, 1);
            verify(field().activeFocus);
            keyClick(Qt.Key_Return);
            compare(fixture.launched, "developer");
        }

        function test_down_starts_in_visible_pins() {
            keyClick(Qt.Key_Down);
            tryVerify(() => grid().activeFocus);
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Return);
            compare(fixture.launched, "kitty");
        }

        function test_desktop_panel_has_room_for_both_sections() {
            host.width = 1920;
            host.height = 1080;
            tryVerify(() => panel().width >= 900 && panel().height >= 680);
        }

        function test_seven_pins_fit_per_desktop_row() {
            const entries = Array.from({length: 8}, (_, i) => ({id: "pin-" + i, name: "Pin " + i}));
            fixture.pinnedEntries = entries;
            tryVerify(() => grid().itemAtIndex(7) !== null);
            const first = grid().itemAtIndex(0);
            const seventh = grid().itemAtIndex(6);
            const eighth = grid().itemAtIndex(7);
            compare(seventh.y, first.y, "The seventh pin is still on the first row");
            compare(eighth.x, first.x);
            verify(eighth.y > first.y);
        }

        function test_hover_does_not_add_an_app_background_data() {
            return [{tag: "pinned tile", pinned: true}, {tag: "catalog row", pinned: false}];
        }

        function test_hover_does_not_add_an_app_background(data) {
            const area = data.pinned ? grid() : results();
            tryVerify(() => area.itemAtIndex(0) !== null);
            const cell = area.itemAtIndex(0);
            const pointer = cell.children.find(item => item.containsMouse !== undefined);
            const background = cell.children.find(item => item.color !== undefined);
            mouseMove(view, 8, 8);
            tryCompare(pointer, "containsMouse", false);
            const idle = background.color.toString();
            mouseMove(cell, 16, 16);
            tryCompare(pointer, "containsMouse", true);
            compare(background.color.toString(), idle);
        }

        function test_hover_does_not_add_a_button_background() {
            const button = findChild(view, "launcher-action-power");
            mouseMove(view, 8, 8);
            tryCompare(button, "hovered", false);
            const idle = button.background.color.toString();
            mouseMove(button, button.width / 2, button.height / 2);
            tryCompare(button, "hovered", true);
            compare(button.background.color.toString(), idle);
        }

        function test_home_catalog_is_clickable_below_pins() {
            tryVerify(() => grid().visible && results().visible);
            compare(grid().height, grid().cellHeight);
            tryCompare(results(), "count", 3);
            tryVerify(() => results().itemAtIndex(0) !== null && results().itemAtIndex(1) !== null);
            verify(results().itemAtIndex(0).mapToItem(view, 0, 0).y >= grid().mapToItem(view, 0, grid().height).y);
            mouseClick(results().itemAtIndex(1));
            compare(fixture.launched, "developer");
        }

        function test_wheel_over_pins_scrolls_the_catalog_with_them() {
            fixture.extraEntries = Array.from({length: 30}, (_, i) => ({id: "tool-" + i, name: "Tool " + i}));
            tryCompare(results(), "count", 33);
            verify(waitForRendering(view));
            const tile = grid().mapToItem(view, grid().cellWidth / 2, grid().cellHeight / 2);
            const pinY = grid().mapToItem(view, 0, 0).y;
            const appY = results().itemAtIndex(0).mapToItem(view, 0, 0).y;
            mouseWheel(view, tile.x, tile.y, 0, -120, Qt.NoButton, Qt.NoModifier, 50);
            tryVerify(() => grid().mapToItem(view, 0, 0).y < pinY, 1500, "Wheel input over a pin must move the pin grid");
            tryCompare(results(), "moving", false);
            compare(pinY - grid().mapToItem(view, 0, 0).y, 88, "One wheel notch moves two rows");
            compare(appY - results().itemAtIndex(0).mapToItem(view, 0, 0).y, 88);
        }

        function test_catalog_scroll_carries_pins_offscreen_without_moving_chrome() {
            fixture.extraEntries = Array.from({length: 30}, (_, i) => ({id: "tool-" + i, name: "Tool " + i}));
            tryCompare(results(), "count", 33);
            verify(waitForRendering(view));
            const power = findChild(view, "launcher-action-power");
            const pinY = grid().mapToItem(view, 0, 0).y;
            const searchBottom = field().mapToItem(view, 0, field().height).y;
            const powerY = power.mapToItem(view, 0, 0).y;
            const row = results().itemAtIndex(0).mapToItem(view, 30, 22);
            for (let i = 0; i < 10; i++) mouseWheel(view, row.x, row.y, 0, -120, Qt.NoButton, Qt.NoModifier, 40);
            tryVerify(() => grid().mapToItem(view, 0, grid().height).y <= searchBottom, 1500,
                      "Scrolling through apps must take the pins out of the viewport");
            compare(field().mapToItem(view, 0, field().height).y, searchBottom);
            compare(power.mapToItem(view, 0, 0).y, powerY);
            for (let i = 0; i < 20; i++) mouseWheel(view, row.x, row.y, 0, 120, Qt.NoButton, Qt.NoModifier, 40);
            tryVerify(() => grid().mapToItem(view, 0, 0).y === pinY);
        }

        function test_catalog_alphabet_labels_precede_their_apps() {
            tryVerify(() => findChild(view, "launcher-letter-F")?.visible && findChild(view, "launcher-letter-K")?.visible,
                      1500, "Catalog shows a label for each alphabetical group");
            const f = findChild(view, "launcher-letter-F");
            const k = findChild(view, "launcher-letter-K");
            const y = item => item.mapToItem(view, 0, 0).y;
            verify(y(f) < y(results().itemAtIndex(0)));
            verify(y(results().itemAtIndex(1)) < y(k) && y(k) < y(results().itemAtIndex(2)));
            field().text = "firefox";
            tryVerify(() => !findChild(view, "launcher-letter-F")?.visible, 1500, "Search results do not have catalog labels");
        }

        function test_escape_returns_from_search_to_pins_and_catalog() {
            field().text = "unknown";
            tryCompare(results(), "count", 0);
            verify(!grid().visible);
            keyClick(Qt.Key_Return);
            compare(fixture.launched, "");
            keyClick(Qt.Key_Escape);
            compare(field().text, "");
            verify(grid().visible && results().visible);
            tryCompare(results(), "count", 3);
            keyClick(Qt.Key_Escape);
            compare(fixture.closes, 1);
        }

        function test_arrows_move_between_pins_and_catalog() {
            keyClick(Qt.Key_Down);
            verify(grid().activeFocus);
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Down);
            verify(results().activeFocus);
            compare(results().currentIndex, 0);
            keyClick(Qt.Key_Up);
            verify(grid().activeFocus);
            keyClick(Qt.Key_Return);
            compare(fixture.launched, "kitty");
        }

        function test_down_goes_to_catalog_if_no_apps_are_pinned() {
            fixture.pinnedEntries = [];
            keyClick(Qt.Key_Down);
            verify(results().activeFocus);
            keyClick(Qt.Key_Return);
            compare(fixture.launched, "firefox");
        }

        function test_keyboard_context_menu_returns_focus_to_search() {
            field().text = "firefox";
            tryCompare(results(), "count", 2);
            keyClick(Qt.Key_F10, Qt.ShiftModifier);
            tryVerify(() => menu().visible && menu().activeFocus);
            keyClick(Qt.Key_Escape);
            verify(!menu().visible);
            verify(field().activeFocus);
            compare(fixture.action, "");
        }

        function test_ctrl_l_restores_and_selects_query() {
            field().text = "firefox";
            tryCompare(results(), "count", 2);
            results().forceActiveFocus();
            keyClick(Qt.Key_L, Qt.ControlModifier);
            verify(field().activeFocus);
            compare(field().selectedText, "firefox");
        }

        function test_tab_visits_pins_catalog_and_actions() {
            keyClick(Qt.Key_Tab);
            tryVerify(() => grid().activeFocus);
            keyClick(Qt.Key_Tab);
            tryVerify(() => results().activeFocus);
            keyClick(Qt.Key_Tab);
            const shortcuts = findChild(view, "launcher-shortcuts");
            tryVerify(() => shortcuts.activeFocus);
        }

        function test_catalog_returns_to_the_top_when_reopened() {
            fixture.extraEntries = Array.from({length: 40}, (_, i) => ({id: "tool-" + i, name: "Tool " + i}));
            tryVerify(() => results().visible && results().count === 43);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Tab);
            verify(results().activeFocus);
            for (let i = 0; i < 25; i++) keyClick(Qt.Key_Down);
            verify(!results().atYBeginning);
            view.shown = false;
            view.shown = true;
            tryVerify(() => results().atYBeginning);
            verify(field().activeFocus);
        }

        function test_drag_escape_never_launches_or_reorders() {
            const a = grid().mapToItem(view, grid().cellWidth * 0.5, 32);
            const b = grid().mapToItem(view, grid().cellWidth * 1.5, 34);
            mousePress(view, a.x, a.y, Qt.LeftButton);
            mouseMove(view, b.x, b.y, 12, Qt.LeftButton);
            tryCompare(view, "draggedId", "firefox");
            keyClick(Qt.Key_Escape);
            mouseRelease(view, b.x, b.y, Qt.LeftButton);
            compare(fixture.launched, "");
            compare(fixture.moved, "");
            compare(view.draggedId, "");
        }

        function test_drag_release_changes_order_without_launching() {
            const a = grid().mapToItem(view, grid().cellWidth * 0.5, 32);
            const b = grid().mapToItem(view, grid().cellWidth * 1.5, 34);
            mousePress(view, a.x, a.y, Qt.LeftButton);
            mouseMove(view, b.x, b.y, 12, Qt.LeftButton);
            tryCompare(view, "dropIndex", 1);
            mouseRelease(view, b.x, b.y, Qt.LeftButton);
            compare(fixture.moved, "firefox:1");
            compare(fixture.launched, "");
        }

        function test_power_requires_an_explicit_choice() {
            mouseClick(findChild(view, "launcher-action-power"));
            tryVerify(() => menu().visible && menu().activeFocus);
            compare(fixture.action, "");
            keyClick(Qt.Key_Escape);
            verify(!menu().visible);
            verify(findChild(view, "launcher-action-power").activeFocus);
            compare(fixture.action, "");
        }

        function test_popup_enter_activates_the_focused_command() {
            mouseClick(findChild(view, "launcher-action-power"));
            tryVerify(() => menu().visible && menu().activeFocus);
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            compare(fixture.action, "restart");
            verify(!menu().visible);
        }

        function test_popup_tab_does_not_focus_the_menu_behind_it() {
            mouseClick(findChild(view, "launcher-action-power"));
            tryVerify(() => menu().visible && menu().activeFocus);
            for (let i = 0; i < 4; i++) {
                keyClick(Qt.Key_Tab);
                verify(menu().activeFocus);
            }
            keyClick(Qt.Key_Escape);
            verify(findChild(view, "launcher-action-power").activeFocus);
        }

        function test_compact_size_does_not_change_for_search() {
            host.width = 600;
            host.height = 420;
            tryVerify(() => grid().cellWidth === grid().width);
            verify(grid().height >= grid().cellHeight);
            compare(grid().height % grid().cellHeight, 0, "Compact pins end with a fully visible row");
            verify(results().visible && results().height >= 88, "The compact layout leaves room for catalog rows");
            const oldWidth = panel().width;
            const oldHeight = panel().height;
            verify(oldWidth <= host.width - 32);
            verify(oldHeight <= host.height - 28);
            field().text = "firefox";
            tryCompare(results(), "count", 2);
            compare(panel().width, oldWidth);
            compare(panel().height, oldHeight);
        }
    }
}
