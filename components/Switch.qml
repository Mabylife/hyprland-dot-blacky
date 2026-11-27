import QtQuick
import qs

// 開關：開是強調色實心膠囊＋深色圓點，關是淡色外框。用在 Wi-Fi／藍牙、音訊選單
Rectangle {
    id: s
    property bool on
    signal toggled

    width: 52; height: 30; radius: 15
    color: on ? Theme.accent : Theme.clear(Theme.accent)
    border { width: on ? 0 : 1.5; color: Theme.mute }
    Behavior on color { ColorAnimation { duration: Theme.t } }
    Rectangle {
        width: 22; height: 22; radius: 11
        anchors.verticalCenter: parent.verticalCenter
        x: s.on ? parent.width - width - 4 : 4
        color: s.on ? Theme.on(Theme.accent) : Theme.mute
        Behavior on x { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: s.toggled() }
}
