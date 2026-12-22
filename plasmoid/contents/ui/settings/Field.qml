import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs
import QtCore
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import "tokens.js" as T
import "../viz/palettes.js" as Palettes
import "model.js" as Model

// One setting: its name on the left, its control on the right, and what it does in small print underneath. The control is
// chosen by the row's type (model.js); it reads and writes the page's cfg_<key> directly.
ColumnLayout {
    id: f
    required property var row
    required property var kcm
    readonly property real labelWidth: Kirigami.Units.gridUnit * T.labelUnits
    readonly property bool wide: ["presets", "colors", "eq", "spotify", "queuecheck", "browsercheck", "browser", "sites", "info", "managed", "part", "layouttools", "about"].indexOf(row.type) >= 0
    readonly property bool inlineHint: !wide && row.type !== "text"     // the hint follows the control on its line
    readonly property var value: row.key ? (row.other && win && win.get ? win.get(row.key) : kcm["cfg_" + row.key]) : undefined
    spacing: 2

    // a row marked `other` shows a setting that another page owns (the Place of the lyrics and visualizer, shown in Card while the card
    // places them): it goes through the settings window, which keeps every page that holds the setting in step
    readonly property var win: Window.window
    function get(key) { return row.other && win && win.get ? win.get(key) : kcm["cfg_" + key] }
    function put(key, v) {
        if (row.other && win && win.setPending) { if (win.get(key) !== v) win.setPending(key, v); return }
        if (kcm["cfg_" + key] !== v) kcm["cfg_" + key] = v
    }

    // ---- name and control on one line
    RowLayout {
        visible: !f.wide
        spacing: Kirigami.Units.largeSpacing
        QQC2.Label {
            text: f.row.label ?? ""
            wrapMode: Text.WordWrap
            Layout.preferredWidth: f.labelWidth
            Layout.maximumWidth: f.labelWidth
            Layout.alignment: Qt.AlignVCenter
        }
        Loader {
            active: f.visible && !f.wide
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: f.row.type === "text"
            sourceComponent: {
                switch (f.row.type) {
                case "bool": return boolC
                case "int": return intC
                case "real": return realC
                case "combo": return comboC
                case "color": return colorC
                case "text": return textC
                case "file": return fileC
                case "font": return fontC
                case "flow": return flowC
                case "pair": return pairC
                case "align": return alignC
                case "palette": return paletteC
                case "source": return sourceC
                }
                return null
            }
        }
        QQC2.Label {
            visible: !!f.row.hint && f.inlineHint
            text: f.row.hint ?? ""
            wrapMode: Text.WordWrap
            opacity: T.muted
            font: Kirigami.Theme.smallFont
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
        }
    }
    // ---- the larger controls take the whole width, under their name
    QQC2.Label { visible: f.wide && !!f.row.label && f.row.type !== "part"; text: f.row.label ?? ""; font.weight: Font.DemiBold }
    Loader {
        active: f.visible && f.wide
        visible: f.wide
        Layout.fillWidth: true
        sourceComponent: {
            switch (f.row.type) {
            case "presets": return presetsC
            case "colors": return colorsC
            case "eq": return eqC
            case "spotify": return spotifyC
            case "queuecheck": return queueCheckC
            case "browsercheck": return browserCheckC
            case "browser": return browserC
            case "sites": return sitesC
            case "info": return infoC
            case "managed": return managedC
            case "part": return partC
            case "layouttools": return layoutToolsC
            case "about": return aboutC
            }
            return null
        }
    }
    QQC2.Label {
        visible: !!f.row.hint && !f.inlineHint
        text: f.row.hint ?? ""
        wrapMode: Text.WordWrap
        opacity: T.muted
        font: Kirigami.Theme.smallFont
        Layout.leftMargin: f.wide ? 0 : f.labelWidth + Kirigami.Units.largeSpacing
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 36
    }

    // ---- the controls
    // A control the user has touched drops a plain `checked: ...` / `value: ...` binding, and then a look (or Reset) could no longer
    // change it. `Binding on` keeps following the setting.
    Component { id: boolC; QQC2.Switch { Binding on checked { value: !!f.value } onToggled: f.put(f.row.key, checked) } }
    Component {
        id: intC
        NumberBox {
            readonly property var u: f.row.unit
            readonly property real div: u && u.div ? u.div : 1
            from: f.row.min ?? 0
            to: f.row.max ?? 9999
            stepSize: f.row.step ?? 1
            shown: f.value ?? 0
            fmt: v => (f.row.off !== undefined && v === from) ? f.row.off
                : (div !== 1 ? (v / div).toFixed(u.decimals ?? 2) : String(v)) + (u && u.suffix ? u.suffix : "")
            plain: v => div !== 1 ? (v / div).toFixed(u.decimals ?? 2) : String(v)
            parse: t => { const n = parseFloat(String(t).replace(",", ".")); return isNaN(n) ? NaN : Math.round(n * div) }
            onCommit: (v) => f.put(f.row.key, v)
        }
    }
    Component {
        id: realC
        NumberBox {
            readonly property real k: f.row.scale ?? 100
            from: f.row.min ?? 0
            to: f.row.max ?? 100
            shown: (f.value ?? 0) * k
            fmt: v => v + "%"
            onCommit: (v) => f.put(f.row.key, v / k)
        }
    }
    Component {
        id: comboC
        QQC2.ComboBox {
            model: f.row.options
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Binding on currentIndex { value: f.row.values ? f.row.values.indexOf(f.value) : (f.value ?? 0) }
            onActivated: f.put(f.row.key, f.row.values ? f.row.values[currentIndex] : currentIndex)
        }
    }
    Component {
        id: flowC
        QQC2.ComboBox {
            model: Model.flows
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Binding on currentIndex { value: Math.max(0, Model.flowValues.indexOf(f.value)) }
            onActivated: f.put(f.row.key, Model.flowValues[currentIndex])
        }
    }
    Component {
        id: paletteC
        QQC2.ComboBox {
            model: Palettes.palettes.map(p => p.name)
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Binding on currentIndex { value: f.value ?? 0 }
            onActivated: f.put(f.row.key, currentIndex)
        }
    }
    Component { id: colorC; ColorSwatch { alpha: !!f.row.alpha; value: f.value ?? "#ffffff"; onPicked: v => f.put(f.row.key, v) } }
    Component {
        id: textC
        QQC2.TextField {
            text: f.value ?? ""
            placeholderText: f.row.placeholder ?? ""
            Layout.fillWidth: true
            onEditingFinished: f.put(f.row.key, text)
        }
    }
    Component {
        id: fontC
        RowLayout {
            QQC2.TextField { readOnly: true; text: f.value || i18n("System default"); Layout.preferredWidth: Kirigami.Units.gridUnit * 12; opacity: f.value ? 1 : 0.6 }
            QQC2.Button { text: i18n("Choose…"); onClicked: fontDialog.active = true }
            QQC2.Button { icon.name: "edit-clear"; enabled: !!f.value; onClicked: f.put(f.row.key, "") }
            Loader {
                id: fontDialog
                active: false
                sourceComponent: FontDialog {
                    onAccepted: { f.put(f.row.key, selectedFont.family); fontDialog.active = false }
                    onRejected: fontDialog.active = false
                    Component.onCompleted: open()
                }
            }
        }
    }
    // two numbers as a small grid: each box has its name (X / Y, Width / Height...) and its unit
    Component {
        id: pairC
        GridLayout {
            columns: 4
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            readonly property var names: f.row.names ?? ["X", "Y"]
            component Box: NumberBox {
                required property int which
                readonly property string suffix: f.row.unit && f.row.unit.suffix ? f.row.unit.suffix : ""
                from: f.row.min ?? 0; to: f.row.max ?? 9999; stepSize: f.row.step ?? 1
                Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                shown: f.get(f.row.keys[which]) ?? 0
                fmt: v => v + suffix
                onCommit: (v) => f.put(f.row.keys[which], v)
            }
            QQC2.Label { text: parent.names[0]; opacity: T.muted }
            Box { which: 0 }
            QQC2.Label { text: parent.names[1]; opacity: T.muted }
            Box { which: 1 }
        }
    }
    Component {
        id: alignC
        AlignPicker {
            h: f.get(f.row.keys[0]) ?? 1
            v: f.get(f.row.keys[1]) ?? 1
            onPicked: (hh, vv) => { f.put(f.row.keys[0], hh); f.put(f.row.keys[1], vv) }
        }
    }
    // a .qml file from ~/.local/share/lyric-widget/<folder>/
    Component {
        id: fileC
        ColumnLayout {
            FolderListModel {
                id: files
                folder: StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.local/share/lyric-widget/" + (f.row.folder ?? "visualizers")
                nameFilters: ["*.qml"]
                showDirs: false
            }
            QQC2.ComboBox {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 18
                model: files.count > 0 ? Array.from({ length: files.count }, (_, i) => files.get(i, "fileName")) : [i18n("(no files yet)")]
                enabled: files.count > 0
                currentIndex: {
                    const cur = String(f.value ?? "")
                    for (let i = 0; i < files.count; ++i)
                        if (cur.endsWith("/" + files.get(i, "fileName"))) return i
                    return -1
                }
                onActivated: f.put(f.row.key, files.get(currentIndex, "filePath"))
            }
            QQC2.Label { text: i18n("Put .qml files in ~/.local/share/lyric-widget/%1/", f.row.folder ?? "visualizers"); opacity: T.muted; font: Kirigami.Theme.smallFont }
        }
    }
    Component { id: sourceC; SourceField { value: f.value ?? ""; onPicked: v => f.put(f.row.key, v) } }
    Component { id: colorsC; ColorSpec { kind: f.row.spec; value: f.value ?? "{}"; onEdited: json => f.put(f.row.key, json) } }
    Component {
        id: eqC
        EqEditor {
            bands: f.value ?? []
            fromFreq: f.get("lowerCutoffFreq") ?? 50
            toFreq: f.get("higherCutoffFreq") ?? 10000
            onEdited: b => f.put(f.row.key, b)
        }
    }
    Component { id: presetsC; PresetsPanel { kcm: f.kcm } }
    Component { id: partC; LayoutPart { kcm: f.kcm; partId: f.row.part; title: f.row.label ?? "" } }
    Component { id: layoutToolsC; LayoutTools { kcm: f.kcm } }
    Component { id: aboutC; AboutInfo {} }
    Component { id: spotifyC; SpotifyCheck { kcm: f.kcm } }
    Component { id: queueCheckC; QueueCheck {} }
    Component { id: browserCheckC; QueueCheck { browser: true } }
    Component { id: browserC; BrowserSetupRow {} }
    Component { id: sitesC; SitesList { kcm: f.kcm } }
    // "set elsewhere" notice: small, with an icon
    Component {
        id: managedC
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon { source: "emblem-info"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth; opacity: 0.8 }
            QQC2.Label { text: f.row.text ?? ""; wrapMode: Text.WordWrap; Layout.fillWidth: true; opacity: 0.8; font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 0.92) }
        }
    }
    Component { id: infoC; QQC2.Label { text: f.row.text ?? ""; wrapMode: Text.WordWrap; opacity: 0.8 } }
}
