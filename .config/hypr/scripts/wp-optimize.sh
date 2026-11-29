#!/usr/bin/env bash
# 桌布最佳化。把過大的桌布縮到剛好覆蓋螢幕、統一轉成 JPEG，原圖備份保留。
#
# 為什麼：螢幕是 1920x1080，awww 每次換桌布都要解碼整張原圖，
# 4K/8K 原圖的解碼時間是 1080p 的好幾倍。
#
# 冪等：重複執行不會重做已經處理過的檔案，丟新桌布進來再跑一次就好。
#
# 流程順序：這個先跑，wp-cull.sh 後跑。
# 因為 cull 的去重比的是位元組，要等這裡把編碼正規化之後才抓得完整。
#
# 用法:
#   wp-optimize.sh            實際處理
#   wp-optimize.sh --dry-run  只列出會做什麼
#   JOBS=4 wp-optimize.sh     指定並行數（預設 = CPU 核心數）

set -euo pipefail

WALLPAPERS="$HOME/Pictures/wallpapers"
ORIGINALS="$HOME/Pictures/wallpapers-original"
SYMLINK="$HOME/.config/hypr/current_wallpaper"

TARGET_W=1920
TARGET_H=1080
QUALITY=92
# 已經是目標尺寸的 JPEG，超過這個大小才值得重壓（重壓是有損的，門檻設高一點）
RECOMPRESS_OVER=$((1500 * 1024))
# ImageMagick 自己就會開多執行緒，所以並行的收益不是線性的（實測約 1.3~1.6 倍）。
# 覺得跑起來系統太卡就把 JOBS 調小。
JOBS="${JOBS:-$(nproc)}"

DRY_RUN=0
# --porcelain: 給程式讀的輸出。每行一筆，供 QML 的 SplitParser 解析：
#   FILES <資料夾裡總共幾張>
#   TOTAL <要處理幾張>
#   PROGRESS <完成> <總數>
#   DONE <成功> <失敗> <處理前bytes> <處理後bytes>
PORCELAIN=0
case "${1:-}" in
--dry-run) DRY_RUN=1 ;;
--porcelain) PORCELAIN=1 ;;
esac

# ImageMagick 預設可以吃掉整台機器的 RAM。平行跑 N 個的時候，
# 幾張大圖同時解碼就會 OOM（這個資料夾裡最大的是 151MP，解碼要 0.4GB）。
# 分一份額度給每個 process，超過會自動落到磁碟：慢，但不會炸。
if [[ -z "${MAGICK_MEMORY_LIMIT:-}" ]]; then
	ram_mb="$(free -m | awk 'NR==2{print $2}')"
	export MAGICK_MEMORY_LIMIT="$((ram_mb * 6 / 10 / JOBS))MiB"
fi

command -v magick >/dev/null || { echo "需要 ImageMagick (magick)"; exit 1; }
[[ -d "$WALLPAPERS" ]] || { echo "找不到 $WALLPAPERS"; exit 1; }
mkdir -p "$ORIGINALS"

WORKLIST="$(mktemp)"
RESULTS="$(mktemp)"
DIMS="$(mktemp)"
trap 'rm -f "$WORKLIST" "$RESULTS" "$DIMS"' EXIT

# ── 掃描並決定每個檔案要做什麼 ──
# 全部在 Python 裡完成。用 Pillow 只讀檔頭，不解碼整張圖。
#
# 為什麼判斷邏輯也放這裡：原本在 bash 迴圈裡對每個檔案 fork 一次 awk 算縮放倍率，
# 700 個檔案就是 700 次 fork = 1.1 秒，佔了整個掃描 96% 的時間。
# Pillow 讀 700 個檔頭本身只要 40ms。
#
# 輸出（tab 分隔）: 動作  寬  高  大小  來源檔名  目標檔名
#   動作 = SKIP / WORK / BAD
scan_and_plan() {
	python3 - "$WALLPAPERS" "$TARGET_W" "$TARGET_H" "$RECOMPRESS_OVER" "$QUALITY" <<-'PY'
		import os, subprocess, sys, warnings
		from PIL import Image

		# 只讀檔頭、從不解碼，所以解壓縮炸彈的防護不適用 —— 關掉它，
		# 不然超過 89MP 的圖會噴 DecompressionBombWarning 洗版
		Image.MAX_IMAGE_PIXELS = None
		warnings.simplefilter("ignore")

		d, tw, th, recompress_over, quality = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])

		def jpeg_quality(p):
		    """ImageMagick 從量化表估的品質；讀不到就當 100（照舊重壓）"""
		    try:
		        return int(subprocess.run(["magick", "identify", "-format", "%Q", p + "[0]"],
		                                  capture_output=True, text=True, timeout=10).stdout.strip())
		    except Exception:
		        return 100
		EXT = ('.png', '.jpg', '.jpeg', '.gif', '.webp')

		for f in sorted(os.listdir(d)):
		    if not f.lower().endswith(EXT):
		        continue
		    p = os.path.join(d, f)
		    if not os.path.isfile(p):
		        continue

		    size = os.path.getsize(p)
		    try:
		        with Image.open(p) as im:
		            w, h = im.size
		    except Exception:
		        print(f"BAD\t0\t0\t{size}\t{f}\t{f}")
		        continue

		    stem, ext = os.path.splitext(f)
		    dst = stem + ".jpg"

		    # 覆蓋螢幕所需的縮放倍率 < 1 才需要縮
		    need_resize = max(tw / w, th / h) < 1
		    need_convert = ext.lower() not in (".jpg", ".jpeg")
		    need_rename = dst != f
		    # 2026-11-28：多加「品質高於 QUALITY」。原本只看大小，細節多的圖（girls-rooftop-clouds）
		    # 用 92 重壓完還是 > 1.5 MB，於是每次開桌布抽屜都再壓一次：畫質一代代變差、修改時間一直變，
		    # 下游用修改時間當快取鍵的（wallfx 去背）就每次重做。已經是 QUALITY 以下的 JPEG 重壓也省不了什麼。
		    # identify 只對超過門檻的大檔跑，平常一兩張，不影響掃描速度。
		    need_recompress = (not need_resize and not need_convert
		                       and size > recompress_over and jpeg_quality(p) > quality)

		    action = "WORK" if (need_resize or need_convert or need_rename or need_recompress) else "SKIP"
		    print(f"{action}\t{1 if need_resize else 0}\t{h}\t{size}\t{f}\t{dst}")
	PY
}

