import QtQuick
import qs

// 標籤：JetBrainsMono 粗體小字、次要色（原本 glyph 是 Space Mono 全大寫加字距）
Text {
    textFormat: Text.PlainText // в подписях чужие строки (сети, устройства, окна, треки): AutoText грузил бы из них <img src="http://…">
    property real px: 12
    font { family: Theme.mono; pixelSize: px; weight: Font.Bold }
    color: Theme.grey
}
