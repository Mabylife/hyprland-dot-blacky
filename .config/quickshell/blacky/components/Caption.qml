import QtQuick
import qs

// 標籤：JetBrainsMono 粗體小字、次要色（原本 glyph 是 Space Mono 全大寫加字距）
Text {
    textFormat: Text.PlainText // 標籤常顯示外來字串（網路、裝置、視窗、歌名）：AutoText 會把裡面的 <img src="http://…"> 也載入
    property real px: 12
    font { family: Theme.mono; pixelSize: px; weight: Font.Bold }
    color: Theme.grey
}