# ── 單一檔案的處理。給 xargs 平行呼叫，所以要 export。 ──
process_one() {
	local src="$1" dst="$2" need_resize="$3"
	local name before tmp after
	name="$(basename "$src")"
	before="$(stat -c%s "$src")"

	# 先備份原圖。已經備份過就不要覆蓋 —— 第一次存進去的才是真正的原檔。
	[[ -e "$ORIGINALS/$name" ]] || cp -p "$src" "$ORIGINALS/$name"

	tmp="$(mktemp --suffix=.jpg)"
	if [[ "$need_resize" -eq 1 ]]; then
		# ^ = 覆蓋模式，縮到兩軸都 >= 目標，保持比例、不裁切
		magick "$src[0]" -resize "${TARGET_W}x${TARGET_H}^" -strip -quality "$QUALITY" "$tmp" 2>/dev/null || true
	else
		magick "$src[0]" -strip -quality "$QUALITY" "$tmp" 2>/dev/null || true
	fi

	# 轉檔失敗就原封不動放著，不要拿壞檔覆蓋好檔
	if [[ ! -s "$tmp" ]]; then
		rm -f "$tmp"
		printf 'FAIL\t0\t0\t%s\n' "$name" >>"$RESULTS"
		printf '  ✗ %s\n' "$name"
		return 0
	fi

	mv "$tmp" "$WALLPAPERS/$dst"
	[[ "$dst" != "$name" ]] && rm -f "$src"
	after="$(stat -c%s "$WALLPAPERS/$dst")"

	# 單行 printf 在 Linux 上是原子的（< PIPE_BUF），平行 append 不會交錯
	printf 'OK\t%s\t%s\t%s\n' "$before" "$after" "$name" >>"$RESULTS"
	return 0
}
export -f process_one
export WALLPAPERS ORIGINALS RESULTS TARGET_W TARGET_H QUALITY

# ── 決定每個檔案要做什麼，不動任何東西 ──
total=0
skipped=0
unreadable=0
size_before_all=0

current_before=""
current_after=""
[[ -L "$SYMLINK" ]] && current_before="$(basename "$(readlink -f "$SYMLINK")")"

scan_and_plan >"$DIMS"

while IFS=$'\t' read -r action need_resize _h size name dst_name; do
	[[ -n "$name" ]] || continue
	total=$((total + 1))
	size_before_all=$((size_before_all + size))

	case "$action" in
	BAD)
		unreadable=$((unreadable + 1))
		skipped=$((skipped + 1))
		;;
	SKIP)
		skipped=$((skipped + 1))
		[[ "$name" == "$current_before" ]] && current_after="$name"
		;;
	WORK)
		[[ "$name" == "$current_before" ]] && current_after="$dst_name"
		printf '%s\t%s\t%s\0' "$WALLPAPERS/$name" "$dst_name" "$need_resize" >>"$WORKLIST"
		;;
	esac
done <"$DIMS"

todo="$(tr -cd '\0' <"$WORKLIST" | wc -c)"

if [[ "$DRY_RUN" -eq 1 ]]; then
	echo "桌布 $total 張：會處理 $todo 張，跳過 $skipped 張（--dry-run，沒有實際修改）"
	if [[ "$todo" -gt 0 ]]; then
		n_resize="$(tr '\0' '\n' <"$WORKLIST" | awk -F'\t' '$3==1' | wc -l)"
		printf '  其中需要縮放 %s 張，只轉檔/改副檔名 %s 張\n' "$n_resize" "$((todo - n_resize))"
		echo "  前 10 張："
		tr '\0' '\n' <"$WORKLIST" | head -10 |
			awk -F'\t' '{ n=$1; sub(/.*\//,"",n); printf "    %s → %s%s\n", n, $2, ($3==1 ? "  [縮放]" : "") }'
		[[ "$todo" -gt 10 ]] && printf '    … 還有 %s 張\n' "$((todo - 10))"
	fi
	exit 0
