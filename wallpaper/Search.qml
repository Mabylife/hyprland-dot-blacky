pragma Singleton
pragma ComponentBehavior: Bound

import QtQml
import Quickshell

// 檔名模糊搜尋。判準是 subsequence（字母依序出現即可，不必相鄰），
// 所以「盡量寬」—— 打 gjo 也找得到 gojo-city-night。
//
// 但光是寬會爛掉：'cat' 會命中 blue-cables-texture（c…a…t 散在裡面），
// 而且分數還可能贏過 cats-pink-moon。所以「連續」的獎勵開得很陡，
// 連續命中的排序一定壓過散落命中的。實測 583 張的庫，
// cat / gjo / abspk / sunset / 2b 的第一名都對。
Singleton {
    id: root

    // ── 評分權重 ──
    readonly property int runBonus: 8       // 連續第 n 個字給 n * runBonus，愈長愈陡
    readonly property int wordStartBonus: 10  // 命中詞首（開頭或 '-' 之後）
    readonly property real lengthPenalty: 0.3 // 每個字元扣一點，短檔名優先

    // "abs pk" → ["abs", "pk"]。連字號去掉，這樣打 gojo-blue 和 gojoblue 等價。
    // 多 token 是 AND 且順序無關：'pk abs' 和 'abs pk' 結果一樣。
    function tokenize(q) {
        const parts = q.toLowerCase().replace(/-/g, "").split(" ");
        const out = [];
        for (let i = 0; i < parts.length; i++)
            if (parts[i].length > 0)
                out.push(parts[i]);
        return out;
    }

    // 分數；任一 token 沒命中就回 -1
    function score(name, tokens) {
        const dot = name.lastIndexOf(".");
        const s = (dot > 0 ? name.substring(0, dot) : name).toLowerCase();
        let total = 0;

        for (let t = 0; t < tokens.length; t++) {
            const q = tokens[t];
            let i = 0;      // 下一個字要從哪裡開始找
            let prev = -2;  // 上一個命中的位置
            let run = 0;    // 目前連續了幾個
            let sc = 0;

            for (let k = 0; k < q.length; k++) {
                const j = s.indexOf(q.charAt(k), i);
                if (j < 0)
                    return -1;
                if (j === prev + 1) {
                    run += 1;
                    sc += root.runBonus * run;
                } else {
                    run = 0;
                }
                if (j === 0 || s.charAt(j - 1) === "-")
                    sc += root.wordStartBonus;
                prev = j;
                i = j + 1;
            }
            total += sc;
        }
        return total - s.length * root.lengthPenalty;
    }

    // entries: [{name, size, path}]。回傳過濾＋依分數重排後的新陣列。
    // 重排是刻意的 —— 搜尋時要的是最佳命中在正中央，不是原本的時間順序。
    function filter(entries, query) {
        const tokens = root.tokenize(query);
        if (tokens.length === 0)
            return entries;

        const hits = [];
        for (let i = 0; i < entries.length; i++) {
            const s = root.score(entries[i].name, tokens);
            if (s >= 0)
                hits.push({
                    e: entries[i],
                    s: s,
                    i: i
                });
        }
        // 同分用原本的順序當 tiebreak，結果才穩定（QML 的 sort 不保證 stable）
        hits.sort((a, b) => (b.s - a.s) || (a.i - b.i));

        const out = [];
        for (let k = 0; k < hits.length; k++)
            out.push(hits[k].e);
        return out;
    }
}
