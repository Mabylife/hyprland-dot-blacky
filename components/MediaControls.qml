import QtQuick
import qs
import qs.services

// назад · play (красный круг — «живое») · вперёд
Row {
    id: root

    property real size: 22
    property real play: 52

    spacing: root.size * 0.3

    // 圓形回饋區比圖示大一圈，比較好點
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: root.size * 1.9; height: width; radius: width / 2
        color: "transparent"
        Icon { anchors.centerIn: parent; text: "\u{F04AE}"; font.pixelSize: root.size; color: Media.player?.canGoPrevious ? Theme.fg : Theme.mute }
        TapHandler { onTapped: Media.player?.previous() }
        StateLayer { visible: !!Media.player?.canGoPrevious }
    }
    Rectangle {
        width: root.play
        height: root.play
        radius: root.play / 2
        color: Theme.accent
        Icon { anchors.centerIn: parent; text: Media.playing ? "\u{F03E4}" : "\u{F040A}"; color: Theme.on(Theme.accent); font.pixelSize: root.play * 0.46 }
        TapHandler { onTapped: Media.player?.togglePlaying() }
        StateLayer { tint: Theme.on(Theme.accent) }
    }
    // 圓形回饋區比圖示大一圈，比較好點
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: root.size * 1.9; height: width; radius: width / 2
        color: "transparent"
        Icon { anchors.centerIn: parent; text: "\u{F04AD}"; font.pixelSize: root.size; color: Media.player?.canGoNext ? Theme.fg : Theme.mute }
        TapHandler { onTapped: Media.player?.next() }
        StateLayer { visible: !!Media.player?.canGoNext }
    }
}
