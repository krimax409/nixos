import QtQuick
import QtQuick.Controls

Button {
    id: button

    required property var theme
    property string glyph: ""
    property string hint: ""
    property bool alignStart: false
    property int glyphSize: 20

    implicitWidth: Math.max(44, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: 44
    leftPadding: text.length > 0 ? 10 : 0
    rightPadding: leftPadding
    topPadding: 0
    bottomPadding: 0
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: text || hint

    background: Rectangle {
        radius: 9
        color: button.down ? button.theme.line : button.visualFocus ? button.theme.selection : "transparent"
        border.width: button.visualFocus ? 2 : 0
        border.color: button.theme.accent
    }

    contentItem: Item {
        implicitWidth: labelRow.implicitWidth
        implicitHeight: labelRow.implicitHeight

        Row {
            id: labelRow
            x: button.alignStart ? 0 : Math.round((parent.width - width) / 2)
            anchors.verticalCenter: parent.verticalCenter
            spacing: button.text.length > 0 && button.glyph.length > 0 ? 8 : 0
            opacity: button.enabled ? 1 : 0.55

            LauncherGlyph {
                visible: button.glyph.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: button.glyphSize
                height: width
                name: button.glyph
                color: button.theme.quiet
            }

            Text {
                visible: button.text.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: button.text
                textFormat: Text.PlainText
                color: button.theme.ink
                font.family: "Noto Sans"
                font.pixelSize: 14
                font.weight: Font.Medium
            }
        }
    }

    ToolTip {
        parent: button
        visible: button.hint.length > 0 && button.hovered && !button.down
        text: button.hint
        delay: button.theme.tipWarm ? 0 : 450
        timeout: 2500
        margins: 8
        padding: 8
        x: Math.round((button.width - width) / 2)
        y: -height - 6
        onOpened: button.theme.warmTip()
        onClosed: button.theme.coolTip()

        contentItem: Text {
            text: button.hint
            textFormat: Text.PlainText
            color: button.theme.ink
            font.family: "Noto Sans"
            font.pixelSize: 13
        }
        background: Rectangle {
            radius: 8
            color: button.theme.raised
            border.color: button.theme.line
        }
    }
}
