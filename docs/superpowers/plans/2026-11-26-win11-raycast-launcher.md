# Win11 × Raycast Launcher Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the `Super+D` interface with a compact Windows 11-style Start menu and keyboard-first local application search.

**Architecture:** Keep the resident Quickshell process and IPC. A pure JS module holds catalog and pin-order operations, the shell owns persistent state and system actions, and one view renders the active screen with explicit Home, Catalog and Shortcuts states. Test the complete replacement from an ignored local copy before publishing to the config symlink's source.

**Tech Stack:** Quickshell 0.3.1, Qt Quick / Qt 6, Niri, Hyprland, desktop entries, JSON, Bash, Node's built-in test runner.

**Spec:** `docs/superpowers/specs/2026-11-26-win11-raycast-launcher-design.md`; visual rules and tokens: `DESIGN.md`.

## Global Constraints

- Preserve `win11-start-menu` config, `start-menu` IPC `toggle`, `show`, `hide`, `brightness`, compositor bindings and Noctalia fallback.
- Preserve `defaults.json` and `$XDG_STATE_HOME/win11-start-menu/state.json` version `2` (`pinned` and `recent`). Do not rewrite user state on open or on startup.
- Base size `680 × 440` logical px; gap `12 px` above the bar; controls at least `44 × 44 px`. Matte graphite `#202024`, single accent `#A5C4DB`.
- `Super+D`, typing, keyboard focus and selection are instant. Do not add recommendations, a new service, or search beyond desktop applications.
- Develop in `.direnv/sd26/launcher`, not the live `configs/quickshell/win11-start-menu` directory. Keep unrelated changes and Git's index intact. No system rebuild or git commit needed.

## Task 1: Ranked catalog and pin state

**Files:** create `configs/quickshell/win11-start-menu/LauncherLogic.js` and `tests/win11-start-menu.test.cjs`; update `tests/win11-start-menu.bash` once the view is integrated.

**Interfaces:** `indexApplications(entries) → row[]` sorted by name, each row has `{ entry, id, name, nameKey, nameWords, metadata }`; `search(rows, text) → row[]`; `normalize(text) → string`; `decodeState(text, defaultPins) → { pinned, recent }`; `reorderPins(pins, visibleIds, fromId, toIndex) → string[]`; `recordRecent(recent, id) → string[]`.

- [ ] Write Node assertions against the actual QML-importable JS using `vm.runInContext` (not a copy of its logic). Cover `Firefox` exact/prefix vs an earlier name matching only in keywords, `ашкуащч`, empty input, deterministic ties, hidden apps and diacritical input. Preserve filtered-out IDs and order when dragging: `reorderPins(['a', 'offline', 'b'], ['a', 'b'], 'a', 1)` returns `['b', 'offline', 'a']`. Check decoding version 2 and invalid data, and most-recent uniqueness and cap.
- [ ] Run `LAUNCHER_SOURCE="$PWD/.direnv/sd26/launcher" node --test tests/win11-start-menu.test.cjs`; confirm red before writing the module.
- [ ] Implement the pure functions. Search compares scores in source-query order before layout correction:

  ```js
  const literal = matchScore(row, needle);
  const corrected = literal < 0 && alternate ? matchScore(row, alternate) : -1;
  const score = literal >= 0 ? literal : corrected >= 0 ? 4 + corrected : -1;
  ```

  Sort by score then by the already sorted catalog position. Reorder only slots occupied by visible IDs. Use `JSON.parse` and require a version-2 array, retaining default pins on invalid input.
- [ ] Rerun the Node tests against the candidate and inspect all assertions.

## Task 2: Render and navigate the new menu

**Files:** create `LauncherView.qml`, `LauncherButton.qml`, `LauncherGlyph.qml`, and `LauncherPopup.qml` in `configs/quickshell/win11-start-menu/` (write to the candidate first).

**Interfaces:** `LauncherView` takes `controller` and `shown`. It reads `controller.catalog`, `pinnedEntries`, `quickActions`, `powerActions`, `profileName`, `profileGlyph`, `isHyprland`, `shortcutRows`, `shortcutsLoading`, `brightnessMonitors`, and `stateError`. It calls `launch(entry)`, `togglePin(id)`, `movePinned(id, toIndex)`, `executeAction(action)`, `refreshBrightness()`, `setBrightness(output,value)`, `refreshShortcuts()`, and `hideMenu()`.

- [ ] Prepare a small fixture with a pinned app, long labels, a hidden entry and two overlapping search terms. Its desktop actions only append to a marker file. Use it at Task 4 to exercise text input, no-result `Enter`, `↓` from the empty input and view return with `Esc`.
- [ ] Draw an opaque `Rectangle` with `radius: 20`, a 1 px structural border, a subtle top edge, and a bounded `RectangularShadow`. Keep the `TextField` and footer fixed; swap a `GridView` and scrolling `ListView` within one body. Use a 5-column grid with 36 px application icons, or one column below 768 logical px. Use 44 px list rows and hit areas. Make action icons local vector paths in `LauncherGlyph` and retain native icon-theme lookup for apps.
- [ ] Implement `page: "home" | "catalog" | "shortcuts"` and derive app search from `normalize(searchField.text)`, not a second mutable screen flag. Choose result index `0` on a new query, retain text input focus when arrows navigate results, and make `Enter` dispatch the exact visible selection. `Ctrl+L` selects the query; `Esc` first cancels drag/menus, then clears, then goes back, then closes.
- [ ] Implement access to all footer actions from Tab, vector icons with accessible names, context menu via right-click and `Shift+F10`, and pointer drag with only an insertion indication until a valid drop. On cancel leave the model and state file untouched. Open popovers beside their trigger and restore its focus when closing. Without a system reduced-motion setting, use instant visual states and no spatial effect.
- [ ] Exercise the Home, Catalog, Search, no results, context and power surfaces with the isolated fixture in Tasks 3–4; do not interpret a successful QML parse as interaction verification.

