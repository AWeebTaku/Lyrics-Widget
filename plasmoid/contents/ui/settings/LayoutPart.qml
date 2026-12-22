import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "tokens.js" as T
import "../card/layouts.js" as Layouts

// One part of the card (the background, the cover, the buttons...) in the layout in use: turn it on or off, and set its X, Y,
// Width and Height as a share (%) of the widget's own width and height, from the widget's top left corner, and how see-through it is. It sits in the part's own group on the Card
// page, next to the part's other settings. The edits belong to the layout in use, are stored in cfg_layoutEdits (JSON text)
// and are differences from where the layout puts the part, so a part keeps its place relative to the layout when the card is
// resized.
Rectangle {
    id: ed
    required property var kcm
    required property string partId
    property string title: ""
    readonly property real pad: Kirigami.Units.largeSpacing
    implicitWidth: body.implicitWidth + 2 * pad
    implicitHeight: body.implicitHeight + 2 * pad
    radius: T.radius
    color: Qt.alpha(Kirigami.Theme.textColor, T.plate)
    border.width: 1; border.color: Qt.alpha(Kirigami.Theme.textColor, T.hairline)
    readonly property int mode: kcm.cfg_layoutMode ?? 2
    readonly property var part: Layouts.parts.find(p => p.id === partId)
    readonly property var n: Layouts.naturalSize(mode)
    readonly property var e: Layouts.getEdit(kcm.cfg_layoutEdits, mode, partId)
    readonly property var base: Layouts.baseRect(mode, partId)
    readonly property var rect: part.key ? Layouts.layout(mode, n[0], n[1], 96, 14, { edits: kcm.cfg_layoutEdits })[part.key] : null
    // a part the layout leaves out starts off; it can be turned on (the corner buttons, say)
    readonly property bool hasBase: !!part.flag || !!Layouts.layout(mode, n[0], n[1], 96, 14, {})[part.key]
    readonly property bool on: e.show === false ? false : (hasBase || e.show === true)

    // the lyrics and the visualizer have one Align: where they sit in their space, the same setting as on their own pages
    readonly property var win: Window.window
    readonly property var placeKeys: partId === "lyrics" ? ["lyricsHAlign", "lyricsVAlign"] : partId === "viz" ? ["vizHAlign", "vizVAlign"] : null
    function placeOf(i) { return placeKeys && win && win.get ? win.get(placeKeys[i]) : undefined }
    function edit(field, value) { kcm.cfg_layoutEdits = Layouts.setEdit(kcm.cfg_layoutEdits, mode, partId, field, value) }
    // absolute edits: the stored value is the difference from the layout's own place for the part
    // the boxes show a share of the widget in whole percent; the edits are stored in pixels of the layout's size
    readonly property real nw: n[0]
    readonly property real nh: n[1]
    function pct(px, whole) { return Math.round(px / whole * 100) }
    // kept to 1/1000 px: the layout rounds a part to whole pixels, so the boxes show base + edit (exact), never that rounded rectangle,
    // and a step up and a step down are the same size
    // A place is stored as an exact share of the widget (fx, fy), a size too (sw, sh). Width and Height are a share of the WHOLE widget (100 %
    // is all of it), like a div's: they set the part's space. A part that fills its space (text, seek bar, lyrics, visualizer) is that
    // big; the cover, buttons, corner buttons and sync row keep their own size inside it, and Align says where. Moving never resizes.
    function xShare() { return startPx("dx", "x", nw) / nw }
    function yShare() { return startPx("dy", "y", nh) / nh }
    // the part's size as a share of the widget (0..1) as far as the settings know it; older edits and the layout's own size are read
    function sizeShare(horizontal) {
        const k = horizontal ? "w" : "h", whole = horizontal ? nw : nh
        const own = e[horizontal ? "sw" : "sh"]
        if (own !== undefined) return own
        const old = e[horizontal ? "fw" : "fh"]
        if (old !== undefined) return old * (1 - (horizontal ? xShare() : yShare()))
        if (!part.size) return base ? base[k] / whole : 0
        return (base ? base[k] + (e[horizontal ? "dw" : "dh"] || 0) : (rect ? rect[k] : 0)) / whole
    }
    function move(field, percent, from, whole) {
        const horizontal = field === "dx"
        // freeze a size that was kept as a share of what was left, before the place changes (the same size, now as a share of the widget)
        if (part.size && e[horizontal ? "sw" : "sh"] === undefined && e[horizontal ? "fw" : "fh"] !== undefined) {
            edit(horizontal ? "sw" : "sh", Math.round(sizeShare(horizontal) * 100000) / 100000)
            edit(horizontal ? "fw" : "fh", undefined)
        }
        // a part keeps its size, so it can start at most where its far edge meets the widget's edge
        const room = Math.max(0, 1 - sizeShare(horizontal))
        edit("f" + field.slice(1), Math.min(percent / 100, room))
        edit(field, undefined)
    }
    // size boxes: a share of what is left from X or Y to the edge, in whole percent
    function setSize(field, percent) {
        const horizontal = field === "dw"
        const share = Math.round(percent) / 100
        const start = horizontal ? xShare() : yShare()
        edit(horizontal ? "sw" : "sh", share)
        edit(horizontal ? "fw" : "fh", undefined)
        edit(field, undefined)
        // the space cannot go past the widget: it moves back so that it fits
        if (start + share > 1) edit(horizontal ? "fx" : "fy", Math.max(0, 1 - share))
    }
    // margin and padding sides (mt, mr, mb, ml, pt, pr, pb, pl) in whole percent of the widget's height (top, bottom) or width (left, right)
    function space(field, whole) { return Math.round((e[field] || 0) / whole * 100) }
    function spaceSet(field, percent, whole) { edit(field, Math.round(percent / 100 * whole * 1000) / 1000) }
    // where a part starts (X, Y) and how far it reaches, in px of the layout's size: Width and Height are shown as a share of what is
    // left to the edge, so 100 % reaches it
    function startPx(field, key, whole) { return e["f" + field.slice(1)] !== undefined ? e["f" + field.slice(1)] * whole : (base ? base[key] + (e[field] || 0) : (rect ? rect[key] : 0)) }
    function exact(field, key, whole) {
        if (field === "dw" || field === "dh") return Math.round(sizeShare(field === "dw") * 100)
        const f = e["f" + field.slice(1)]
        return f !== undefined ? Math.round(f * 100) : pct(startPx(field, key, whole), whole)
    }

    // a number box in px (or another unit): see NumberBox.qml; `shown` is the value it follows
    component PxBox: NumberBox {
        property string unit: " px"
        fmt: v => String(v) + unit
    }
    component Cap: QQC2.Label {
        opacity: T.muted
        Layout.preferredWidth: Kirigami.Units.gridUnit * 5
    }

    // a small heading for a group of boxes inside the plate
    component Head: QQC2.Label {
        Layout.columnSpan: 4
        Layout.topMargin: Kirigami.Units.smallSpacing
        font.weight: Font.DemiBold
        font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * T.smallScale)
        opacity: T.muted
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.6
    }
    readonly property bool editable: ed.on && !ed.part.flag && !!ed.rect

    ColumnLayout {
        id: body
        anchors { fill: parent; margins: ed.pad }
        spacing: Kirigami.Units.smallSpacing

        // ---- the name, Reset, and the switch
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            QQC2.Label { text: ed.title; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
            QQC2.ToolButton {
                visible: Object.keys(ed.e).length > 0
                icon.name: "edit-undo"; text: i18n("Reset")
                display: QQC2.AbstractButton.TextBesideIcon
                QQC2.ToolTip.text: i18n("Back to the layout's own place and size")
                QQC2.ToolTip.visible: hovered
                onClicked: { for (const f of ["show", "dx", "dy", "dw", "dh", "fx", "fy", "fw", "fh", "sw", "sh", "ah", "av", "sc", "cc", "orient", "opacity", "mt", "mr", "mb", "ml", "pt", "pr", "pb", "pl"]) ed.edit(f, undefined) }
            }
            QQC2.Switch {
                Binding on checked { value: ed.on }
                onToggled: ed.edit("show", checked ? (ed.hasBase ? undefined : true) : false)
            }
            QQC2.Label { text: ed.on ? i18n("Shown") : i18n("Hidden"); opacity: T.muted; Layout.preferredWidth: Kirigami.Units.gridUnit * 3.5 }
        }

        GridLayout {
            visible: ed.editable
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            // ---- place and size
            Head { text: i18n("Place and size") }
            Cap { text: i18n("X") }
            PxBox { unit: " %"; from: 0; to: 100; stepSize: 1; shown: ed.exact("dx", "x", ed.nw)
                    onCommit: (v) => ed.move("dx", v, ed.base ? ed.base.x : 0, ed.nw) }
            Cap { text: i18n("Y") }
            PxBox { unit: " %"; from: 0; to: 100; stepSize: 1; shown: ed.exact("dy", "y", ed.nh)
                    onCommit: (v) => ed.move("dy", v, ed.base ? ed.base.y : 0, ed.nh) }
            Cap { visible: ed.part.size; text: i18n("Width") }
            PxBox { visible: ed.part.size; unit: " %"; from: 1; to: 100; stepSize: 1; shown: ed.exact("dw", "w", ed.nw)
                    onCommit: (v) => ed.setSize("dw", v) }
            Cap { visible: ed.part.size; text: i18n("Height") }
            PxBox { visible: ed.part.size; unit: " %"; from: 1; to: 100; stepSize: 1; shown: ed.exact("dh", "h", ed.nh)
                    onCommit: (v) => ed.setSize("dh", v) }
            QQC2.Button {
                id: guideButton
                Layout.columnSpan: 4
                flat: true
                checkable: true
                icon.name: "help-contextual"
                text: checked ? i18n("Hide the guide") : i18n("How do X and Y work?")
            }
            PositionGuide { visible: guideButton.checked; Layout.columnSpan: 4; Layout.fillWidth: true }

            // ---- how the part sits in its space: each is one row, name then box
            Head { visible: ed.part.size || !!ed.part.tint || ed.part.opacity || ed.partId === "tools"; text: i18n("Inside the space") }
            Cap { visible: ed.partId === "tools"; text: i18n("Buttons") }
            QQC2.ComboBox {
                visible: ed.partId === "tools"
                Layout.columnSpan: 3
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                model: [i18n("Automatic"), i18n("Side by side"), i18n("Stacked")]
                Binding on currentIndex { value: ed.e.orient ?? 0 }
                onActivated: ed.edit("orient", currentIndex)
            }
            Cap { visible: ed.part.size; text: i18n("Align"); Layout.alignment: Qt.AlignTop; Layout.topMargin: Kirigami.Units.smallSpacing }
            AlignPicker {
                visible: ed.part.size
                Layout.columnSpan: 3
                cell: Kirigami.Units.gridUnit * 1.3
                h: ed.placeKeys ? (ed.placeOf(0) ?? 1) : (ed.e.ah ?? 0)
                v: ed.placeKeys ? (ed.placeOf(1) ?? 1) : (ed.e.av ?? 0)
                onPicked: (h, v) => {
                    if (ed.placeKeys) { if (ed.win && ed.win.setPending) { ed.win.setPending(ed.placeKeys[0], h); ed.win.setPending(ed.placeKeys[1], v) } return }
                    ed.edit("ah", h); ed.edit("av", v)
                    // a part that fills its space has nothing to move until it takes less of it: Scale goes to 70 % the first time
                    if (!ed.part.fixed && !ed.part.text && ed.e.sc === undefined) ed.edit("sc", 70)
                }
            }
            Cap { visible: ed.part.size && !ed.placeKeys; text: i18n("Scale") }
            PxBox { visible: ed.part.size && !ed.placeKeys; Layout.columnSpan: 3; Layout.fillWidth: false; Layout.alignment: Qt.AlignLeft; Layout.preferredWidth: Kirigami.Units.gridUnit * 12; unit: " %"; from: 10; to: ed.part.fixed ? 500 : 100; stepSize: 5; shown: ed.e.sc ?? 100
                    onCommit: (v) => ed.edit("sc", v) }
            Cap { visible: !!ed.part.tint; text: i18n("Color") }
            RowLayout {
                visible: !!ed.part.tint
                Layout.columnSpan: 3
                spacing: Kirigami.Units.largeSpacing
                QQC2.Switch { checked: !!ed.e.cc; onToggled: ed.edit("cc", checked ? 1 : undefined) }
                QQC2.Label { text: ed.e.cc ? i18n("From the cover") : i18n("Default"); opacity: T.muted }
            }
            Cap { visible: ed.part.opacity; text: i18n("Opacity") }
            PxBox { visible: ed.part.opacity; Layout.columnSpan: 3; Layout.fillWidth: false; Layout.alignment: Qt.AlignLeft; Layout.preferredWidth: Kirigami.Units.gridUnit * 12; unit: " %"; from: 0; to: 100; stepSize: 5; shown: ed.e.opacity ?? 100
                    onCommit: (v) => ed.edit("opacity", v) }

            // ---- margin
            Head { text: i18n("Margin: space kept around the part") }
            Cap { text: i18n("Top") }
            PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("mt", ed.nh); onCommit: (v) => ed.spaceSet("mt", v, ed.nh) }
            Cap { text: i18n("Right") }
            PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("mr", ed.nw); onCommit: (v) => ed.spaceSet("mr", v, ed.nw) }
            Cap { text: i18n("Bottom") }
            PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("mb", ed.nh); onCommit: (v) => ed.spaceSet("mb", v, ed.nh) }
            Cap { text: i18n("Left") }
            PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("ml", ed.nw); onCommit: (v) => ed.spaceSet("ml", v, ed.nw) }
        }
    }
}
