#!/usr/bin/env bash
# 桌布篩選。把不適合的移到 _rejected/，永遠不刪除。
#
# ── 動作範圍 ──────────────────────────────────────────────
#   讀取：~/Pictures/wallpapers/ 的「頂層」圖片檔
#         （*.png *.jpg *.jpeg *.gif *.webp，不分大小寫）
#   寫入：把檔案 mv 到 ~/Pictures/wallpapers/_rejected/
#
#   不進入任何子資料夾 —— _rejected/、backups/、arch-minimal-wallpapers/
#   都不會被讀也不會被動。
#   不刪除、不改內容、不改檔名。要刪自己刪。
# ──────────────────────────────────────────────────────────
#
# 兩個判準：
#   ① 解析度   覆蓋 1920x1080 需要放大超過 TOLERANCE
#   ② 內容重複 sha1 相同的只留一個，其餘移走
#
#   重複比對的範圍是「整個頂層資料夾」，不只新加的 ——
#   新丟進來的可能跟三個月前那張一模一樣。
#
# ⚠️ 一定要在 wp-optimize.sh「之後」跑
#
#   去重比的是位元組。同一張圖用不同壓縮參數存的兩個 PNG，
#   原始位元組不同（去重抓不到），但 optimize 把兩個都轉成
#   1920x1080 JPEG q92 之後會變成逐位元組相同 —— 這一類只有
#   在正規化之後才抓得到。從 wallpaper 網站抓的圖特別常見
#   （同一張有 4K/2K 版本、PNG/JPEG 版本）。
#
#   解析度檢查放在後面沒有副作用：optimize 從不放大，
#   1280x720 的圖處理完還是 1280x720。
#
# 這個腳本刻意「不」被 picker 自動執行：它會移動檔案，
# 每次開啟就靜靜搬東西太危險。下載一整批之後手動跑一次就好。
#
# 用法:
#   wp-cull.sh            實際移動
#   wp-cull.sh --dry-run  只列出會移動什麼

set -euo pipefail

WALLPAPERS="$HOME/Pictures/wallpapers"
REJECTED="$WALLPAPERS/_rejected"
MIN_W=1920
MIN_H=1080
# 允許的放大倍率。1.02 = 放大 2% 以內還可接受
# （硬切的話 1920x1079 只差一個 pixel 也會被砍，太可惜）
TOLERANCE=1.02

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1

[[ -d "$WALLPAPERS" ]] || { echo "找不到 $WALLPAPERS"; exit 1; }
python3 -c 'import PIL' 2>/dev/null || { echo "需要 Pillow (python-pillow)"; exit 1; }

LIST="$(mktemp)"
trap 'rm -f "$LIST"' EXIT

# Pillow 只讀檔頭（700 張約 40ms），sha1 讀完整內容（248MB 約 0.16s）
python3 - "$WALLPAPERS" "$MIN_W" "$MIN_H" "$TOLERANCE" >"$LIST" <<'PY'
import collections
import hashlib
import os
import sys
import warnings

from PIL import Image

Image.MAX_IMAGE_PIXELS = None
warnings.simplefilter("ignore")

d, min_w, min_h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
tolerance = float(sys.argv[4])
EXT = (".png", ".jpg", ".jpeg", ".gif", ".webp")