## Task 3: Connect IPC, outputs and system integrations

**Files:** replace `shell.qml`, create `LauncherOutputs.qml` and `LauncherSystem.qml` in `configs/quickshell/win11-start-menu/`; update the specific Win11-menu section of `README.md`.

**Interfaces:** `LauncherOutputs` exposes `focusedName` and screen selection. `LauncherSystem` reads the existing command arrays and exposes actions and capability models. `shell.qml` implements the Task 2 controller; `LauncherLogic.js` returns the same entries passed into `launch(entry)`.

- [ ] Keep `IpcHandler { target: "start-menu" }` and the four existing method signatures: `toggle(): void`, `show(): void`, `hide(): void`, `brightness(): void`. Select a single output before making its panel visible. Use `Hyprland.focusedMonitor` on Hyprland and the focused workspace cache from `niri msg --json event-stream` on Niri. If needed choose the last attached or first attached screen; close when the selected screen disappears, don't relocate the open view.
- [ ] Set `exclusionMode: ExclusionMode.Normal` and `exclusiveZone: 0` for the overlay, so the compositor provides the usable rect without reserving more space. Give only the visible panel `WlrKeyboardFocus.Exclusive`; release it immediately on close. Prefer proving bar geometry with a test layer reserving 40 px to hardcoding a host-specific bar height.
- [ ] Initialize from `defaults.json` and optional XDG state without writing. Update atomically on launch, pin/unpin or completed reorder; surface a write failure inline, leave the original intact. Keep `DesktopEntry.execute()` and retain configured commands as arrays. Retain Hyprland shortcut inspection and the brightness/power facilities; hide Niri-only monitor power-off on Hyprland.
- [ ] Replace the old source-structure/size greps in the test with checks for external compatibility (version, default actions, IPC target and methods, both bindings) and run the semantic Node suite from it. Update README's old inline catalog and keyboard description after the behavior is fixed.

## Task 4: Verify the production config, then publish

**Consumes:** candidate QML, defaults, and the fixture from Task 2. **Produces:** tested production files at the existing symlink destination and visual evidence from scratch sessions.

- [ ] Run Quickshell with `-p` and a private `XDG_RUNTIME_DIR`, `XDG_STATE_HOME`, `XDG_DATA_HOME` and test data directory on a private Niri display and a nested Hyprland display. Never set `--session` on test Niri. In each use `qs ipc -p "$candidate" show` and `qs ipc -p "$candidate" call start-menu show`, then send actual Wayland key events to the scratch socket. Verify the test desktop entry leaves a launch marker, state format stays intact, and no real system command executes.
- [ ] Exercise `Super+D` with the real IPC command wired into each private compositor, `↓`, `Enter`, `Esc`, `Ctrl+L`, mouse click outside and context menu. Check a second output when the nested compositor supports it. Capture and inspect PNGs of at least Home and Search; test at 1366×768, a wider size and narrow/fractional geometry. Inspect Quickshell's logs for binding and QML diagnostics.
- [ ] Run `bash tests/win11-start-menu.bash` on the delivery paths. Publish only verified launcher files (write dependencies first and replace `shell.qml` last), then check the delivered command contract and the status of the existing service without rebooting or sending keystrokes to the user's session.
- [ ] Verify with `git diff --check` and `git status --short`. Keep only useful preview artifacts; remove transient logs, private sessions and fixture state. Report what was actually exercised, relevant preview paths and any host/session checks that could not run.

## Verification results

- Delivered checkout: `bash tests/win11-start-menu.bash` with Qt 6 `QMLTESTRUNNER` — 10 search/state cases and 13 UI cases passed. Cover exact name ranking, RU/EN, unavailable IDs, initial focus, selected-result launch, `Esc`, `Ctrl+L`, popup focus/activation, and reorder/cancel.
- Niri 26.04: opened through the compositor's `Super+D` binding, exercised real Quickshell IPC, launched fixture desktop entries by search and keyboard selection, and checked persisted version-2 state. Tested outside click, no-result `Enter`, RU/EN input, a reserved 40 px bottom bar, 1920×1080 and a 600-pixel logical viewport at scale 150%. Verified the rendered menu stays `#202024` on both light and dark desktop backgrounds.
- Hyprland 0.56.2: exercised the real `start-menu` IPC and search/selection/launch/state in a private session at 1366×768. With two outputs, the launcher opened on the focused second output, remained absent on the first, and launched the next fixture application there. Confirmed the existing `Super+D` and `Super+Shift+D` bindings are registered in the running session; the private Hyprland flow entered via IPC instead of a synthetic global shortcut.
- Reloaded only `quickshell.service` on the PC. Its new process loaded the production config and registered the overlay and all four IPC functions. The real state file's checksum was unchanged.
- Both Niri configs validated, Hyprland config verification passed, and the Home Manager launcher selection evaluated for `desktop`, `laptop`, and `pc`. Repository-wide `nix flake check --no-build --no-write-lock-file` is blocked by the unrelated untracked `modules/home/dsh-bootstrap.sh`; the Git index was not changed.
- Local visual references: `.direnv/launcher-preview/home.png`, `search.png`, `compact-150.png`, `empty.png`, and `power.png`.
