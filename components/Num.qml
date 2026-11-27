import QtQuick
import qs

// 數字與短字：JetBrainsMono 粗體（原本 glyph 是 Doto 點陣字）
Text {
    textFormat: Text.PlainText
    readonly property real lead: -0.12 * font.pixelSize
    font { family: Theme.dot; pixelSize: 44; weight: Font.Bold }
    topPadding: lead
    bottomPadding: lead
    color: Theme.fg
}
