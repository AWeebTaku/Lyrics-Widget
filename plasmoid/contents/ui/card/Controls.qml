import QtQuick
import org.kde.kirigami as Kirigami

// Previous, play / pause, next, and optionally shuffle and repeat, in one of six button looks:
// 0 glass, 1 soft, 2 outline, 3 tinted, 4 bare (icons only), 5 accent play (only play is filled)
Item {
    id: root
    property int dockStyle: 0
    property bool playing: false
    property bool showSkip: true
    property bool showShuffleRepeat: false
    property bool shuffle: false
    property string loop: "None"          // None, Track, Playlist
    property color accent: "#6a8cff"
    property color iconColor: "white"
    property string align: "center"       // "left", "center" or "right" in the space it is given
    signal previous()
    signal toggle()
    signal next()
    signal toggleShuffle()
    signal cycleLoop()

    // the buttons shrink to fit the width they are given (five buttons with shuffle and repeat need more than a narrow box has)
    // instead of spilling out of it
    readonly property int count: 1 + (showSkip ? 2 : 0) + (showShuffleRepeat ? 2 : 0)
    property real unit: 1                 // the Scale setting: the buttons are this much bigger than their usual 40 / 32 px (up to the box)
    readonly property real bigSide: Math.min(height, 40 * unit)
    readonly property real smallSide: Math.min(height, 32 * unit)
    readonly property real gap: 8 * unit
    readonly property real needed: bigSide + (count - 1) * (smallSide + gap)
    readonly property real fit: width > 0 && needed > width ? width / needed : 1

    implicitHeight: 36
    implicitWidth: 40 + (count - 1) * 40

    component Btn: Item {
        id: b
        property string icon
        property bool primary: false
        property bool active: false
        signal clicked()
        readonly property real size: (primary ? root.bigSide : root.smallSide) * root.fit
        // outer item is always the tallest button height so the Row centers smaller buttons on the play button
        width: size; height: root.bigSide * root.fit
        Rectangle {
            anchors.centerIn: parent
            width: b.size; height: b.size
            radius: width / 2
            visible: root.dockStyle !== 4 && !(root.dockStyle === 5 && !b.primary)
            color: root.dockStyle === 0 ? (ma.containsMouse ? "#40ffffff" : "#22ffffff")
                 : root.dockStyle === 1 ? (ma.containsMouse ? "#66000000" : "#40000000")
                 : root.dockStyle === 2 ? "transparent"
                 : root.dockStyle === 3 ? Qt.alpha(root.accent, ma.containsMouse ? 0.55 : 0.35)
                 : (b.primary ? root.accent : "transparent")
            border.width: root.dockStyle === 0 ? 1 : root.dockStyle === 2 ? 1.5 : 0
            border.color: root.dockStyle === 0 ? "#44ffffff" : root.iconColor
            opacity: root.dockStyle === 2 && !ma.containsMouse ? 0.8 : 1
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: b.size * 0.52; height: width
            source: b.icon
            color: root.dockStyle === 5 && b.primary ? "#101010" : b.active ? root.accent : root.iconColor
            opacity: ma.containsMouse || b.active || b.primary ? 1 : 0.85
        }
        // the clickable area is exactly the round button, not the taller box around it
        MouseArea { id: ma; anchors.centerIn: parent; width: b.size; height: b.size; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        x: root.align === "left" ? 0 : root.align === "right" ? parent.width - width : (parent.width - width) / 2
        spacing: root.gap * root.fit
        Btn { visible: root.showShuffleRepeat; icon: "media-playlist-shuffle"; active: root.shuffle; onClicked: root.toggleShuffle() }
        Btn { visible: root.showSkip; icon: "media-skip-backward"; onClicked: root.previous() }
        Btn { primary: true; icon: root.playing ? "media-playback-pause" : "media-playback-start"; onClicked: root.toggle() }
        Btn { visible: root.showSkip; icon: "media-skip-forward"; onClicked: root.next() }
        Btn { visible: root.showShuffleRepeat; icon: root.loop === "Track" ? "media-playlist-repeat-song" : "media-playlist-repeat"; active: root.loop !== "None"; onClicked: root.cycleLoop() }
    }
}