def sha1(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def junkiness(name):
    """檔名有多像亂碼。重複組要留一個時，留看起來比較像人取的那個。
    數字比例高（640956.jpg）或特別長的優先被淘汰。"""
    stem = os.path.splitext(name)[0]
    digits = sum(c.isdigit() for c in stem)
    return (digits / max(len(stem), 1), len(stem), name)


files = []
for f in sorted(os.listdir(d)):
    if not f.lower().endswith(EXT):
        continue
    p = os.path.join(d, f)
    if not os.path.isfile(p):        # 子資料夾在這裡被排除
        continue
    try:
        with Image.open(p) as im:
            w, h = im.size
    except Exception:
        continue
    files.append((f, w, h))

print(f"TOTAL\t{len(files)}")

# ① 解析度
lowres = set()
for f, w, h in files:
    if max(min_w / w, min_h / h) > tolerance:
        lowres.add(f)
        print(f"LOWRES\t{w}\t{h}\t{f}")

# ② 內容重複。只比對留下來的，已經因解析度被淘汰的不用再算。
by_hash = collections.defaultdict(list)
for f, w, h in files:
    if f in lowres:
        continue
    by_hash[sha1(os.path.join(d, f))].append(f)

for group in by_hash.values():
    if len(group) < 2:
        continue
    keep, *drop = sorted(group, key=junkiness)
    for f in drop:
        print(f"DUP\t{keep}\t{f}")
PY

total="$(awk -F'\t' '$1=="TOTAL"{print $2}' "$LIST")"
n_lowres="$(awk -F'\t' '$1=="LOWRES"' "$LIST" | wc -l)"
n_dup="$(awk -F'\t' '$1=="DUP"' "$LIST" | wc -l)"
n_lowres="${n_lowres// /}"
n_dup="${n_dup// /}"
n_move=$((n_lowres + n_dup))

echo "動作範圍：$WALLPAPERS 的頂層（不含子資料夾），共 $total 張"
echo

if [[ "$n_lowres" -gt 0 ]]; then
	pct="$(awk -v t="$TOLERANCE" 'BEGIN{printf "%.0f%%", (t-1)*100}')"
	echo "① 解析度不足 $n_lowres 張（需放大超過 $pct 才能覆蓋 ${MIN_W}x${MIN_H}）"
	# 用 awk 自己限筆數，不要 | head —— head 提早關管線會讓 awk 收到 SIGPIPE，
	# 在 set -o pipefail 底下整個腳本會以 141 結束
	awk -F'\t' '$1=="LOWRES" && ++n<=8 { printf "   %sx%-8s %s\n", $2, $3, $4 }' "$LIST"
	[[ "$n_lowres" -gt 8 ]] && printf '   … 還有 %s 張\n' "$((n_lowres - 8))"
	echo
fi

if [[ "$n_dup" -gt 0 ]]; then
	echo "② 內容重複 $n_dup 張（每組留一個，留檔名比較不像亂碼的）"
	awk -F'\t' '$1=="DUP" && ++n<=8 { printf "   留 %-34s 移走 %s\n", $2, $3 }' "$LIST"
	[[ "$n_dup" -gt 8 ]] && printf '   … 還有 %s 張\n' "$((n_dup - 8))"
	echo
fi

if [[ "$n_move" -eq 0 ]]; then
	echo "沒有要移動的"
	exit 0
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
	echo "合計會移走 $n_move 張，剩 $((total - n_move)) 張（--dry-run，沒有實際移動）"
	exit 0
fi

mkdir -p "$REJECTED"
moved=0
while IFS=$'\t' read -r kind a b c; do
	case "$kind" in
	LOWRES) name="$c" ;;
	DUP) name="$b" ;;
	*) continue ;;
	esac
	[[ -f "$WALLPAPERS/$name" ]] || continue

	dst="$REJECTED/$name"
	if [[ -e "$dst" ]]; then      # 同名已在墳墓裡就加序號，不要覆蓋
		stem="${name%.*}"
		ext="${name##*.}"
		n=2
		while [[ -e "$REJECTED/$stem-$n.$ext" ]]; do n=$((n + 1)); done
		dst="$REJECTED/$stem-$n.$ext"
	fi
	mv "$WALLPAPERS/$name" "$dst"
	moved=$((moved + 1))
done <"$LIST"

echo "移走 $moved 張 → $REJECTED，剩 $((total - moved)) 張"
echo "（picker 的 FolderListModel 設了 showDirs: false，子資料夾不會被掃到）"
