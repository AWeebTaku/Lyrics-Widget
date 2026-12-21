import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "whatsnew.js" as Notes
import "tokens.js" as T

// About: the version, the links, what is new, and a button that asks GitHub whether a newer release exists.
// Nothing is sent until the button is pressed, and the request carries nothing about you or your songs (a plain GET of the
// latest release's public page).
ColumnLayout {
    id: about
    readonly property string repo: "AWeebTaku/Lyrics-Widget"
    readonly property string version: Plasmoid.metaData && Plasmoid.metaData.version ? Plasmoid.metaData.version : Notes.releases[0].version
    spacing: Kirigami.Units.largeSpacing

    // ---- the update check: "idle", "checking", "latest", "newer", "failed"
    property string state: "idle"
    property string newest: ""
    property string newestUrl: "https://github.com/" + repo + "/releases/latest"
    function older(a, b) {          // is version a older than b? ("3.1.0" < "3.2.0")
        const x = String(a).split(".").map(Number), y = String(b).split(".").map(Number)
        for (let i = 0; i < Math.max(x.length, y.length); ++i) {
            const p = x[i] || 0, q = y[i] || 0
            if (p !== q) return p < q
        }
        return false
    }
    function check() {
        state = "checking"
        const req = new XMLHttpRequest()
        req.open("GET", "https://api.github.com/repos/" + repo + "/releases/latest")
        req.setRequestHeader("Accept", "application/vnd.github+json")
        req.onreadystatechange = () => {
            if (req.readyState !== XMLHttpRequest.DONE) return
            try {
                if (req.status !== 200) throw new Error("status " + req.status)
                const r = JSON.parse(req.responseText)
                newest = String(r.tag_name || "").replace(/^v/, "")
                if (r.html_url) newestUrl = r.html_url
                state = newest === "" ? "failed" : older(version, newest) ? "newer" : "latest"
            } catch (e) {
                state = "failed"
            }
        }
        req.send()
    }

    // ---- who and what
    RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Icon { source: "org.lyricwidget"; fallback: "audio-x-generic"; implicitWidth: Kirigami.Units.iconSizes.huge; implicitHeight: implicitWidth }
        ColumnLayout {
            spacing: 0
            QQC2.Label { text: i18n("Lyric Widget"); font.weight: Font.DemiBold; font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * T.titleScale) }
            QQC2.Label { text: i18n("Version %1", about.version); opacity: T.muted }
            QQC2.Label { text: i18n("Synced lyrics, an audio visualizer and a media card."); opacity: T.muted; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
    }

    // ---- updates
    Kirigami.Separator { Layout.fillWidth: true }
    QQC2.Label { text: i18n("Updates"); font.weight: Font.DemiBold }
    RowLayout {
        spacing: Kirigami.Units.largeSpacing
        QQC2.Button {
            icon.name: "view-refresh"
            text: about.state === "checking" ? i18n("Checking…") : i18n("Check for updates")
            enabled: about.state !== "checking"
            onClicked: about.check()
        }
        QQC2.Label {
            visible: about.state !== "idle" && about.state !== "checking"
            text: about.state === "latest" ? i18n("You have the newest version.")
                : about.state === "newer" ? i18n("Version %1 is out.", about.newest)
                : i18n("Could not reach GitHub.")
            font.weight: about.state === "newer" ? Font.DemiBold : Font.Normal
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
        QQC2.Button {
            visible: about.state === "newer"
            icon.name: "download"
            text: i18n("Open the release")
            onClicked: Qt.openUrlExternally(about.newestUrl)
        }
    }
    QQC2.Label {
        text: i18n("Only checks when you press the button. Nothing about you or your songs is sent.")
        opacity: T.muted; wrapMode: Text.WordWrap; Layout.fillWidth: true
        font: Kirigami.Theme.smallFont
    }
    QQC2.Label {
        visible: about.state === "newer"
        text: i18n("To update, run the installer again: lyric-widget.sh install")
        opacity: T.muted; wrapMode: Text.WordWrap; Layout.fillWidth: true
        font: Kirigami.Theme.smallFont
    }

    // ---- what is new
    Kirigami.Separator { Layout.fillWidth: true }
    QQC2.Label { text: i18n("What is new"); font.weight: Font.DemiBold }
    Repeater {
        model: Notes.releases
        ColumnLayout {
            required property var modelData
            required property int index
            Layout.fillWidth: true
            spacing: 2
            QQC2.Label {
                text: i18n("Version %1", modelData.version) + (modelData.version === about.version ? i18n("  (this one)") : "")
                font.weight: Font.DemiBold
                opacity: index === 0 ? 1 : T.muted
            }
            Repeater {
                model: modelData.notes
                QQC2.Label {
                    required property string modelData
                    text: "•  " + modelData
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    opacity: T.muted
                }
            }
        }
    }

    // ---- links and details
    Kirigami.Separator { Layout.fillWidth: true }
    Flow {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        QQC2.Button { icon.name: "internet-services"; text: i18n("Project page"); onClicked: Qt.openUrlExternally("https://github.com/" + about.repo) }
        QQC2.Button { icon.name: "view-list-text"; text: i18n("All releases"); onClicked: Qt.openUrlExternally("https://github.com/" + about.repo + "/releases") }
        QQC2.Button { icon.name: "tools-report-bug"; text: i18n("Report a problem"); onClicked: Qt.openUrlExternally("https://github.com/" + about.repo + "/issues") }
    }
    QQC2.Label {
        text: i18n("Made by Adu. Free software, GPL-3.0.")
        opacity: T.muted
        font: Kirigami.Theme.smallFont
    }
}
