import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "tokens.js" as T
import "../card/layouts.js" as Layouts

// One part of the card (the background, the cover, the buttons...) in the layout in use: turn it on or off, and set its X, Y,
// Width and Height as a share (%) of the widget's own width and height, from the widget's top left corner, and how see-through it is. It sits in the part's own group on the Card
// page, next to the part's other settings. The edits belong to the layout in use, are stored in cfg_layoutEdits (JSON text)
// and are differences from where the layout puts the part, so a part keeps its place relative to the layout when the card is
// resized.
ColumnLayout {
    id: ed
    required property var kcm
    required property string partId
    readonly property int mode: kcm.cfg_layoutMode ?? 2
    readonly property var part: Layouts.parts.find(p => p.id === partId)
    readonly property var n: Layouts.naturalSize(mode)
    readonly property var e: Layouts.getEdit(kcm.cfg_layoutEdits, mode, partId)
    readonly property var base: Layouts.baseRect(mode, partId)
    readonly property var rect: part.key ? Layouts.layout(mode, n[0], n[1], 96, 14, { edits: kcm.cfg_layoutEdits })[part.key] : null
    // a part the layout leaves out starts off; it can be turned on (the corner buttons, say)
    readonly property bool hasBase: !!part.flag || !!Layouts.layout(mode, n[0], n[1], 96, 14, {})[part.key]
    readonly property bool on: e.show === false ? false : (hasBase || e.show === true)
    spacing: Kirigami.Units.smallSpacing

    function edit(field, value) { kcm.cfg_layoutEdits = Layouts.setEdit(kcm.cfg_layoutEdits, mode, partId, field, value) }
    // absolute edits: the stored value is the difference from the layout's own place for the part
    // the boxes show a share of the widget in whole percent; the edits are stored in pixels of the layout's size
    readonly property real nw: n[0]
    readonly property real nh: n[1]
    function pct(px, whole) { return Math.round(px / whole * 100) }
    // kept to 1/1000 px: the layout rounds a part to whole pixels, so the boxes show base + edit (exact), never that rounded rectangle,
    // and a step up and a step down are the same size
    // a place or size is stored as an exact share of the widget ("dx" -> "fx"), and replaces an older difference-style edit.
    // Width and Height are shares of what is left to the edge, so moving X or Y keeps the part's own size (it only gets smaller
    // when it would otherwise run past the edge).
    function sizePx(sizeField, key, startField, startKey, whole) {
        const f = e["f" + sizeField.slice(1)]
        if (f !== undefined) return f * Math.max(0, whole - startPx(startField, startKey, whole))
        return base ? base[key] + (e[sizeField] || 0) : (rect ? rect[key] : 0)
    }
    function move(field, percent, from, whole) {
        const sizeField = field === "dx" ? "dw" : field === "dy" ? "dh" : ""
        const keepPx = sizeField && part.size ? sizePx(sizeField, sizeField === "dw" ? "w" : "h", field, field === "dx" ? "x" : "y", whole) : -1
        edit("f" + field.slice(1), percent / 100)
        edit(field, undefined)
        if (keepPx >= 0) {
            edit("f" + sizeField.slice(1), Math.min(1, keepPx / Math.max(1, whole - percent / 100 * whole)))
            edit(sizeField, undefined)
        }
    }
    // margin and padding sides (mt, mr, mb, ml, pt, pr, pb, pl) in whole percent of the widget's height (top, bottom) or width (left, right)
    function space(field, whole) { return Math.round((e[field] || 0) / whole * 100) }
    function spaceSet(field, percent, whole) { edit(field, Math.round(percent / 100 * whole * 1000) / 1000) }
    // where a part starts (X, Y) and how far it reaches, in px of the layout's size: Width and Height are shown as a share of what is
    // left to the edge, so 100 % reaches it
    function startPx(field, key, whole) { return e["f" + field.slice(1)] !== undefined ? e["f" + field.slice(1)] * whole : (base ? base[key] + (e[field] || 0) : (rect ? rect[key] : 0)) }
    function exact(field, key, whole) {
        const f = e["f" + field.slice(1)]
        if (field === "dw" || field === "dh") {
            if (f !== undefined) return Math.round(f * 100)
            const from = field === "dw" ? startPx("dx", "x", nw) : startPx("dy", "y", nh)
            const px = base ? base[key] + (e[field] || 0) : (rect ? rect[key] : 0)
            return Math.round(px / Math.max(1, whole - from) * 100)
        }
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

    RowLayout {
        spacing: Kirigami.Units.largeSpacing
        QQC2.Switch {
            Binding on checked { value: ed.on }
            onToggled: ed.edit("show", checked ? (ed.hasBase ? undefined : true) : false)
        }
        QQC2.Label { text: ed.on ? i18n("Shown") : i18n("Hidden"); opacity: T.muted }
    }
    QQC2.Button {
        id: guideButton
        visible: ed.on && !ed.part.flag && !!ed.rect
        flat: true
        checkable: true
        icon.name: "help-contextual"
        text: checked ? i18n("Hide the guide") : i18n("How do X and Y work?")
    }
    PositionGuide { visible: guideButton.visible && guideButton.checked; Layout.fillWidth: true }
    GridLayout {
        visible: ed.on && !ed.part.flag && !!ed.rect
        columns: 4
        columnSpacing: Kirigami.Units.largeSpacing
        rowSpacing: Kirigami.Units.smallSpacing
        Cap { text: i18n("X") }
        PxBox { unit: " %"; from: 0; to: 100; stepSize: 1; shown: ed.exact("dx", "x", ed.nw)
                onCommit: (v) => ed.move("dx", v, ed.base ? ed.base.x : 0, ed.nw) }
        Cap { text: i18n("Y") }
        PxBox { unit: " %"; from: 0; to: 100; stepSize: 1; shown: ed.exact("dy", "y", ed.nh)
                onCommit: (v) => ed.move("dy", v, ed.base ? ed.base.y : 0, ed.nh) }
        Cap { visible: ed.part.size; text: i18n("Width") }
        PxBox { visible: ed.part.size; unit: " %"; from: 1; to: 100; stepSize: 1; shown: ed.exact("dw", "w", ed.nw)
                onCommit: (v) => ed.move("dw", v, ed.base ? ed.base.w : 0, ed.nw) }
        Cap { visible: ed.part.size; text: i18n("Height") }
        PxBox { visible: ed.part.size; unit: " %"; from: 1; to: 100; stepSize: 1; shown: ed.exact("dh", "h", ed.nh)
                onCommit: (v) => ed.move("dh", v, ed.base ? ed.base.h : 0, ed.nh) }
        Cap { visible: ed.partId === "tools"; text: i18n("Buttons") }
        QQC2.ComboBox {
            visible: ed.partId === "tools"
            Layout.columnSpan: 3
            Layout.fillWidth: true
            model: [i18n("Automatic"), i18n("Side by side"), i18n("Stacked")]
            Binding on currentIndex { value: ed.e.orient ?? 0 }
            onActivated: ed.edit("orient", currentIndex)
        }
        Cap { visible: ed.part.opacity; text: i18n("Opacity") }
        PxBox { visible: ed.part.opacity; unit: " %"; from: 0; to: 100; stepSize: 5; shown: ed.e.opacity ?? 100
                onCommit: (v) => ed.edit("opacity", v) }
        QQC2.Label { Layout.columnSpan: 4; text: i18n("Margin: space kept free around the part"); font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        Cap { text: i18n("Top") }
        PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("mt", ed.nh); onCommit: (v) => ed.spaceSet("mt", v, ed.nh) }
        Cap { text: i18n("Right") }
        PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("mr", ed.nw); onCommit: (v) => ed.spaceSet("mr", v, ed.nw) }
        Cap { text: i18n("Bottom") }
        PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("mb", ed.nh); onCommit: (v) => ed.spaceSet("mb", v, ed.nh) }
        Cap { text: i18n("Left") }
        PxBox { unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("ml", ed.nw); onCommit: (v) => ed.spaceSet("ml", v, ed.nw) }
        QQC2.Label { visible: ed.part.pad !== false; Layout.columnSpan: 4; text: i18n("Padding: space inside, around the content"); font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        Cap { visible: ed.part.pad !== false; text: i18n("Top") }
        PxBox { visible: ed.part.pad !== false; unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("pt", ed.nh); onCommit: (v) => ed.spaceSet("pt", v, ed.nh) }
        Cap { visible: ed.part.pad !== false; text: i18n("Right") }
        PxBox { visible: ed.part.pad !== false; unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("pr", ed.nw); onCommit: (v) => ed.spaceSet("pr", v, ed.nw) }
        Cap { visible: ed.part.pad !== false; text: i18n("Bottom") }
        PxBox { visible: ed.part.pad !== false; unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("pb", ed.nh); onCommit: (v) => ed.spaceSet("pb", v, ed.nh) }
        Cap { visible: ed.part.pad !== false; text: i18n("Left") }
        PxBox { visible: ed.part.pad !== false; unit: " %"; from: 0; to: 50; stepSize: 1; shown: ed.space("pl", ed.nw); onCommit: (v) => ed.spaceSet("pl", v, ed.nw) }
        QQC2.Button {
            text: i18n("Reset")
            icon.name: "edit-undo"
            Layout.columnSpan: 4
            enabled: Object.keys(ed.e).length > 0
            onClicked: { for (const f of ["show", "dx", "dy", "dw", "dh", "fx", "fy", "fw", "fh", "orient", "opacity", "mt", "mr", "mb", "ml", "pt", "pr", "pb", "pl"]) ed.edit(f, undefined) }
        }
    }
}
