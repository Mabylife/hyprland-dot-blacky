import Quickshell.Io
import QtQuick

Process {
    id: proc

    property string filepath: ""
    property list<var> colors: []

    command: ["matugen", "image", filepath, "--dry-run", "-d", "--prefer", "darkness"]
    // running 由外面的 worker pool 控制。這裡不能寫 running: true ——
    // 一次 spawn 幾百個 matugen 會把整台機器卡住。

    stderr: StdioCollector {
        onStreamFinished: {
            const found = [];
            const re = /\d+:\s*(#[0-9a-fA-F]{6})/g;
            const text = this.text;
            let match;

            while ((match = re.exec(text)) !== null) {
                found.push(match[1]);
            }

            proc.colors = found;
        }
    }
}
