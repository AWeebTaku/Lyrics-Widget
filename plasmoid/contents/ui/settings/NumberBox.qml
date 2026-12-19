import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A number box that can be typed in: a plain text field with - and + buttons. (A SpinBox rewrites its text while it is typed in, so
// "10" could not be entered: the "1" came back as "1.0 %" before the "0".) `shown` is the value it follows. Typing is applied
// (commit) on Enter or when leaving the box; the buttons, the arrow keys and the wheel apply at once.
RowLayout {
    id: box
    property real shown: 0
    property int from: 0
    property int to: 100
    property int stepSize: 1
    property var fmt: v => String(v)                 // value -> the text shown when the box is not being typed in
    property var plain: v => String(v)               // value -> the text offered for typing
    property var parse: t => { const n = parseFloat(String(t).replace(",", ".")); return isNaN(n) ? NaN : Math.round(n) }   // text -> value
    signal commit(int v)
    spacing: 2
    Layout.preferredWidth: Kirigami.Units.gridUnit * 9

    function clamp(v) { return Math.max(from, Math.min(Math.max(from, to), Math.round(v))) }
    function current() { const n = parse(field.text); return isNaN(n) ? Math.round(shown) : clamp(n) }
    function apply(v) { v = clamp(v); field.text = fmt(v); commit(v) }
    function nudge(dir) { apply((field.activeFocus ? current() : Math.round(shown)) + dir * stepSize) }

    QQC2.ToolButton { text: "−"; Layout.preferredWidth: height; autoRepeat: true; onClicked: box.nudge(-1) }
    QQC2.TextField {
        id: field
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        // not focused: follow the value; focused: the text is left alone (just the number, selected, ready to be replaced)
        Binding on text { value: box.fmt(Math.round(box.shown)); when: !field.activeFocus }
        onActiveFocusChanged: if (activeFocus) { text = box.plain(Math.round(box.shown)); selectAll() }
        onEditingFinished: box.apply(box.current())
        Keys.onUpPressed: box.nudge(1)
        Keys.onDownPressed: box.nudge(-1)
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (ev) => { if (field.activeFocus) { box.nudge(ev.angleDelta.y > 0 ? 1 : -1); ev.accepted = true } }
        }
    }
    QQC2.ToolButton { text: "+"; Layout.preferredWidth: height; autoRepeat: true; onClicked: box.nudge(1) }
}
