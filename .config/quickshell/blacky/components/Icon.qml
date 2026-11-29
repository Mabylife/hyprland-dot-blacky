import QtQuick
import qs

// Nerd Font 字元（Material Design 圖示）。行高收成 1em（Nerd Font 原本是 1.32em）
Text {
    readonly property real lead: -0.16 * font.pixelSize
    font { family: Theme.nf; pixelSize: 19 }
    topPadding: lead
    bottomPadding: lead
    color: Theme.fg
}
