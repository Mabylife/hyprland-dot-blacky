import QtQuick
import qs

// 以 1920×1080 設計稿像素為單位的畫布：撐滿父元件，裡面的尺寸都照設計稿量
Item {
    width: parent.width / Theme.s
    height: parent.height / Theme.s
    scale: Theme.s
    transformOrigin: Item.TopLeft
}
