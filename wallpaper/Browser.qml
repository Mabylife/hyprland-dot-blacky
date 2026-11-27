pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel
import QtQuick.Effects
import qs

// 桌布抽屜的內容（取自 ~/Projects/custom_quickshells/wallpaper_picker/shell.qml，橫向底部列改成直向）。
// 每次打開抽屜才建立、關掉就釋放，所以啟動流程和原本「每次開新程序」一樣。
// 鍵盤：上下選、Enter 套用、→ 進入右邊的色票選 source color（上下選、Enter 套用、Shift+Enter 套用並記住、← 或 Esc 退回）、
// 直接打字搜尋（Backspace 刪字、Esc 先清搜尋再關）、Del 停用這張、Ctrl+Z 復原。
// 滑鼠：點卡片選它、再點一次套用；點選中那張的色票直接用那個顏色套用；滾輪捲動
Item {
    id: win

    signal closeRequested

    readonly property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/wallpapers"
    readonly property string symlinkPath: Quickshell.env("HOME") + "/.config/hypr/current_wallpaper"
    // 停用的桌布搬去這裡。刻意和 wp-cull.sh 的 _rejected/ 分開：
    // _rejected 是機器判斷（解析度不足、內容重複），_disabled 是人為判斷。
    // optimize / cull / wp-name 三個腳本都只掃頂層，搬進來就自動退出所有流程
    readonly property string disabledDir: wallpaperDir + "/_disabled"

    // ── 版面 ──
    readonly property real pad: Theme.panelPad
    // 三段一樣寬的內距（左邊緣、縮圖到色票、色票到右邊緣）＋ 色票欄（38，見 WallpaperCard 的 slot）
    readonly property real imageWidth: width - 3 * pad - 38
    readonly property real imageHeight: Math.round(imageWidth * 9 / 16)
    // 選中的外框往外 6，上下要留空間才不會被 clip 切到
    readonly property real overflowPad: 12
    // 卡片自然高度（不含 overflowPad）：圖、間距、檔名
    readonly property real cardBody: imageHeight + 12 + refText.height
    readonly property real cardHeight: cardBody + 2 * overflowPad

    property bool busy: false // 套用中：鎖住輸入，直到行程結束才關

    // ── 資料 ──
    // entries 是全庫快照，visibleEntries 是過濾＋重排後的結果。
    // 不要把這兩個改名叫 data：Item 本身就有 data，會被無聲吃掉
    property var entries: []        // [{name, size, path}]
    property var visibleEntries: [] // ListView 真正吃的東西
    property string query: ""
    readonly property bool searching: query.length > 0
    // 目前停在哪張（用路徑記，因為 index 會隨過濾重排）。清單被過濾到空時不能更新它
    property string anchorPath: ""
    property string searchOrigin: "" // 進入搜尋前停在哪張；搜尋結束回到這裡
    property var undoStack: []       // 停用過的 {from, to, name}，Ctrl+Z 一次退一筆

    // ── 啟動流程：optimizing → colors → thumbs → outlines → loading → ready ──
    // outlines：幫換桌布的轉場（wallfx/）把每張的角色去背，一張幾秒，只有新桌布要做
    // 每個階段沒工作就立刻跳過，全熱的情況幾百毫秒直接到 ready，進度條不出現
    property string phase: "optimizing"
    property int libraryTotal: 0
    property int optimizeDone: 0
    property int optimizeTotal: 0
    property int cardsPending: 0
    property int outlineDone: 0
    property int outlineTotal: 0

    // 分母一律是圖庫總張數；已經在快取裡的一開始就算完成
    readonly property int phaseDone: {
        switch (phase) {
        case "optimizing": return libraryTotal - optimizeTotal + optimizeDone;
        case "colors": return libraryTotal - colorCache.totalWork + colorCache.completed;
        case "thumbs": return libraryTotal - thumbCache.totalWork + thumbCache.completed;
        case "outlines": return libraryTotal - outlineTotal + outlineDone;
        case "loading": return libraryTotal - cardsPending;
        }
        return libraryTotal;
    }
    readonly property int phaseRemaining: libraryTotal - phaseDone
    readonly property bool showLoading: phase !== "ready" && phaseRemaining > 0
    readonly property string phaseLabel: ({ optimizing: "Optimizing wallpapers", colors: "Getting colors", thumbs: "Making thumbnails", outlines: "Cutting out characters", loading: "Loading wallpapers" })[phase] ?? ""

    // 每一步都要先確認該階段「掃描過了」：掃描之前 totalWork 是 0、working 也是 false，會誤判成沒工作
    function advancePhase() {
        if (phase === "colors" && colorCache.scanned && !colorCache.working) {
            phase = "thumbs";
            thumbCache.start();
            advancePhase(); // thumbs 可能也沒工作，直接往下
            return;
        }
        if (phase === "thumbs" && thumbCache.scanned && !thumbCache.working) {
            phase = "outlines";
            outlineProc.running = true; // 跑完（onExited）才往 loading 走
        }
    }

    property bool needsInitialIndex: true // 只在打開時定位一次
    property string currentWallpaper: ""
    property bool symlinkResolved: false  // symlink 讀完（成功或失敗）才算數

    function hasWallpapers() { return visibleEntries.length > 0; }
    function entryAt(i) { return (i >= 0 && i < visibleEntries.length) ? visibleEntries[i] : null; }

    // 不帶動畫地移動選取：換清單時捲動動畫只會變成一團亂滑
    function jumpTo(idx) {
        const d = lv.highlightMoveDuration;
        lv.highlightMoveDuration = 0;
        lv.currentIndex = idx;
        lv.highlightMoveDuration = d;
    }

    // ── 搜尋：搜尋中換字保留正在看的那張，搜尋結束回到起點 ──
    function setQuery(q) {
        if (q === query) return;
        if (query === "" && q !== "") {
            const e = entryAt(lv.currentIndex);
            searchOrigin = e ? e.path : "";
        }
        const back = q === "" ? searchOrigin : "";
        query = q;
        refilter(back);
        if (q === "") searchOrigin = "";
    }

    // 指派新陣列給 model 會同步把 currentIndex 打回 0，所以先記下目前這張，換完再找回去。
    // 找不到（被濾掉了）就落在第 0 筆，那是分數最高的
    function refilter(preferPath) {
        const prev = entryAt(lv.currentIndex);
        if (prev) anchorPath = prev.path;
        visibleEntries = Search.filter(entries, query);
        const want = preferPath ? preferPath : anchorPath;
        let idx = 0;
        if (want !== "") {
            const i = visibleEntries.findIndex(e => e.path === want);
            if (i >= 0) idx = i;
        }
        jumpTo(idx);
    }

    // ── 停用（Del）：mv 到 _disabled，同分割區是原子操作 ──
    function disableCurrent() {
        if (busy || !hasWallpapers()) return;
        const e = entryAt(lv.currentIndex);
        if (!e) return;
        const keep = lv.currentIndex;
        entries = entries.filter(x => x.path !== e.path);
        anchorPath = ""; // 這張沒了，不要再拿它當錨
        refilter();
        jumpTo(Math.min(keep, visibleEntries.length - 1));
        const now = entryAt(lv.currentIndex);
        if (now) anchorPath = now.path;

        disableProc.srcPath = e.path;
        disableProc.command = ["sh", "-c", 'mkdir -p "$1" || exit 1; b=$(basename "$2"); d="$1/$b"; n=2; while [ -e "$d" ]; do d="$1/${b%.*}-$n.${b##*.}"; n=$((n+1)); done; mv "$2" "$d" && printf %s "$d"', "_", disabledDir, e.path];
        disableProc.running = true;
        showToast("disabled · " + e.name.replace(/\.[^.]+$/, ""));
    }

    function undoDisable() {
        if (busy || undoStack.length === 0) return;
        const last = undoStack[undoStack.length - 1];
        undoStack = undoStack.slice(0, -1);
        // 搬回來之後靠目錄監看把卡片放回清單
        undoProc.command = ["mv", last.to, last.from];
        undoProc.running = true;
        showToast("restored · " + last.name.replace(/\.[^.]+$/, ""));
    }

    function showToast(msg) { hud.toast = msg; toastTimer.restart(); }

    // 打開時停在目前套用的那張；找不到就停中間
    function applyInitialIndex() {
        if (!needsInitialIndex || visibleEntries.length === 0 || !symlinkResolved) return;
        let idx = visibleEntries.findIndex(e => e.path === currentWallpaper);
        if (idx < 0) idx = Math.floor(visibleEntries.length / 2);
        jumpTo(idx);
        anchorPath = visibleEntries[idx].path;
        needsInitialIndex = false;
    }

    function applyWallpaper(sourceIndex, remember) {
        if (busy || !hasWallpapers()) return;
        const e = entryAt(lv.currentIndex);
        if (!e) return;
        if (remember) colorCache.setPreferred(colorCache.keyOf(e.name, e.size), sourceIndex);
        busy = true;
        applyProc.command = ["matugen", "image", e.path, "--source-color-index", String(sourceIndex)];
        linkProc.command = ["ln", "-sf", e.path, symlinkPath];
        applyProc.running = true;
    }
    function applyCurrent() {
        const e = entryAt(lv.currentIndex);
        if (e) applyWallpaper(colorCache.indexFor(colorCache.keyOf(e.name, e.size)), false);
    }

    // ── 第二層：選 source color。就在選中卡片右邊那排色票上選，不另外開面板 ──
    property bool picking: false
    property int pickIndex: 0
    function openPicker() {
        if (busy || !hasWallpapers()) return;
        const e = entryAt(lv.currentIndex);
        if (!e) return;
        const key = colorCache.keyOf(e.name, e.size);
        if (colorCache.colorsFor(key).length === 0) return;
        pickIndex = colorCache.indexFor(key);
        picking = true;
    }
    function closePicker() { picking = false; }

    function quit() {
        colorCache.flush(); // 沒寫出去的偏好設定要先落地
        closeRequested();
    }
    Component.onDestruction: colorCache.flush()
    Component.onCompleted: lv.forceActiveFocus() // 打開就能打字、按方向鍵

    ColorCache {
        id: colorCache
        onWorkingChanged: win.advancePhase()
    }
    ThumbCache {
        id: thumbCache
        onWorkingChanged: win.advancePhase()
    }

    // 只為了量檔名文字的高度，設定必須和 WallpaperCard 裡的檔名一致
    Text { id: refText; visible: false; text: "Ag"; font { family: Theme.ui; pixelSize: 13 } }

    // loading 階段：等畫面上的卡片把縮圖載完，避免剛打開時閃一下才出圖
    Timer {
        id: loadWatch
        interval: 50
        repeat: true
        property int ticks: 0
        onRunningChanged: if (running) ticks = 0
        onTriggered: {
            ticks += 1;
            let pending = 0;
            const lo = Math.max(0, lv.currentIndex - 6);
            const hi = Math.min(win.visibleEntries.length - 1, lv.currentIndex + 6);
            for (let i = lo; i <= hi; i++) {
                const it = lv.itemAtIndex(i);
                if (it && !it.imageReady) pending += 1;
            }
            win.cardsPending = pending;
            if (pending === 0 || ticks > 40) { // 2 秒還沒好就別等了
                win.cardsPending = 0;
                win.phase = "ready";
                stop();
            }
        }
    }

    // ── 先跑最佳化腳本：它可能改檔名（.png → .jpg），一定要跑完才能掃資料夾 ──
    Process {
        command: [Quickshell.env("HOME") + "/.config/hypr/scripts/wp-optimize.sh", "--porcelain"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ");
                if (p[0] === "FILES") win.libraryTotal = parseInt(p[1], 10) || 0;
                else if (p[0] === "TOTAL") win.optimizeTotal = parseInt(p[1], 10) || 0;
                else if (p[0] === "PROGRESS") win.optimizeDone = parseInt(p[1], 10) || 0;
            }
        }
        // 成功失敗都要往下走，不然畫面永遠卡在載入；推進 phase 的邏輯在 folder 的 onCountChanged
        onExited: { win.optimizeDone = win.optimizeTotal; folder.folder = "file://" + win.wallpaperDir; }
    }

    // ── outlines：wallfx.py warm 一次處理全部（模型只載入一次），協定同 wp-optimize.sh ──
    // 沒裝去背（wallfx.py instalar）時它回 TOTAL 0 馬上結束，這階段等於不存在
    Process {
        id: outlineProc
        command: ["nice", "-n", "10", "python3", Quickshell.shellPath("wallfx/wallfx.py"), "warm", win.wallpaperDir, "--porcelain"]
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ");
                if (p[0] === "TOTAL") win.outlineTotal = parseInt(p[1], 10) || 0;
                else if (p[0] === "PROGRESS") win.outlineDone = parseInt(p[1], 10) || 0;
            }
        }
        // 成功失敗都要往下走，不然抽屜卡在進度條
        onExited: {
            win.outlineDone = win.outlineTotal;
            if (win.phase === "outlines") { win.phase = "loading"; loadWatch.restart(); }
        }
    }

    // ── 讀 symlink 找出目前的桌布 ──
    Process {
        command: ["readlink", "-f", win.symlinkPath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { win.currentWallpaper = this.text.trim(); win.symlinkResolved = true; win.applyInitialIndex(); }
        }
        onExited: { win.symlinkResolved = true; win.applyInitialIndex(); }
    }

    Process {
        id: applyProc
        onExited: code => { if (code === 0) linkProc.running = true; else win.quit(); } // 失敗也要關，不然會鎖在 busy
    }
    Process {
        id: linkProc
        onExited: win.quit()
    }

    // 搬到 _disabled。成功才推進 undo stack，失敗就不該給一個復原不了的 Ctrl+Z
    Process {
        id: disableProc
        property string srcPath: ""
        property string dstPath: ""
        stdout: StdioCollector { onStreamFinished: disableProc.dstPath = this.text.trim() }
        onExited: code => {
            if (code === 0 && dstPath !== "") win.undoStack = win.undoStack.concat([{ from: srcPath, to: dstPath, name: srcPath.split("/").pop() }]);
            else win.showToast("disable failed");
        }
    }
    Process {
        id: undoProc
        onExited: code => { if (code !== 0) win.showToast("undo failed"); }
    }
    Timer { id: toastTimer; interval: 2000; onTriggered: hud.toast = "" }

    FolderListModel {
        id: folder
        // folder 由最佳化腳本跑完才設定
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.gif"]
        showDirs: false
        sortField: FolderListModel.Time
        onCountChanged: {
            const files = [];
            for (let i = 0; i < count; i++)
                files.push({ name: get(i, "fileName"), size: get(i, "fileSize"), path: get(i, "filePath") });
            // 取色、縮圖一定要拿全庫：進度條的分母和快取的完整性都靠它
            win.entries = files;
            colorCache.scan(files);
            thumbCache.scan(files);
            win.refilter();
            win.applyInitialIndex();
            win.libraryTotal = count;
            if (count === 0) win.phase = "ready";
            else if (win.phase === "optimizing") {
                win.phase = "colors";
                colorCache.start();
                win.advancePhase();
            }
        }
    }

    ListView {
        id: lv
        anchors.fill: parent
        clip: true
        focus: true
        preferredHighlightBegin: (height - win.cardHeight) / 2
        preferredHighlightEnd: preferredHighlightBegin + win.cardHeight
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: 400
        displayMarginBeginning: 200
        displayMarginEnd: 200
        model: win.visibleEntries
        opacity: win.showLoading ? 0 : 1
        onCurrentIndexChanged: win.picking = false // 換張就離開選色

        // 上下緣漸隱：只有那一側還有東西時才淡出（照 Caelestia 的 VerticalFadeListView，
        // 也就是 iOS 捲動邊緣、CSS mask-image 漸層的做法）
        readonly property real fade: 72 / Math.max(1, height)
        property real topFade: visibleArea.yPosition > 0.001 ? 0 : 1
        property real bottomFade: visibleArea.yPosition + visibleArea.heightRatio < 0.999 ? 0 : 1
        Behavior on topFade { NumberAnimation { duration: 300 } }
        Behavior on bottomFade { NumberAnimation { duration: 300 } }
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSpreadAtMin: 1
            maskThresholdMin: 0.5
            maskSource: fadeMask
            Rectangle {
                id: fadeMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(0, 0, 0, lv.topFade) }
                    GradientStop { position: lv.fade; color: "black" }
                    GradientStop { position: 1 - lv.fade; color: "black" }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, lv.bottomFade) }
                }
            }
        }
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.InOutCubic } }

        Keys.onPressed: event => {
            const k = event.key;
            event.accepted = true;
            if (win.busy) return; // 套用中：吃掉所有按鍵，等行程跑完自己關

            // 選色中：上下選、Enter 套用（Shift 記住）、← 或 Esc 退回
            if (win.picking) {
                const e = win.entryAt(lv.currentIndex);
                const n = e ? colorCache.colorsFor(colorCache.keyOf(e.name, e.size)).length : 0;
                if (k === Qt.Key_Up) win.pickIndex = Math.max(0, win.pickIndex - 1);
                else if (k === Qt.Key_Down) win.pickIndex = Math.min(n - 1, win.pickIndex + 1);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                    win.applyWallpaper(win.pickIndex, (event.modifiers & Qt.ShiftModifier) !== 0);
                    win.closePicker();
                } else if (k === Qt.Key_Escape || k === Qt.Key_Left) win.closePicker();
                return;
            }
            // 進度條還在跑：只收 Esc
            if (win.showLoading) { if (k === Qt.Key_Escape) win.quit(); return; }

            if (k === Qt.Key_Escape) { if (win.searching) win.setQuery(""); else win.quit(); return; } // 先清搜尋，沒有才關
            if (k === Qt.Key_Return || k === Qt.Key_Enter) { win.applyCurrent(); return; }
            if (k === Qt.Key_Right) { win.openPicker(); return; }
            if (k === Qt.Key_Delete) { win.disableCurrent(); return; }
            if (k === Qt.Key_Z && (event.modifiers & Qt.ControlModifier)) { win.undoDisable(); return; }
            if (k === Qt.Key_Backspace) { win.setQuery(win.query.slice(0, -1)); return; }
            if (k === Qt.Key_Up || k === Qt.Key_Down) { event.accepted = false; return; } // 交給 ListView 內建的導航

            // 打字即搜尋：控制字元（Enter、Backspace、Esc）都 < 0x20，自然被擋掉；Ctrl 組合鍵也排除
            const ch = event.text;
            if (win.entries.length > 0 && !(event.modifiers & Qt.ControlModifier) && ch.length === 1 && ch.charCodeAt(0) >= 0x20 && ch.charCodeAt(0) !== 0x7f)
                win.setQuery(win.query + ch);
            else event.accepted = false;
        }

        delegate: WallpaperCard {
            id: card
            required property var modelData
            required property int index
            sideInset: win.pad
            topInset: win.overflowPad
            imageWidth: win.imageWidth
            imageHeight: win.imageHeight
            isSelected: index === lv.currentIndex
            filename: modelData.name
            fileurl: thumbCache.urlFor(modelData.name, modelData.size, modelData.path)
            colors: colorCache.colorsFor(colorCache.keyOf(modelData.name, modelData.size))
            preferredIndex: colorCache.indexFor(colorCache.keyOf(modelData.name, modelData.size))
            picking: win.picking && isSelected
            pickIndex: win.pickIndex
            // 選色時其他卡片退到背景
            opacity: win.picking && !isSelected ? 0.35 : 1
            Behavior on opacity { NumberAnimation { duration: 200 } }
            onSwatchTapped: i => win.applyWallpaper(i, false)
            // 點別張：選它；點選中的那張：套用
            onTapped: { if (win.busy) return; if (isSelected) win.applyCurrent(); else lv.currentIndex = index; }
        }
    }

    LoadingBar {
        anchors.fill: parent
        active: win.showLoading
        progress: win.libraryTotal > 0 ? win.phaseDone / win.libraryTotal : 0
        label: `${win.phaseLabel} (${win.phaseDone}/${win.libraryTotal})`
    }

    SearchHud {
        id: hud
        anchors.fill: parent
        query: win.showLoading ? "" : win.query
        matchCount: win.visibleEntries.length
        totalCount: win.entries.length
    }
}
