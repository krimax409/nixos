import QtQuick
import QtQuick.Shapes

Item {
    id: glyph

    property string name: ""
    property color color: "#f4f4f5"
    implicitWidth: 20
    implicitHeight: 20

    function outline(name) {
        switch (name) {
        case "search": return "M 21 21 L 16.65 16.65 M 19 11 A 8 8 0 1 1 3 11 A 8 8 0 1 1 19 11";
        case "clear": return "M 6 6 L 18 18 M 18 6 L 6 18";
        case "back": return "M 19 12 H 5 M 12 5 L 5 12 L 12 19";
        case "files": return "M 3 7 A 2 2 0 0 1 5 5 H 9 L 11 7 H 19 A 2 2 0 0 1 21 9 V 17 A 2 2 0 0 1 19 19 H 5 A 2 2 0 0 1 3 17 Z";
        case "settings": return "M 4 6 H 9 M 13 6 H 20 M 4 12 H 14 M 18 12 H 20 M 4 18 H 6 M 10 18 H 20 M 9 6 A 2 2 0 1 1 13 6 A 2 2 0 1 1 9 6 M 14 12 A 2 2 0 1 1 18 12 A 2 2 0 1 1 14 12 M 6 18 A 2 2 0 1 1 10 18 A 2 2 0 1 1 6 18";
        case "shortcuts": return "M 5 5 H 19 A 2 2 0 0 1 21 7 V 17 A 2 2 0 0 1 19 19 H 5 A 2 2 0 0 1 3 17 V 7 A 2 2 0 0 1 5 5 Z M 7 9 H 7.1 M 12 9 H 12.1 M 17 9 H 17.1 M 7 12.5 H 7.1 M 12 12.5 H 12.1 M 17 12.5 H 17.1 M 8 15.5 H 16";
        case "power":
        case "shutdown": return "M 12 3 V 11 M 7 5.5 A 8.5 8.5 0 1 0 17 5.5";
        case "lock": return "M 5 10 H 19 V 20 H 5 Z M 8 10 V 7 A 4 4 0 0 1 16 7 V 10 M 12 14 V 16";
        case "logout": return "M 10 4 H 4 V 20 H 10 M 9 12 H 20 M 16 8 L 20 12 L 16 16";
        case "restart": return "M 20 5 V 10 H 15 M 20 10 A 8 8 0 1 0 19.6 15";
        case "screens-off": return "M 3 5 H 21 V 17 H 3 Z M 9 21 H 15 M 12 17 V 21 M 7 13 L 17 8";
        case "launch": return "M 7 17 L 17 7 M 8 7 H 17 V 16";
        case "pin": return "M 12 17 V 22 M 7 4 H 17 M 9 4 V 10 L 6 14 V 17 H 18 V 14 L 15 10 V 4";
        case "unpin": return "M 12 17 V 22 M 8 4 H 17 M 9 4 V 8 M 15 4 V 10 L 18 14 V 17 H 6 V 14 L 8 11 M 3 3 L 21 21";
        case "move-left": return "M 19 12 H 5 M 12 5 L 5 12 L 12 19";
        case "move-right": return "M 5 12 H 19 M 12 5 L 19 12 L 12 19";
        default: return "M 5 5 H 19 V 19 H 5 Z M 8 10 L 11 12 L 8 14 M 13 14 H 16";
        }
    }

    Shape {
        x: (glyph.width - width * scale) / 2
        y: (glyph.height - height * scale) / 2
        width: 24
        height: 24
        scale: Math.min(glyph.width, glyph.height) / 24
        transformOrigin: Item.TopLeft

        ShapePath {
            fillColor: "transparent"
            strokeColor: glyph.color
            strokeWidth: 1.75
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.outline(glyph.name) }
        }
    }
}
