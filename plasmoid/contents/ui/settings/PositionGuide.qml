import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "tokens.js" as T

// A picture of how X, Y, Width and Height of a card part are measured (LayoutPart.qml shows it on request): the widget, a part
// inside it, and the two directions the numbers grow in.
RowLayout {
    id: guide
    spacing: Kirigami.Units.largeSpacing
    readonly property color line: Kirigami.Theme.textColor
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property real small: Math.round(Kirigami.Theme.defaultFont.pixelSize * T.smallScale)

    Item {
        id: pic
        Layout.preferredWidth: Kirigami.Units.gridUnit * 13
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9
        Layout.alignment: Qt.AlignTop
        // the widget, with room around it for the labels
        readonly property real ox: Kirigami.Units.gridUnit * 2.2
        readonly property real oy: Kirigami.Units.gridUnit * 1.4
        readonly property real ww: width - ox - Kirigami.Units.gridUnit * 1.6
        readonly property real wh: height - oy - Kirigami.Units.gridUnit * 1.6

        Rectangle {          // the widget
            x: pic.ox; y: pic.oy; width: pic.ww; height: pic.wh
            color: Qt.alpha(guide.line, 0.06); border.width: 1; border.color: Qt.alpha(guide.line, 0.5); radius: 3
        }
        Rectangle {          // the part
            id: part
            x: pic.ox + pic.ww * 0.38; y: pic.oy + pic.wh * 0.34; width: pic.ww * 0.42; height: pic.wh * 0.42
            color: Qt.alpha(guide.accent, 0.35); border.width: 2; border.color: guide.accent; radius: 3
            QQC2.Label { anchors.centerIn: parent; text: i18n("content"); font.pixelSize: guide.small }
            Rectangle {      // padding: the space between the box and what it holds
                anchors { fill: parent; margins: 7 }
                color: "transparent"; border.width: 1; border.color: Qt.alpha(guide.line, 0.6)
            }
        }
        // from the part's top-left corner to the two edges: this distance is X and Y
        Rectangle { x: pic.ox; y: part.y; width: part.x - pic.ox; height: 2; color: guide.accent }
        Rectangle { x: part.x; y: pic.oy; width: 2; height: part.y - pic.oy; color: guide.accent }
        Rectangle { x: part.x - 4; y: part.y - 4; width: 8; height: 8; radius: 4; color: guide.accent }
        QQC2.Label { x: pic.ox + (part.x - pic.ox) / 2 - width / 2; y: part.y - height - 1; text: "X"; font.bold: true; color: guide.accent }
        QQC2.Label { x: part.x + 4; y: pic.oy + (part.y - pic.oy) / 2 - height / 2; text: "Y"; font.bold: true; color: guide.accent }

        // the axes: 0 % at the top left, 100 % at the right and bottom, and which way the numbers grow
        QQC2.Label { x: pic.ox - width - 3; y: pic.oy - height / 2; text: "0 %"; font.pixelSize: guide.small; opacity: T.muted }
        QQC2.Label { x: pic.ox + pic.ww - width / 2; y: pic.oy - height - 2; text: "100 %"; font.pixelSize: guide.small; opacity: T.muted }
        QQC2.Label { x: pic.ox - width - 3; y: pic.oy + pic.wh - height / 2; text: "100 %"; font.pixelSize: guide.small; opacity: T.muted }
        QQC2.Label { x: pic.ox + pic.ww / 2 - width / 2; y: pic.oy + pic.wh + 2; text: i18n("grows right ▶"); font.pixelSize: guide.small; color: guide.accent }
        QQC2.Label { x: pic.ox + pic.ww + 4; y: pic.oy + pic.wh / 2 - height / 2; text: i18n("grows\ndown\n▼"); font.pixelSize: guide.small; color: guide.accent; horizontalAlignment: Text.AlignHCenter }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        spacing: Kirigami.Units.smallSpacing
        component Tip: QQC2.Label { Layout.fillWidth: true; wrapMode: Text.WordWrap }
        Tip { text: i18n("<b>X</b> and <b>Y</b> say where the part's <b>top-left corner</b> is, counted from the widget's top-left corner.") }
        Tip { text: i18n("<b>X</b> grows to the right, <b>Y</b> grows downward. 0 % is the left / top edge, 100 % the right / bottom edge.") }
        Tip { text: i18n("A part always stays inside the widget.") }
        Tip { text: i18n("<b>Width</b> and <b>Height</b> count from the corner to the widget's edge: <b>100 %</b> reaches the right or bottom edge, wherever X and Y are.") }
        Tip { text: i18n("<b>Margin</b> is free space around the part: it pulls the part's box in from each side. <b>Padding</b> is more space inside the box, between its edge and what it holds. Both are set for Top, Right, Bottom and Left, as shares of the widget.") }
        Tip { text: i18n("Shares follow the widget: resize it and the part keeps the same place and proportions.") }
    }
}
