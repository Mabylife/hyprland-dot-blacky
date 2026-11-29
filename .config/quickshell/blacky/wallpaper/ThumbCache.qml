// 取自 ~/Projects/custom_quickshells/wallpaper_picker/Thumbs.qml：原本是 Singleton，這裡改成每次打開抽屜才建立
pragma ComponentBehavior: Bound

import QtQml
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string dir: "/home/mabylife/.cache/wallpaper-picker/thumbs"
    readonly property int thumbWidth: 400

    property var ready: ({})        // 可以用的縮圖檔名
    property var pending: []        // 還要產生的
    property var files: []
    property bool listed: false     // 開機列舉完成
    // 同時跑幾個 magick。調高比較快但畫面會卡，調低比較順。
    readonly property int concurrency: 6
    property bool scanned: false    // pending 只算一次，算完就定案

    function nameFor(name, size) {
        return (name + "_" + size).replace(/[^A-Za-z0-9._-]/g, "_") + ".jpg";
    }

    // 有縮圖就用縮圖，沒有就先用原圖 —— 第一次啟動不會是空白，只是慢一點
    function urlFor(name, size, originalPath) {
        const f = root.nameFor(name, size);
        return root.ready[f] ? "file://" + root.dir + "/" + f : "file://" + originalPath;
    }

    function markReady(filename) {
        const fresh = Object.assign({}, root.ready);
        fresh[filename] = true;
        root.ready = fresh;         // 換新物件才會觸發通知
    }

    function scan(files) {
        root.files = files;
        root.tryScan();
    }

    // 列舉完成、檔案清單也到齊了才動。誰後到誰觸發，而且只算一次。
    function tryScan() {
        if (root.scanned || !root.listed || root.files.length === 0)
            return;
        root.pending = root.files.filter(f => !root.ready[root.nameFor(f.name, f.size)]);
        root.scanned = true;
        root.cursor = 0;
        root.completed = 0;
        root.pump();   // started 還是 false 的話這裡不會做事
        if (root.pending.length > 0)
            console.log("縮圖: 需要產生", root.pending.length, "張");
    }

    // 建資料夾 → 列舉現有縮圖 → 才知道要產生哪些
    Process {
        command: ["mkdir", "-p", root.dir]
        running: true
        onExited: (code, status) => listProc.running = true
    }

    Process {
        id: listProc
        // -size +0c 濾掉 0 bytes 的殘檔（上次產生到一半被中斷的）
        // -size +0c 濾掉 0 bytes 的殘檔；*.part 是寫到一半的暫存，不會被 *.jpg 命中
        command: ["find", root.dir, "-maxdepth", "1", "-name", "*.jpg", "-size", "+0c", "-printf", "%f\n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const set = {};
                for (const line of this.text.split("\n"))
                    if (line.length > 0)
                        set[line] = true;
                root.ready = set;
            }
        }
        onExited: (code, status) => {
            root.listed = true;
            root.tryScan();
        }
    }

    // ── worker pool ──
    // 固定 concurrency 個 worker，各自做完再抓下一筆。
    // 不能讓 Instantiator 的 model 直接吃 pending —— 700 張就是 700 個 magick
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
        delegate: Process {
            id: proc

            property var job: null
            property string outName: ""

            function pull() {
                const n = root.takeNext();
                proc.job = n;
                if (!n) {
                    proc.running = false;
                    return;
                }
                proc.outName = root.nameFor(n.name, n.size);
                // 先寫 .part 再 rename。直接寫最終路徑的話，處理途中被 Esc 中斷
                // 會留下一個「非空但不完整」的 JPEG —— 下次開機的 find -size +0c
                // 會把它當成好的縮圖，畫面就出現壞圖。rename 是原子操作。
                const out = root.dir + "/" + proc.outName;
                proc.command = ["sh", "-c", 'magick "$1" -resize "$2x" -quality 88 "$3.part" && mv "$3.part" "$3"', "_", n.path, String(root.thumbWidth), out];
                proc.running = true;
            }

            // 產生完成才標記可用，避免讀到寫到一半的檔案
            onExited: (code, status) => {
                if (proc.job) {
                    if (code === 0)
                        root.markReady(proc.outName);
                    root.completed += 1;
                }
                proc.pull();
            }
        }
    }
}
