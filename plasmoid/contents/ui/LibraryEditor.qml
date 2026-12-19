import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.lyricwidget
import org.kde.plasma.plasmoid
import "words.js" as Words
import "settings"
import "settings/tokens.js" as T

// The lyrics library editor: get, edit, retime and save the lyrics of the song that is playing. Used by the
// settings page and by the widget's library window. Saved lyrics win over everything the widget looks up.
// Two columns so that the text and all its controls are in view at once: the lyrics on the left, the song,
// timing and library controls on the right.
Item {
    id: root
    implicitWidth: Kirigami.Units.gridUnit * 40
    implicitHeight: Kirigami.Units.gridUnit * 28

    LyricsLibrary { id: lib }
    // The widget's own controller. With it the library edits exactly the song the widget shows (same player, same key), so what is
    // saved here is what the widget loads. Without it (the settings dialog) it looks for a player with the widget's two settings.
    property var live: null
    function followSong() {
        if (live) lib.follow(live)
        else { lib.anyPlayer = Plasmoid.configuration.anyPlayer; lib.allowedSites = Plasmoid.configuration.allowedSites }
    }
    onLiveChanged: followSong()

    property bool loading: false
    property bool dirty: false
    readonly property var timing: lib.timing(editor.text)
    // the lines the cursor or the selection is on (0-based), for "from the selected line"
    property int selFirst: 0
    property int selLast: 0
    function lineAt(pos) { return editor.text.substring(0, pos).split("\n").length - 1 }
    function updateSelection() {
        const a = editor.selectionStart, b = editor.selectionEnd
        selFirst = lineAt(a)
        // a selection that ends at the very start of a line does not include that line
        selLast = b > a ? lineAt(b - 1) : selFirst
        refreshLine()
    }

    // the selected line's time in the spin box
    function refreshLine() {
        const t = lib.lineTime(editor.text, selFirst)
        lineSpin.value = t < 0 ? 0 : Math.round(t * 100)
        refreshWords()
    }

    // ---- word timing for the karaoke effect: when each word of the selected line starts, in ms from the line's start.
    // Saved by line text, so a line sung twice shares its times. Lines without saved times are spread over the line.
    property var wordMap: ({})
    property string curText: ""
    property var curSpans: []
    property var curWords: []
    property var curOffsets: []
    property int wordCursor: 0
    onSelFirstChanged: wordCursor = 0
    function refreshWords() {
        curText = lib.lineText(editor.text, selFirst)
        curSpans = Words.spans(curText)
        curWords = curSpans.map(p => curText.slice(p.s, p.e))
        curOffsets = Words.offsets(curText, curSpans, wordMap[curText])
                     ?? Words.spread(curWords.map(w => w.length), lib.lineDurMs(editor.text, selFirst))
    }
    function keepOffsets(o) {
        wordMap[curText] = Words.pairs(curSpans, o)
        curOffsets = o
        dirty = true
    }
    function setOffset(i, ms) {
        const o = curOffsets.slice()
        o[i] = Math.max(0, ms)
        keepOffsets(o)
    }
    function stampWord() {
        const start = lib.lineTime(editor.text, selFirst), pos = lib.playheadSec()
        if (start < 0 || pos < 0 || curWords.length === 0)
            return
        setOffset(wordCursor, Math.round((pos - start) * 1000))
        wordCursor = Math.min(wordCursor + 1, curWords.length - 1)
    }
    function spreadWords() {
        keepOffsets(Words.spread(curWords.map(w => w.length), lib.lineDurMs(editor.text, selFirst)))
    }
    function loadWords() {
        try { wordMap = JSON.parse(lib.words || "{}") } catch (e) { wordMap = {} }
        refreshWords()
    }
    // what is saved: only the lines that are still in the text
    function wordsJson() {
        const keep = {}
        for (const l of editor.text.split("\n")) {
            const t = lib.lineText(l, 0)
            if (wordMap[t])
                keep[t] = wordMap[t]
        }
        return JSON.stringify(keep)
    }

    // the selected line gets the song's current time; the cursor moves on to the next line
    function stampNow() {
        const pos = lib.playheadSec()
        if (pos < 0 || editor.text.length === 0)
            return
        const line = selFirst
        setText(lib.setLineTime(editor.text, line, pos), true)
        const lines = editor.text.split("\n")
        let at = 0
        for (let i = 0; i <= Math.min(line, lines.length - 1); ++i)
            at += lines[i].length + 1
        editor.cursorPosition = Math.min(at, editor.text.length)
        editor.forceActiveFocus()
    }

    function setText(t, markDirty) {
        loading = true
        editor.text = t
        loading = false
        dirty = markDirty
        const tm = lib.timing(t)
        firstSpin.value = Math.round(tm.first * 100)
        lastSpin.value = Math.round(tm.last * 100)
    }
    // what Get lyrics looks up: the original's name when "cover or version" is ticked, else the song's own
    function searchNow() {
        if (lib.coverMode)
            lib.search(origTitle.text, origArtist.text)
        else
            lib.search(titleField.text, artistField.text)
    }
    function reloadFromSong() {
        titleField.text = lib.title
        artistField.text = lib.artist
        origTitle.text = lib.origTitle
        origArtist.text = lib.origArtist
        if (!dirty) {
            setText(lib.load(), false)
            loadWords()
        }
    }
    Connections {
        target: lib
        function onTrackChanged() { root.dirty = false; root.reloadFromSong() }
        // unticked, or a new song (which unticks it): the original's name belonged to the last one
        function onCoverModeChanged() { if (!lib.coverMode) { origTitle.text = ""; origArtist.text = "" } }
        function onFound(text) { root.setText(text, true) }
    }
    Component.onCompleted: { followSong(); reloadFromSong() }

    Kirigami.PromptDialog {
        id: confirmSearch
        title: i18n("Replace the lyrics?")
        subtitle: i18n("The text has changes that are not saved. Searching replaces it with the search result.")
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel
        onAccepted: root.searchNow()
    }

    PageTitle {
        id: pageTitle
        anchors { left: parent.left; right: parent.right; top: parent.top }
        icon: "document-edit"
        title: i18n("Lyrics library")
        subtitle: i18n("Get, edit and save lyrics.")
    }
    RowLayout {
        anchors { fill: parent; topMargin: pageTitle.height + Kirigami.Units.largeSpacing }
        spacing: Kirigami.Units.largeSpacing

        // ---- left: the lyrics, and the word timing for the karaoke effect, as two tabs
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: Kirigami.Units.gridUnit * 12
            Layout.preferredWidth: Kirigami.Units.gridUnit * 30
            QQC2.TabBar {
                id: leftTabs
                Layout.fillWidth: true
                implicitWidth: 0 // the width comes from the layout; the buttons take half each
                QQC2.TabButton { text: i18n("Lyrics"); width: leftTabs.width / 2 }
                QQC2.TabButton { text: i18n("Word timing"); width: leftTabs.width / 2 }
            }
            StackLayout {
                currentIndex: leftTabs.currentIndex
                Layout.fillWidth: true
                Layout.fillHeight: true
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: Kirigami.Units.gridUnit * 12
                Layout.preferredWidth: Kirigami.Units.gridUnit * 30
                spacing: Kirigami.Units.smallSpacing

                QQC2.Label { text: i18n("Lyrics"); font.weight: Font.DemiBold; font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * T.sectionScale) }
                Item { // a fixed frame: a bare ScrollView takes the height of its text and grows over the rest
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.fill: parent
                        radius: T.radiusSmall
                        color: Kirigami.Theme.backgroundColor
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.3)
                    }
                    QQC2.ScrollView {
                        anchors.fill: parent
                        anchors.margins: 1
                        clip: true
                        QQC2.TextArea {
                            id: editor
                            font.family: "monospace"
                            wrapMode: TextEdit.NoWrap
                            selectByMouse: true
                            persistentSelection: true // the selection stays while a button is pressed
                            background: null
                            placeholderText: i18n("Lyrics, one line each. A line starts with its time: [01:23.45] text")
                            onTextChanged: { if (!root.loading) root.dirty = true; root.refreshLine() }
                            onSelectionStartChanged: root.updateSelection()
                            onSelectionEndChanged: root.updateSelection()
                            onCursorPositionChanged: root.updateSelection()
                        }
                    }
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    opacity: T.muted
                    text: (root.timing.lines > 0
                           ? i18np("%1 timed line, %2 s to %3 s", "%1 timed lines, %2 s to %3 s", root.timing.lines,
                                   Math.round(root.timing.first), Math.round(root.timing.last))
                           : i18n("No timed lines"))
                          + "  ·  " + (root.selLast > root.selFirst ? i18n("selected: lines %1 to %2", root.selFirst + 1, root.selLast + 1)
                                                                     : i18n("selected: line %1", root.selFirst + 1))
                }

                // play the song and press this (or Ctrl+Enter) as each line starts: the selected line gets the playhead's
                // time and the next line is selected. Fine-tune afterwards with the timing controls.
                RowLayout {
                    QQC2.Button {
                        text: i18n("Stamp line at playhead")
                        icon.name: "media-record"
                        enabled: editor.text.length > 0
                        onClicked: root.stampNow()
                    }
                    QQC2.Label { text: i18n("Ctrl+Enter"); opacity: T.muted }
                }
                Shortcut { sequence: "Ctrl+Return"; onActivated: root.stampNow() }

            }
            ColumnLayout {
                spacing: Kirigami.Units.smallSpacing
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: T.muted
                    text: i18n("When each word of a line lights up in the karaoke effect (Settings, Lyrics, Lines and timing). Pick a line, then play the song and press Stamp word as each word is sung, or type the times. Kept with the lyrics when you press Save.")
                }
                QQC2.ScrollView { // the lines: click one to edit its words
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.gridUnit * 6
                    clip: true
                    background: Rectangle { color: Kirigami.Theme.backgroundColor; border.width: 1; border.color: Kirigami.Theme.disabledTextColor; radius: 4 }
                    ListView {
                        id: lineList
                        model: editor.text.split("\n")
                        delegate: QQC2.ItemDelegate {
                            required property int index
                            required property string modelData
                            width: ListView.view.width
                            height: visible ? implicitHeight : 0
                            visible: modelData.trim() !== ""
                            highlighted: index === root.selFirst
                            text: modelData
                            onClicked: {
                                let pos = 0
                                const ls = editor.text.split("\n")
                                for (let i = 0; i < index; ++i)
                                    pos += ls[i].length + 1
                                editor.cursorPosition = pos
                            }
                        }
                    }
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    opacity: T.muted
                    text: root.curWords.length > 0 ? root.curText : i18n("Select a line with text")
                }
                QQC2.ScrollView {
                    id: wordView
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 7
                    clip: true
                    Flow {
                        width: wordView.availableWidth
                        spacing: Kirigami.Units.smallSpacing
                        Repeater {
                            model: root.curWords.length
                            ColumnLayout {
                                required property int index
                                spacing: 0
                                QQC2.Label {
                                    text: root.curWords[index]
                                    font.bold: index === root.wordCursor
                                    color: index === root.wordCursor ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                                }
                                SecondsSpinBox {
                                    from: 0; to: 720000; stepSize: 10
                                    implicitWidth: Kirigami.Units.gridUnit * 7
                                    value: Math.round((root.curOffsets[index] ?? 0) / 10)
                                    onValueModified: { root.wordCursor = index; root.setOffset(index, value * 10) }
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    QQC2.Button {
                        text: i18n("Stamp word at playhead")
                        icon.name: "media-record"
                        enabled: root.curWords.length > 0 && lib.lineTime(editor.text, root.selFirst) >= 0
                        onClicked: root.stampWord()
                    }
                    QQC2.Button {
                        text: i18n("Spread evenly")
                        enabled: root.curWords.length > 0
                        onClicked: root.spreadWords()
                    }
                    QQC2.Label { text: i18n("Ctrl+Space"); opacity: T.muted }
                }
                Shortcut { sequence: "Ctrl+Space"; onActivated: root.stampWord() }
            }
            }
        }

        // ---- right: song, timing, library
        ColumnLayout {
            // wide enough for its widest row (the time boxes with their buttons): at 20 units the right edge was cut off
            Layout.minimumWidth: Kirigami.Units.gridUnit * 25
            Layout.preferredWidth: Kirigami.Units.gridUnit * 26
            Layout.maximumWidth: Kirigami.Units.gridUnit * 30
            Layout.fillHeight: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label { text: i18n("Song"); font.weight: Font.DemiBold; font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * T.sectionScale) }
            QQC2.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: lib.hasSong ? lib.artist + " - " + lib.title + "  (" + Math.floor(lib.durationSec / 60) + ":"
                                    + String(lib.durationSec % 60).padStart(2, "0") + ")"
                                  : i18n("Nothing is playing")
            }
            QQC2.TextField { id: titleField; Layout.fillWidth: true; placeholderText: i18n("Title") }
            QQC2.TextField { id: artistField; Layout.fillWidth: true; placeholderText: i18n("Artist") }
            RowLayout {
                QQC2.CheckBox { text: i18n("This is a cover or version of that song"); checked: lib.coverMode; onToggled: lib.coverMode = checked }
                Kirigami.ContextualHelpButton { toolTipText: i18n("For a cover, remix or vocaloid version: type the ORIGINAL song's title and artist in the boxes that appear. The search then ignores this song's length, and the timed lyrics it finds are stretched to fit it. Use Fit afterwards to line them up. Save still files the lyrics under this song's own title and artist above.") }
            }
            QQC2.TextField { id: origTitle; visible: lib.coverMode; Layout.fillWidth: true; placeholderText: i18n("Original title") }
            QQC2.TextField { id: origArtist; visible: lib.coverMode; Layout.fillWidth: true; placeholderText: i18n("Original artist") }

            QQC2.Label { text: i18n("Language"); font.weight: Font.DemiBold; font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * T.sectionScale) }
            GridLayout {
                id: langBox
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Kirigami.Units.smallSpacing
                enabled: lib.hasSong
                // value "" = automatic. The same languages are offered for both boxes; the romanization box also has Off.
                readonly property var langs: [
                    { text: i18n("Automatic"), value: "" },
                    { text: i18n("English"), value: "en" }, { text: i18n("Japanese"), value: "ja" },
                    { text: i18n("Korean"), value: "ko" }, { text: i18n("Chinese"), value: "zh" },
                    { text: i18n("Russian"), value: "ru" }, { text: i18n("Greek"), value: "el" },
                    { text: i18n("Arabic"), value: "ar" }, { text: i18n("Hebrew"), value: "he" },
                    { text: i18n("Thai"), value: "th" }, { text: i18n("Hindi"), value: "hi" }]
                readonly property var romans: [{ text: i18n("Same as the lyrics"), value: "" }]
                    .concat(langs.slice(2), [{ text: i18n("Off (show the original)"), value: "off" }])
                function indexOf(model, v) { for (let i = 0; i < model.length; ++i) if (model[i].value === v) return i; return 0 }

                QQC2.Label { text: i18n("Lyrics are in") }
                QQC2.ComboBox {
                    id: lyricLangBox
                    Layout.fillWidth: true
                    model: langBox.langs
                    textRole: "text"
                    currentIndex: langBox.indexOf(langBox.langs, lib.lyricLang)
                    onActivated: lib.setLanguages(langBox.langs[currentIndex].value, lib.romanLang)
                }
                QQC2.Label { text: i18n("Romanize as") }
                QQC2.ComboBox {
                    id: romanLangBox
                    Layout.fillWidth: true
                    model: langBox.romans
                    textRole: "text"
                    currentIndex: langBox.indexOf(langBox.romans, lib.romanLang)
                    onActivated: lib.setLanguages(lib.lyricLang, langBox.romans[currentIndex].value)
                }
            }
            QQC2.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 0.9)
                text: i18n("Applies to this song at once, saved or not. The language also steers the lyrics search; the romanization shows the lines in Latin letters.")
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                QQC2.Button {
                    text: i18n("Get lyrics")
                    icon.name: "edit-find"
                    enabled: (lib.coverMode ? origTitle.text : titleField.text).trim() !== "" && !lib.busy
                    // unsaved edits in the box would be replaced: ask first
                    onClicked: root.dirty && editor.text.trim() !== "" ? confirmSearch.open() : root.searchNow()
                }
                QQC2.Button {
                    text: i18n("Start over")
                    enabled: !lib.busy
                    onClicked: { lib.startOver(); root.searchNow() }
                }
                QQC2.Button {
                    text: i18n("Load saved")
                    enabled: lib.hasSong
                    onClicked: { root.dirty = false; root.setText(lib.load(), false); root.loadWords() }
                }
                Kirigami.ContextualHelpButton { toolTipText: i18n("Get lyrics searches LRCLIB, NetEase, QQ Music and Kugou for the title and artist above and replaces the text (nothing is saved until you press Save). Press it again for the next best result; Start over goes back to the best one. For a remix or edit, a title like \"Alright by Kendrick Lamar, but ...\" finds the original song, stretched to the length of the song that is playing.") }
            }
            QQC2.Label {
                Layout.fillWidth: true
                text: lib.status
                visible: lib.status !== ""
                opacity: T.muted
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.topMargin: Kirigami.Units.smallSpacing
                QQC2.Label { text: i18n("Timing"); font.bold: true }
                Kirigami.ContextualHelpButton { toolTipText: i18n("Stretch: above 100% spreads the lines apart (the song is longer than the lyrics' version), below 100 packs them closer. Shift: positive moves lines later, negative earlier. From the selected line: click a line or select several in the text, then Onwards moves the first selected line and every line after it (for a song that drifts from that point), Selected only moves just the selected lines. Fit places the first and last line at the times you give and spreads the rest evenly (handy for remixes and edits).") }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                QQC2.Label { text: i18n("Stretch (%)") }
                QQC2.SpinBox { id: stretchSpin; from: 10; to: 400; value: 100; editable: true; Layout.fillWidth: true }
                QQC2.Button {
                    text: i18n("Apply")
                    enabled: root.timing.lines > 0 && stretchSpin.value !== 100
                    onClicked: { root.setText(lib.retime(editor.text, stretchSpin.value, 0), true); stretchSpin.value = 100 }
                }

                QQC2.Label { text: i18n("Shift all (s)") }
                SecondsSpinBox { id: shiftSpin; from: -6000; to: 6000; stepSize: 10; value: 0; Layout.fillWidth: true }
                QQC2.Button {
                    text: i18n("Apply")
                    enabled: root.timing.lines > 0 && shiftSpin.value !== 0
                    onClicked: { root.setText(lib.retime(editor.text, 100, shiftSpin.value * 10), true); shiftSpin.value = 0 }
                }

                QQC2.Label { text: i18n("From line (s)") }
                SecondsSpinBox { id: partSpin; from: -6000; to: 6000; stepSize: 10; value: 0; Layout.fillWidth: true }
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    QQC2.Button {
                        text: i18n("Onwards")
                        enabled: root.timing.lines > 0 && partSpin.value !== 0
                        onClicked: { root.setText(lib.shiftLines(editor.text, root.selFirst, -1, partSpin.value * 10), true); partSpin.value = 0 }
                    }
                    QQC2.Button {
                        text: i18n("Selected")
                        enabled: root.timing.lines > 0 && partSpin.value !== 0
                        onClicked: { root.setText(lib.shiftLines(editor.text, root.selFirst, root.selLast, partSpin.value * 10), true); partSpin.value = 0 }
                    }
                }

                QQC2.Label { text: i18n("Selected line at (s)") }
                SecondsSpinBox { id: lineSpin; from: 0; to: 720000; stepSize: 10; Layout.fillWidth: true }
                QQC2.Button {
                    text: i18n("Set")
                    enabled: editor.text.length > 0
                    onClicked: root.setText(lib.setLineTime(editor.text, root.selFirst, lineSpin.value / 100), true)
                }

                QQC2.Label { text: i18n("First (s)") }
                SecondsSpinBox { id: firstSpin; from: 0; to: 720000; stepSize: 100; Layout.fillWidth: true }
                Item { Layout.preferredWidth: 1 }

                QQC2.Label { text: i18n("Last (s)") }
                SecondsSpinBox { id: lastSpin; from: 0; to: 720000; stepSize: 100; Layout.fillWidth: true }
                QQC2.Button {
                    text: i18n("Fit")
                    enabled: root.timing.lines > 1 && lastSpin.value > firstSpin.value
                    onClicked: root.setText(lib.fit(editor.text, firstSpin.value / 100, lastSpin.value / 100), true)
                }
            }

            QQC2.Label { text: i18n("Library"); font.bold: true; Layout.topMargin: Kirigami.Units.smallSpacing }
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                QQC2.Button {
                    text: i18n("Save")
                    icon.name: "document-save"
                    enabled: lib.hasSong && editor.text.trim() !== ""
                    highlighted: root.dirty
                    onClicked: if (lib.save(editor.text, titleField.text, artistField.text, origTitle.text, origArtist.text, root.wordsJson())) root.dirty = false
                }
                QQC2.Button {
                    text: i18n("Remove")
                    icon.name: "edit-delete"
                    enabled: lib.saved
                    onClicked: lib.remove()
                }
                QQC2.Button {
                    text: i18n("No lyrics")
                    icon.name: "dialog-cancel"
                    enabled: lib.hasSong && !lib.ignored
                    onClicked: lib.ignoreSong()
                }
                Kirigami.ContextualHelpButton { toolTipText: i18n("Save keeps these lyrics for the song: they are used instead of anything the widget finds, and are kept when you rebuild. Remove deletes them. No lyrics puts the song on an ignore list so the widget stops looking it up (for a cover or edit that matches nothing); Get lyrics takes it off the list again, and saving your own lyrics shows them.") }
            }
            QQC2.Label {
                Layout.fillWidth: true
                opacity: T.muted
                elide: Text.ElideRight
                text: lib.ignored ? i18n("Lyrics are off for this song") : lib.saved ? i18n("This song is in your library") : i18n("Not in your library")
            }
            Item { Layout.fillHeight: true }
        }
    }
}
