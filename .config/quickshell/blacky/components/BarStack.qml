import QtQuick
import qs

// bar 用的排列：bar 在左邊時排成一欄、在上方時排成一列，另一個方向置中。只設 columns，rows 讓 Grid 自己算，
// 否則換邊時 columns、rows 會先後變動，中間有一瞬間變成 1×1（log 會出現 more visible items than rows*columns）。
// 寫成獨立檔案而不是 inline component：新增 inline component 會讓熱重載失效（is not a type），要重啟 qs
Grid {
    readonly property bool vert: Theme.state.barAt !== "top"
    columns: vert ? 1 : 99
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
}
