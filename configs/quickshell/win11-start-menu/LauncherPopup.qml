import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

FocusScope {
    id: popup

    required property var theme
    property string heading: ""
    property var actions: []
    property var monitors: []
    property rect anchorRect: Qt.rect(0, 0, 0, 0)
    signal chosen(var action)
    signal brightnessMoved(string output, int value)

    width: Math.min(274, parent.width - 16)
    height: Math.min(parent.height - 16, rows.implicitHeight + 12)
    x: Math.max(8, Math.min(parent.width - width - 8, anchorRect.x + anchorRect.width - width))
    y: anchorRect.y >= height + 8 ? anchorRect.y - height - 8
                                  : Math.max(8, Math.min(parent.height - height - 8, anchorRect.y + anchorRect.height + 8))
    Accessible.role: Accessible.PopupMenu
    Accessible.name: heading || "Действия с приложением"

    function focusRow(index, direction) {
        for (let i = index; i >= 0 && i < actionRows.count; i += direction) {
            const item = actionRows.itemAt(i);
            if (!item || !item.enabled) continue;
            item.forceActiveFocus(Qt.TabFocusReason);
            const top = item.y;
            scroll.contentY = Math.max(0, Math.min(top, Math.max(top + item.height - scroll.height, scroll.contentY)));
            return;
        }
    }

    function focusFirst() {
        scroll.contentY = 0;
        forceActiveFocus(Qt.TabFocusReason);
        const safe = heading.length > 0 ? actions.findIndex(action => action.id === "lock" && action.enabled !== false) : 0;
        if (safe >= 0) focusRow(safe, 1);
    }

    RectangularShadow {
        anchors.fill: parent
        radius: 12
        blur: 20
        offset: Qt.vector2d(0, 6)
        color: "#a018181b"
    }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: popup.theme.raised
        border.color: popup.theme.line
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

    Flickable {
        id: scroll
        anchors.fill: parent
        anchors.margins: 6
        contentWidth: width
        contentHeight: rows.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
            id: rows
            width: scroll.width
            spacing: 2

            Text {
                visible: popup.heading.length > 0
                width: parent.width
                height: 32
                leftPadding: 10
                verticalAlignment: Text.AlignVCenter
                text: popup.heading
                color: popup.theme.quiet
                font.family: "Noto Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Repeater {
                id: actionRows
                model: popup.actions

                LauncherButton {
                    required property var modelData
                    required property int index
                    width: rows.width
                    height: 44
                    theme: popup.theme
                    alignStart: true
                    glyphSize: 18
                    glyph: modelData.id
                    text: modelData.label
                    enabled: modelData.enabled !== false
                    onClicked: popup.chosen(modelData)
                    Keys.onUpPressed: popup.focusRow(index - 1, -1)
                    Keys.onDownPressed: popup.focusRow(index + 1, 1)
                }
            }

            Rectangle {
                visible: popup.monitors.length > 0
                width: parent.width
                height: 1
                color: popup.theme.line
            }

            Repeater {
                model: popup.monitors

                ColumnLayout {
                    id: brightness
                    required property var modelData
                    width: rows.width
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 7
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Text {
                            Layout.fillWidth: true
                            text: "Яркость · " + brightness.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: popup.theme.quiet
                            font.family: "Noto Sans"
                            font.pixelSize: 13
                        }
                        Text {
                            text: Math.round(slider.value * 100 / slider.to) + "%"
                            color: popup.theme.ink
                            font.family: "Noto Sans Mono"
                            font.pixelSize: 12
                        }
                    }

                    Slider {
                        id: slider
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        from: 0
                        to: brightness.modelData.max
                        value: brightness.modelData.value
                        stepSize: 1
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: "Яркость · " + brightness.modelData.name
                        onMoved: popup.brightnessMoved(brightness.modelData.name, Math.round(value))

                        background: Rectangle {
                            x: slider.leftPadding
                            y: Math.round((slider.height - height) / 2)
                            width: slider.availableWidth
                            height: 4
                            radius: 2
                            color: popup.theme.fieldLine
                            Rectangle {
                                width: parent.width * slider.visualPosition
                                height: parent.height
                                radius: 2
                                color: popup.theme.quiet
                            }
                        }
                        handle: Rectangle {
                            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                            y: Math.round((slider.height - height) / 2)
                            width: 14
                            height: 14
                            radius: 7
                            color: popup.theme.ink
                            border.width: slider.visualFocus ? 2 : 0
                            border.color: popup.theme.accent
                        }
                    }
                }
            }
        }
    }
}
