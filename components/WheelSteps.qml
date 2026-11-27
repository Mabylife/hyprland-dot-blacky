import QtQuick

// 滾輪一格一格算：每 120 度角送一次 notch(±1)。高精度滾輪一格會送好幾次 15，所以累積起來，不然一格會跳 8 步。
// 用 MouseArea 而不是 WheelHandler：WheelHandler 在 bar 膠囊上收不到滾輪（它還會比對視窗幾何），MouseArea 收得到。
// 不接觸控板捲動（scrollGestureEnabled）：滑動不會觸發；點擊和滑過照常穿透
MouseArea {
    signal notch(int d) // +1＝滾輪往前推
    property real acc: 0
    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    scrollGestureEnabled: false
    onWheel: e => {
        const dy = (e.inverted ? -1 : 1) * (e.angleDelta.y || e.angleDelta.x); // 自然捲動也一樣：往前推一律算 +1
        if (acc * dy < 0) acc = 0; // 一格還沒滾完就反向：剩下的不算
        acc += dy;
        while (Math.abs(acc) >= 120) {
            notch(Math.sign(acc));
            acc -= Math.sign(acc) * 120;
        }
    }
}
