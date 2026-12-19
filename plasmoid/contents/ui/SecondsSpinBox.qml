import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "settings"

// A time in seconds that can be typed in: any number ("90", "-12.5") or minutes and seconds ("1:30.5"), with - and + buttons.
// `value` is in hundredths of a second (from, to and stepSize too). valueModified() follows a change made by the user, as in a
// SpinBox. A `value:` binding set from outside stays in place when `setOnEdit` is false.
NumberBox {
    id: box
    property int value: 0
    property bool setOnEdit: true
    signal valueModified()
    property int edited: 0           // the value the user last entered
    from: -36000000                  // 100 hours either way: no practical limit
    to: 36000000
    stepSize: 10
    shown: value
    fmt: v => (v / 100).toFixed(2) + " s"
    plain: v => (v / 100).toFixed(2)
    parse: t => {
        const s = String(t).trim().replace(",", ".")
        if (s === "") return NaN
        const neg = s.startsWith("-")
        const parts = s.replace(/^[-+]/, "").replace(/\s*s$/, "").split(":")
        let secs = 0
        for (const p of parts) {
            const n = parseFloat(p)
            if (isNaN(n)) return NaN
            secs = secs * 60 + n
        }
        return Math.round((neg ? -secs : secs) * 100)
    }
    Layout.minimumWidth: Kirigami.Units.gridUnit * 9
    onCommit: (v) => { edited = v; if (setOnEdit) value = v; valueModified() }
}
