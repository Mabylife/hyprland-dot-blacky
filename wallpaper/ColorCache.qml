// 取自 ~/Projects/custom_quickshells/wallpaper_picker/Colors.qml：原本是 Singleton，這裡改成每次打開抽屜才建立（關掉就釋放），
// 行為和原本「每按一次 Super+W 開一個新程序」一樣
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property var table: ({})
    property var pending: []

    // matugen 版本。"" = 還沒問到，問到之前不能 scan。
    property string version: ""
    // 同時跑幾個 matugen。調高比較快但畫面會卡，調低比較順。
    readonly property int concurrency: 6
    // 檔案清單先存著，等版本問到才真的過濾。
    property var files: []
    property bool scanned: false    // pending 算過了沒。沒有這個就無法分辨「沒工作」和「還沒開始算」

    // ── 讀取快取（同步，避免和 scan 競態）──
    FileView {
        id: fv
        path: "/home/mabylife/.cache/wallpaper-picker/colors.json"
        blockLoading: true
        blockWrites: true        // 同步寫入，關抽屜時才不會把寫到一半的存檔砍掉
        atomicWrites: true       // 先寫暫存再 rename，中斷不會留下半個檔案
        printErrors: false
        JsonAdapter {
            id: ad
            property var entries: ({})
        }

        Component.onCompleted: {
            fv.text();
            root.table = ad.entries;
        }
    }

    // ── 問 matugen 版本 ──
    Process {
        id: versionProc
        command: ["matugen", "--version"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/(\d+\.\d+\.\d+)/);
                root.version = m ? m[1] : "unknown";
            }
        }
        // 問不到也要放行，不然永遠不會 scan
        onExited: (code, status) => {
            if (root.version === "")
                root.version = "unknown";
            console.log("matugen 版本 =", root.version);
            root.tryScan();
        }
    }

    Timer {
        id: saveTimer
        interval: 500
        onTriggered: root.save()
    }

    function save() {
        saveTimer.stop();
        ad.entries = root.table;
        fv.writeAdapter();
    }

    // 結束前一定要叫這個。debounce 還沒到期就關掉抽屜的話，
    // 使用者剛按的 Shift+Enter 會安靜地不見。
    function flush() {
        if (saveTimer.running)
            root.save();
    }

    function keyOf(name, size) {
        return name + "|" + size;
    }

    function indexFor(key) {
        const e = root.table[key];
        if (!e || e.preferredIndex === undefined)
            return 0;
        // 候選數量可能變少，越界就退回 0
        const n = e.colors ? e.colors.length : 0;
        return (e.preferredIndex < n) ? e.preferredIndex : 0;
    }

    function colorsFor(key) {
        const e = root.table[key];
        return (e && e.colors) ? e.colors : [];
    }

    // 這一筆需要重算嗎？沒資料、或是別的 matugen 版本算的 → 要
    function isStale(name, size) {
        const e = root.table[root.keyOf(name, size)];
        return !e || e.matugenVersion !== root.version;
    }

    function put(key, colors) {
        const hexes = Array.from(colors).map(c => c.toString());
        const old = root.table[key];

        // 顏色和上次一樣就保留使用者設定的 preferredIndex，不一樣就重設
        const same = old && old.colors && old.colors.length === hexes.length && Array.from(old.colors).every((c, i) => c === hexes[i]);
        const preferredIndex = same ? (old.preferredIndex !== undefined ? old.preferredIndex : 0) : 0;

        const fresh = Object.assign({}, root.table);
        fresh[key] = {
            colors: hexes,
            preferredIndex: preferredIndex,
            matugenVersion: root.version
        };
        root.table = fresh;
        saveTimer.restart();
    }

    // 使用者選了某個 source color，記起來
    function setPreferred(key, index) {
        const e = root.table[key];
        if (!e)
            return;
        const fresh = Object.assign({}, root.table);
        fresh[key] = Object.assign({}, e, {
            preferredIndex: index
        });
        root.table = fresh;
        saveTimer.restart();
    }

    function scan(files) {
        root.files = files;
        root.tryScan();
    }

    // 版本和檔案清單都到齊了才過濾。誰後到誰觸發。
    function tryScan() {
        if (root.version === "" || root.files.length === 0)
            return;
        root.pending = root.files.filter(f => root.isStale(f.name, f.size));
        root.scanned = true;
        root.cursor = 0;
        root.completed = 0;
        root.pump();   // started 還是 false 的話這裡不會做事
        console.log("scan: 共", root.files.length, "筆，命中", root.files.length - root.pending.length, "，要算", root.pending.length);
    }

    // ── worker pool ──
    // 固定 concurrency 個 worker，各自做完再抓下一筆。
    // 不能讓 Instantiator 的 model 直接吃 pending —— 700 張就是 700 個 matugen
    // 同時炸出來，畫面會整個卡死。
    property int cursor: 0
    property int completed: 0
    readonly property int totalWork: root.pending.length
    readonly property bool working: root.completed < root.totalWork

    function takeNext() {
        if (root.cursor >= root.pending.length)
            return null;
        const item = root.pending[root.cursor];
        root.cursor += 1;
        return item;
    }

    // 佇列有新東西時把閒著的 worker 叫醒
    // 由外部決定什麼時候開跑。三個階段是循序的，不能掃描完就自己啟動。
    property bool started: false

    function start() {
        root.started = true;
        root.pump();
    }

    function pump() {
        if (!root.started)
            return;

        for (let i = 0; i < pool.count; i++) {
            const w = pool.objectAt(i);
            if (w && !w.running)
                w.pull();
        }
    }

    Instantiator {
        id: pool
        model: root.concurrency
        delegate: SourceColor {
            id: worker
            property var job: null

            function pull() {
                const n = root.takeNext();
                worker.job = n;
                if (!n) {
                    worker.running = false;
                    return;
                }
                worker.filepath = n.path;
                worker.running = true;
            }

            // onStreamFinished 一定先於 onExited，所以這裡 colors 已經解析好了
            onExited: (code, status) => {
                if (worker.job) {
                    if (worker.colors.length > 0)
                        root.put(root.keyOf(worker.job.name, worker.job.size), worker.colors);
                    root.completed += 1;
                }
                worker.pull();
            }
        }
    }
}