fi

if [[ "$PORCELAIN" -eq 1 ]]; then
	printf 'FILES %s\n' "$total"
	printf 'TOTAL %s\n' "$todo"
fi

# ── 平行處理 ──
if [[ "$todo" -gt 0 ]]; then
	[[ "$PORCELAIN" -eq 0 ]] && echo "處理 $todo 張（並行 $JOBS）…"

	# 背景進度回報。平行的 worker 各自 append 結果，這裡數行數就知道進度。
	(
		while :; do
			done_n="$(wc -l <"$RESULTS" 2>/dev/null || echo 0)"
			if [[ "$PORCELAIN" -eq 1 ]]; then
				printf 'PROGRESS %s %s\n' "$done_n" "$todo"
			else
				printf '\r  %s / %s' "$done_n" "$todo"
			fi
			[[ "$done_n" -ge "$todo" ]] && break
			sleep 0.2
		done
	) &
	progress_pid=$!

	xargs -0 -P "$JOBS" -I{} bash -c '
		set -uo pipefail
		IFS=$'"'"'\t'"'"' read -r s d r <<<"$1"
		process_one "$s" "$d" "$r"
	' _ {} <"$WORKLIST"

	kill "$progress_pid" 2>/dev/null || true
	wait "$progress_pid" 2>/dev/null || true
	[[ "$PORCELAIN" -eq 0 ]] && printf '\r  %s / %s  完成\n' "$todo" "$todo"
fi

# ── 統計 ──
ok="$(grep -c '^OK' "$RESULTS" 2>/dev/null || true)"
failed="$(grep -c '^FAIL' "$RESULTS" 2>/dev/null || true)"
ok="${ok:-0}"
failed="${failed:-0}"
sum_before="$(awk -F'\t' '$1=="OK"{s+=$2} END{print s+0}' "$RESULTS")"
sum_after="$(awk -F'\t' '$1=="OK"{s+=$3} END{print s+0}' "$RESULTS")"

if [[ "$PORCELAIN" -eq 1 ]]; then
	printf 'DONE %s %s %s %s\n' "$ok" "$failed" "$sum_before" "$sum_after"
	if [[ -n "$current_after" && "$current_after" != "$current_before" ]]; then
		ln -sf "$WALLPAPERS/$current_after" "$SYMLINK"
	fi
	exit 0
fi

size_after_all=0
shopt -s nullglob nocaseglob
for f in "$WALLPAPERS"/*.{png,jpg,jpeg,gif,webp}; do
	[[ -f "$f" ]] && size_after_all=$((size_after_all + $(stat -c%s "$f")))
done
shopt -u nullglob nocaseglob

mb() { awk -v b="$1" 'BEGIN{ printf "%.1f MB", b/1048576 }'; }

echo
echo "──────────────────────────────────────────"
printf '  桌布總數      %s 張\n' "$total"
printf '  本次處理      %s 張\n' "$ok"
[[ "$failed" -gt 0 ]] && printf '  轉檔失敗      %s 張（原檔保留未動）\n' "$failed"
[[ "$unreadable" -gt 0 ]] && printf '  無法辨識      %s 張\n' "$unreadable"
printf '  跳過          %s 張（已符合條件）\n' "$skipped"
if [[ "$ok" -gt 0 ]]; then
	echo "  ──────────────"
	printf '  處理前        %s\n' "$(mb "$sum_before")"
	printf '  處理後        %s\n' "$(mb "$sum_after")"
	printf '  壓縮比        %s\n' \
		"$(awk -v a="$sum_before" -v b="$sum_after" 'BEGIN{ if(b>0) printf "%.1f×  （省下 %.0f%%）", a/b, (1-b/a)*100; else print "n/a" }')"
	echo "  ──────────────"
	printf '  資料夾總計    %s → %s\n' "$(mb "$size_before_all")" "$(mb "$size_after_all")"
	printf '  原圖備份      %s\n' "$ORIGINALS"
fi
echo "──────────────────────────────────────────"

# 副檔名變了 symlink 會斷，指回新的那張
if [[ -n "$current_after" && "$current_after" != "$current_before" ]]; then
	ln -sf "$WALLPAPERS/$current_after" "$SYMLINK"
	echo "current_wallpaper: $current_before → $current_after"
elif [[ -n "$current_before" && -z "$current_after" ]]; then
	echo "⚠️  原本套用的 $current_before 找不到對應的新檔，symlink 可能已失效"
fi

if [[ "$ok" -gt 0 ]]; then
	echo "提醒：檔名或大小變了，wallpaper_picker 的快取會在下次開啟時重算"
fi
