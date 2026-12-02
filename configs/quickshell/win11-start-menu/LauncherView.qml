pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "LauncherLogic.js" as Logic

FocusScope {
    id: root

    required property var controller
    required property bool shown
    visible: shown
    focus: true

    property string page: "home"
    readonly property string queryKey: Logic.normalize(searchField.text)
    readonly property bool searching: page === "home" && queryKey.length > 0
    readonly property bool browsing: page === "home" && !searching
    readonly property bool compact: width < 768
    readonly property int appRowHeight: 44
    readonly property GridView pins: appList.headerItem?.grid ?? null
    readonly property var appRows: searching ? Logic.search(controller.catalog, queryKey) : controller.catalog
    readonly property var shortcutRows: page === "shortcuts" ? controller.shortcutRows.filter(row =>
        queryKey.split(" ").every(word => row.searchable.includes(word))) : []

    property string popupKind: ""
    property Item popupFocus: null
    property var contextEntry: null
    property rect popupAnchor: Qt.rect(0, 0, 0, 0)
    property string draggedId: ""
    property int dropIndex: -1
    property point dragPoint: Qt.point(0, 0)
    property var draggedApp: null

    function focusSearch(selectText) {
        searchField.forceActiveFocus(Qt.ShortcutFocusReason);
        if (selectText) searchField.selectAll();
    }

    function goTo(pageName) {
        page = pageName;
        searchField.clear();
        focusSearch(false);
        if (pageName === "shortcuts") controller.refreshShortcuts();
    }

    function resetMenu() {
        cancelDrag();
        dismissPopup(false);
        goTo("home");
        if (pins) pins.currentIndex = -1;
        appList.currentIndex = appList.count > 0 ? 0 : -1;
        appList.positionViewAtBeginning();
    }

    onShownChanged: {
        if (shown) resetMenu();
        else {
            cancelDrag();
            dismissPopup(false);
            theme.visibleTips = 0;
            tipCooldown.stop();
        }
    }
    Component.onCompleted: { if (shown) resetMenu(); }

    function handleEscape() {
        if (draggedId) cancelDrag();
        else if (popupKind) dismissPopup(true);
        else if (searchField.text.length > 0) {
            searchField.clear();
            focusSearch(false);
        } else if (page !== "home") goTo("home");
        else controller.hideMenu();
    }

    function commonKey(event) {
        if (event.key === Qt.Key_Escape) handleEscape();
        else if (event.key === Qt.Key_L && (event.modifiers & Qt.ControlModifier)) {
            dismissPopup(false);
            focusSearch(true);
        } else return false;
        event.accepted = true;
        return true;
    }

    Keys.onPressed: event => root.commonKey(event)

    function selectList(index) {
        if (appList.count === 0) return;
        appList.currentIndex = Math.max(0, Math.min(appList.count - 1, index));
        appList.positionViewAtIndex(appList.currentIndex, ListView.Contain);
    }

    function focusCatalog() {
        if (!appList.count) return false;
        if (pins) pins.focus = false;
        selectList(0);
        appList.forceActiveFocus();
        return true;
    }

    function focusPin(index) {
        if (!pins?.visible || !pins.count) return false;
        pins.currentIndex = Math.max(0, Math.min(pins.count - 1, index));
        const row = Math.floor(pins.currentIndex / pins.columns);
        const top = pins.mapToItem(appList.contentItem, 0, row * pins.cellHeight).y;
        appList.cancelFlick();
        if (top < appList.contentY) appList.contentY = top;
        else if (top + pins.cellHeight > appList.contentY + appList.height)
            appList.contentY = top + pins.cellHeight - appList.height;
        pins.forceActiveFocus();
        return true;
    }

    function selectedResult() {
        return page !== "shortcuts" ? appRows[appList.currentIndex]?.entry : null;
    }

    function isContextKey(event) {
        return event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier));
    }

    function isEnter(event) {
        return event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
    }

    function popupAt(kind, anchor, restoreFocus, entry) {
        if (!anchor || !shown) return;
        const point = anchor.mapToItem(root, 0, 0);
        popupAnchor = Qt.rect(point.x, point.y, anchor.width, anchor.height);
        popupFocus = restoreFocus;
        contextEntry = entry;
        popupKind = kind;
        popup.focusFirst();
    }

    function dismissPopup(restoreFocus) {
        if (!popupKind) return;
        const previous = popupFocus;
        popupKind = "";
        contextEntry = null;
        popupFocus = null;
        if (restoreFocus && shown) {
            if (previous && previous.visible) previous.forceActiveFocus(Qt.PopupFocusReason);
            else focusSearch(false);
        }
    }

    function contextActions(entry) {
        if (!entry) return [];
        const list = controller.pinnedEntries;
        const index = list.findIndex(app => app.id === entry.id);
        const actions = [{id: "launch", label: "Открыть"}];
        if (index < 0) actions.push({id: "pin", label: "Закрепить"});
        else {
            actions.push({id: "unpin", label: "Открепить"});
            actions.push({id: "move-left", label: "Переместить влево", enabled: index > 0});
            actions.push({id: "move-right", label: "Переместить вправо", enabled: index + 1 < list.length});
        }
        return actions;
    }

    function chooseAction(action) {
        const isPower = popupKind === "power";
        const entry = contextEntry;
        const restoreGrid = popupFocus === pins;
        dismissPopup(true);
        if (isPower) controller.executeAction(action);
        else if (entry) {
            const index = controller.pinnedEntries.findIndex(app => app.id === entry.id);
            switch (action.id) {
            case "launch": controller.launch(entry); break;
            case "pin":
            case "unpin":
                controller.togglePin(entry.id);
                if (restoreGrid && controller.pinnedEntries.length === 0 && !focusCatalog()) focusSearch(false);
                break;
            case "move-left": movePin(entry.id, index - 1, restoreGrid); break;
            case "move-right": movePin(entry.id, index + 1, restoreGrid); break;
            }
        }
    }

    function movePin(id, index, restoreGrid) {
        if (index < 0 || index >= controller.pinnedEntries.length) return;
        controller.movePinned(id, index);
        if (restoreGrid) focusPin(index);
    }

    function updateDrag(entry, point) {
        draggedId = entry.id;
        draggedApp = entry;
        dragPoint = point;
        const p = pins.mapFromItem(root, point.x, point.y);
        if (!appList.contains(appList.mapFromItem(root, point.x, point.y)) || !pins.contains(p)) dropIndex = -1;
        else dropIndex = pins.indexAt(p.x + pins.contentX, p.y + pins.contentY);
    }

    function cancelDrag() {
        draggedId = "";
        draggedApp = null;
        dropIndex = -1;
    }

    function finishDrag(id) {
        if (draggedId !== id) return;
        const target = dropIndex;
        cancelDrag();
        movePin(id, target, false);
    }

    function actionLabel(action) {
        switch (action.id) {
        case "files": return "Файлы";
        case "settings": return "Настройки";
        case "power": return "Питание";
        default: return action.label || action.id;
        }
    }

    QtObject {
        id: theme
        readonly property color surface: "#202024"
        readonly property color inset: "#18181b"
        readonly property color raised: "#28282d"
        readonly property color selection: "#303036"
        readonly property color line: "#3f3f46"
        readonly property color edge: "#50505a"
        readonly property color fieldLine: "#6f6f7a"
        readonly property color ink: "#f4f4f5"
        readonly property color quiet: "#b2b2bb"
        readonly property color accent: "#a5c4db"
        property int visibleTips: 0
        readonly property bool tipWarm: visibleTips > 0 || tipCooldown.running

        function warmTip() { visibleTips++; tipCooldown.stop(); }
        function coolTip() { visibleTips = Math.max(0, visibleTips - 1); tipCooldown.restart(); }
    }

    Timer { id: tipCooldown; interval: 340 }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.controller.hideMenu()
    }

    RectangularShadow {
        anchors.fill: card
        radius: 20
        blur: 24
        offset: Qt.vector2d(0, 10)
        color: "#8018181b"
    }

    Rectangle {
        id: card
        objectName: "launcher-card"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        width: Math.max(0, Math.min(920, parent.width - 32))
        height: Math.max(0, Math.min(720, parent.height - 28))
        radius: 20
        color: theme.surface
        border.color: theme.line
        Accessible.role: Accessible.Pane
        Accessible.name: "Меню приложений"

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1
            width: parent.width - 36
            height: 1
            radius: 0.5
            color: theme.edge
        }

        Timer { id: wheelFeedback; interval: 200 }

        MouseArea {
            x: contentLayout.x + appList.x
            y: contentLayout.y + appList.y
            width: appList.width
            height: appList.height
            z: 1
            enabled: appList.enabled
            acceptedButtons: Qt.NoButton
            scrollGestureEnabled: false
            onWheel: event => {
                if (!event.angleDelta.y) {
                    event.accepted = false;
                    return;
                }
                const first = appList.originY;
                const last = first + Math.max(0, appList.contentHeight - appList.height);
                const next = appList.contentY - (event.angleDelta.y / 120) * 2 * root.appRowHeight;
                appList.contentY = Math.max(first, Math.min(last, next));
                wheelFeedback.restart();
            }
        }

        ColumnLayout {
            id: contentLayout
            enabled: !root.popupKind
            anchors.fill: parent
            anchors.margins: root.compact ? 16 : 24
            anchors.bottomMargin: root.compact ? 12 : 14
            spacing: 6

            TextField {
                id: searchField
                objectName: "launcher-search"
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                focus: true
                selectByMouse: true
                leftPadding: 45
                rightPadding: 54
                placeholderText: root.page === "shortcuts" ? "Действие или сочетание" : "Поиск приложений"
                placeholderTextColor: theme.quiet
                color: theme.ink
                selectionColor: theme.accent
                selectedTextColor: theme.inset
                font.family: "Noto Sans"
                font.pixelSize: 14
                Accessible.name: placeholderText
                background: Rectangle {
                    radius: 10
                    color: theme.inset
                    border.width: searchField.activeFocus ? 2 : 1
                    border.color: searchField.activeFocus ? theme.accent : theme.fieldLine
                }
                cursorDelegate: Rectangle { width: 2; color: theme.accent }

                LauncherGlyph {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    name: "search"
                    color: theme.quiet
                }

                Rectangle {
                    visible: searchField.text.length === 0 && searchField.width > 240
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 23
                    radius: 5
                    color: theme.raised
                    border.color: theme.line
                    Text {
                        anchors.centerIn: parent
                        text: "Ctrl+L"
                        color: theme.quiet
                        font.family: "Noto Sans Mono"
                        font.pixelSize: 11
                    }
                }

                LauncherButton {
                    objectName: "launcher-clear"
                    visible: searchField.text.length > 0
                    anchors.right: parent.right
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    theme: theme
                    glyph: "clear"
                    glyphSize: 17
                    hint: "Очистить поиск"
                    onClicked: {
                        searchField.clear();
                        root.focusSearch(false);
                    }
                }

                Keys.onTabPressed: event => {
                    event.accepted = root.focusPin(root.pins?.currentIndex ?? 0);
                }

                Keys.onPressed: event => {
                    if (searchField.inputMethodComposing) return;
                    if (root.commonKey(event)) return;
                    if (root.isEnter(event)) {
                        const app = root.searching ? root.selectedResult() : null;
                        if (app) root.controller.launch(app);
                    } else if (root.isContextKey(event) && root.searching) {
                        root.popupAt("context", appList.currentItem, searchField, root.selectedResult());
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                        const direction = event.key === Qt.Key_Down ? 1 : -1;
                        if (root.searching || root.page === "shortcuts") root.selectList(appList.currentIndex + direction);
                        else if (direction > 0 && !root.focusPin(0)) root.focusCatalog();
                    } else return;
                    event.accepted = true;
                }
            }

            RowLayout {
                visible: !root.browsing
                Layout.fillWidth: true
                Layout.topMargin: 6
                Layout.preferredHeight: 44

                Text {
                    Layout.fillWidth: true
                    text: root.searching ? "Результаты поиска" : "Горячие клавиши"
                    color: theme.ink
                    font.family: "Noto Sans"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                LauncherButton {
                    visible: root.page === "shortcuts"
                    theme: theme
                    text: "Назад"
                    glyph: "back"
                    glyphSize: 16
                    onClicked: root.goTo("home")
                }
            }

            Text {
                visible: root.controller.stateError.length > 0
                Layout.fillWidth: true
                text: root.controller.stateError
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: theme.quiet
                font.family: "Noto Sans"
                font.pixelSize: 14
            }

            ListView {
                id: appList
                objectName: "launcher-app-list"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                readonly property real rowWidth: Math.max(0, width - 12)
                model: root.page === "shortcuts" ? root.shortcutRows : root.appRows
                activeFocusOnTab: visible && count > 0
                boundsBehavior: Flickable.StopAtBounds
                acceptedButtons: Qt.NoButton
                keyNavigationEnabled: false
                clip: true
                reuseItems: true
                highlightMoveDuration: 0
                highlightResizeDuration: 0
                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    active: wheelFeedback.running || appList.moving || hovered || pressed
                }
                onModelChanged: {
                    currentIndex = count > 0 ? 0 : -1;
                    positionViewAtBeginning();
                }
                onCountChanged: { if (currentIndex < 0 && count > 0) currentIndex = 0; }

                header: Column {
                    property alias grid: pinGrid
                    visible: root.browsing
                    width: appList.rowWidth
                    height: root.browsing ? implicitHeight : 0
                    topPadding: 11
                    bottomPadding: 2
                    spacing: 8

                    Text {
                        visible: pinGrid.count > 0 || appList.count > 0
                        text: "Закреплённое"
                        leftPadding: 4
                        color: theme.ink
                        font.family: "Noto Sans"
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        Accessible.role: Accessible.Heading
                        Accessible.name: text
                    }

                    GridView {
                        id: pinGrid
                        objectName: "launcher-pins"
                        readonly property int columns: root.compact ? 1 : 7
                        readonly property int lastRowStart: count > 0 ? Math.floor((count - 1) / columns) * columns : 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: count > 0
                        width: Math.floor(parent.width / columns) * columns
                        height: Math.ceil(count / columns) * cellHeight
                        cellWidth: width / columns
                        cellHeight: root.compact ? root.appRowHeight : 80
                        model: root.controller.pinnedEntries
                        currentIndex: -1
                        interactive: false
                        keyNavigationEnabled: false
                        Keys.onTabPressed: event => { event.accepted = root.focusCatalog(); }
                        Keys.onBacktabPressed: root.focusSearch(false)

                        delegate: AppCell {
                            required property var modelData
                            required property int index
                            width: pinGrid.cellWidth
                            height: pinGrid.cellHeight
                            entry: modelData
                            rowIndex: index
                            owner: pinGrid
                            canDrag: true
                            tile: !root.compact
                            keyboardFocus: pinGrid.activeFocus && pinGrid.currentIndex === index
                            isDropTarget: root.dropIndex === index && root.draggedId !== modelData.id
                        }

                        Keys.onPressed: event => {
                            if (root.commonKey(event)) return;
                            const entry = root.controller.pinnedEntries[currentIndex];
                            if (!entry) return;
                            const horizontal = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0;
                            if (root.isEnter(event) || event.key === Qt.Key_Space) root.controller.launch(entry);
                            else if (root.isContextKey(event)) root.popupAt("context", currentItem, pinGrid, entry);
                            else if (horizontal && (event.modifiers & Qt.ControlModifier)) {
                                root.movePin(entry.id, currentIndex + horizontal, true);
                            } else if (horizontal) {
                                root.focusPin(currentIndex + horizontal);
                            } else if (event.key === Qt.Key_Up) {
                                if (currentIndex < columns) root.focusSearch(false);
                                else root.focusPin(currentIndex - columns);
                            } else if (event.key === Qt.Key_Down) {
                                if (currentIndex >= lastRowStart) root.focusCatalog();
                                else root.focusPin(currentIndex + columns);
                            } else return;
                            event.accepted = true;
                        }
                    }

                    Text {
                        visible: pinGrid.count === 0 && appList.count > 0
                        width: parent.width
                        leftPadding: 4
                        text: "Нет закреплённых. Выберите «Закрепить» в меню приложения."
                        color: theme.quiet
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    Item {
                        width: parent.width
                        height: pinGrid.count > 0 || appList.count > 0 ? 39 : 23

                        Rectangle {
                            visible: pinGrid.count > 0 || appList.count > 0
                            width: parent.width
                            height: 1
                            color: theme.line
                        }

                        Text {
                            anchors.bottom: parent.bottom
                            leftPadding: 4
                            text: "Все приложения"
                            color: theme.ink
                            font.family: "Noto Sans"
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            Accessible.role: Accessible.Heading
                            Accessible.name: text
                        }
                    }
                }

                section.property: root.browsing ? "nameKey" : ""
                section.criteria: ViewSection.FirstCharacter
                section.delegate: Text {
                    required property string section
                    objectName: "launcher-letter-" + text
                    width: appList.rowWidth
                    height: 26
                    leftPadding: 12
                    verticalAlignment: Text.AlignVCenter
                    text: section.toUpperCase()
                    color: theme.quiet
                    font.family: "Noto Sans"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    Accessible.role: Accessible.Heading
                    Accessible.name: text
                }

                delegate: AppCell {
                    required property var modelData
                    required property int index
                    width: appList.rowWidth
                    height: root.appRowHeight
                    rowIndex: index
                    owner: appList
                    entry: modelData.entry || null
                    name: modelData.name || modelData.label || ""
                    chord: modelData.chord || ""
                    selected: root.searching && appList.currentIndex === index
                    keyboardFocus: appList.activeFocus && !root.pins?.activeFocus && appList.currentIndex === index
                }

                Keys.onBacktabPressed: event => {
                    event.accepted = root.focusPin(root.pins?.currentIndex ?? 0);
                }

                Keys.onPressed: event => {
                    if (root.commonKey(event)) return;
                    if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                        if (!root.searching && currentIndex === 0 && event.key === Qt.Key_Up) {
                            if (!root.pins || !root.focusPin(Math.max(root.pins.lastRowStart, root.pins.currentIndex))) root.focusSearch(false);
                        } else root.selectList(currentIndex + (event.key === Qt.Key_Down ? 1 : -1));
                    } else if (root.isContextKey(event) && root.selectedResult()) {
                        root.popupAt("context", currentItem, appList, root.selectedResult());
                    } else if ((root.isEnter(event) || event.key === Qt.Key_Space) && root.selectedResult()) {
                        root.controller.launch(root.selectedResult());
                    } else return;
                    event.accepted = true;
                }

                footer: Column {
                    visible: appList.count === 0
                    width: appList.rowWidth
                    height: visible ? implicitHeight : 0
                    topPadding: 12
                    spacing: 6

                    Text {
                        width: parent.width
                        text: root.browsing ? "Нет доступных приложений" : root.page === "shortcuts" && root.controller.shortcutsLoading ?
                              "Загружаю сочетания…" : root.page === "shortcuts" && !root.queryKey ? "Сочетания недоступны" : "Ничего не найдено"
                        color: theme.ink
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                    }
                    Text {
                        width: Math.min(parent.width, 385)
                        visible: root.queryKey.length > 0
                        text: "Проверьте название или очистите запрос."
                        color: theme.quiet
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.line }

            GridLayout {
                Layout.fillWidth: true
                columns: width < 346 ? 1 : 2
                rowSpacing: 2
                columnSpacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 17
                        color: theme.raised
                        border.color: theme.line
                        Text {
                            anchors.centerIn: parent
                            text: root.controller.profileGlyph
                            textFormat: Text.PlainText
                            color: theme.ink
                            font.family: "Noto Sans"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.controller.profileName
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: theme.ink
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 4

                    LauncherButton {
                        objectName: "launcher-shortcuts"
                        visible: root.controller.isHyprland
                        theme: theme
                        glyph: "shortcuts"
                        hint: "Горячие клавиши"
                        onClicked: root.goTo(root.page === "shortcuts" ? "home" : "shortcuts")
                    }

                    Repeater {
                        model: root.controller.quickActions
                        LauncherButton {
                            id: quickButton
                            required property var modelData
                            objectName: "launcher-action-" + modelData.id
                            theme: theme
                            glyph: modelData.id
                            hint: root.actionLabel(modelData)
                            onClicked: {
                                if (modelData.id === "power") {
                                    root.popupAt("power", quickButton, quickButton, null);
                                    root.controller.refreshBrightness();
                                } else root.controller.executeAction(modelData);
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.popupKind.length > 0
        z: 10

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                const point = mapToItem(card, mouse.x, mouse.y);
                if (card.contains(point)) root.dismissPopup(true);
                else root.controller.hideMenu();
            }
        }

        LauncherPopup {
            id: popup
            objectName: "launcher-popup"
            theme: theme
            anchorRect: root.popupAnchor
            heading: root.popupKind === "power" ? "Питание" : ""
            actions: root.popupKind === "power" ? root.controller.powerActions : root.contextActions(root.contextEntry)
            monitors: root.popupKind === "power" ? root.controller.brightnessMonitors : []
            onChosen: action => root.chooseAction(action)
            onBrightnessMoved: (output, value) => root.controller.setBrightness(output, value)
        }
    }

    Rectangle {
        width: 52
        height: 52
        x: Math.min(root.width - width, Math.max(0, root.dragPoint.x - width / 2))
        y: Math.min(root.height - height, Math.max(0, root.dragPoint.y - height / 2))
        visible: root.draggedId.length > 0
        z: 9
        radius: 12
        color: theme.raised
        border.color: theme.accent
        Image {
            anchors.centerIn: parent
            width: 34
            height: 34
            fillMode: Image.PreserveAspectFit
            source: root.draggedApp ? root.controller.iconSource(root.draggedApp) : ""
        }
    }

    component AppCell: Item {
        id: cell

        required property var entry
        required property int rowIndex
        required property Item owner
        property string name: entry?.name || ""
        property string chord: ""
        property bool tile: false
        property bool canDrag: false
        property bool keyboardFocus: false
        property bool selected: false
        property bool isDropTarget: false
        readonly property bool dragged: canDrag && entry && root.draggedId === entry.id

        opacity: dragged ? 0.32 : 1
        Accessible.name: name + (chord ? " · " + chord : "")
        Accessible.role: entry ? Accessible.Button : Accessible.ListItem
        Accessible.focusable: !!entry
        Accessible.focused: keyboardFocus
        Accessible.onPressAction: { if (entry) root.controller.launch(entry); }

        Rectangle {
            anchors.fill: parent
            anchors.margins: cell.tile ? 3 : 1
            radius: 10
            color: pointer.pressed && !cell.dragged ? theme.line : cell.keyboardFocus || cell.selected ? theme.selection : "transparent"
            border.width: cell.keyboardFocus || cell.isDropTarget ? 2 : 0
            border.color: theme.accent
        }

        Rectangle {
            visible: cell.selected
            x: 3
            anchors.verticalCenter: parent.verticalCenter
            width: 2
            height: 18
            radius: 1
            color: theme.accent
        }

        Image {
            id: appIcon
            visible: !!cell.entry
            width: cell.tile ? 36 : 24
            height: width
            x: cell.tile ? Math.round((cell.width - width) / 2) : 12
            y: cell.tile ? 7 : Math.round((cell.height - height) / 2)
            source: cell.entry ? root.controller.iconSource(cell.entry) : ""
            fillMode: Image.PreserveAspectFit
        }

        Text {
            id: appLabel
            x: cell.tile ? 6 : cell.entry ? 47 : 12
            y: cell.tile ? 49 : Math.round((cell.height - height) / 2)
            width: Math.max(0, cell.width - x - (cell.tile ? 6 : keyBadge.visible ? keyBadge.width + 22 : 12))
            text: cell.name
            textFormat: Text.PlainText
            horizontalAlignment: cell.tile ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: cell.tile ? Text.Wrap : Text.NoWrap
            maximumLineCount: cell.tile ? 2 : 1
            elide: Text.ElideRight
            lineHeightMode: Text.FixedHeight
            lineHeight: 15
            font.family: "Noto Sans"
            font.pixelSize: 14
            color: theme.ink
        }

        Rectangle {
            id: keyBadge
            visible: cell.selected || cell.chord.length > 0
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: keyLabel.implicitWidth + 12
            height: 22
            radius: 5
            color: theme.raised
            border.color: theme.line
            Text {
                id: keyLabel
                anchors.centerIn: parent
                text: cell.chord || "Enter"
                textFormat: Text.PlainText
                color: theme.quiet
                font.family: "Noto Sans Mono"
                font.pixelSize: 12
            }
        }

        ToolTip.visible: pointer.containsMouse && appLabel.truncated && !root.draggedId
        ToolTip.text: appLabel.text
        ToolTip.delay: 450

        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: cell.entry !== null
            enabled: cell.entry !== null
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: cell.canDrag
            property point start: Qt.point(0, 0)
            property bool draggedThisPress: false

            onPressed: mouse => {
                start = Qt.point(mouse.x, mouse.y);
                draggedThisPress = false;
            }
            onPositionChanged: mouse => {
                if (!cell.canDrag || !(mouse.buttons & Qt.LeftButton)) return;
                if (!draggedThisPress) {
                    if (Math.hypot(mouse.x - start.x, mouse.y - start.y) < 9) return;
                    draggedThisPress = true;
                } else if (root.draggedId !== cell.entry.id) return;
                root.updateDrag(cell.entry, mapToItem(root, mouse.x, mouse.y));
            }
            onReleased: { if (draggedThisPress) root.finishDrag(cell.entry.id); }
            onCanceled: { if (root.draggedId === cell.entry.id) root.cancelDrag(); }
            onClicked: mouse => {
                if (draggedThisPress) return;
                if (mouse.button === Qt.RightButton) root.popupAt("context", cell, searchField.activeFocus ? searchField : cell.owner, cell.entry);
                else root.controller.launch(cell.entry);
            }
        }
    }
}
