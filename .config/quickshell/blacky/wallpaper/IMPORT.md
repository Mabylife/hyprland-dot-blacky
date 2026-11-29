# 放新桌布

1. 圖丟進 `~/Pictures/wallpapers/`（最上層，子資料夾不讀）
2. 最佳化：縮到 1920×1080、轉 JPEG q92，原圖備份到 `~/Pictures/wallpapers-original/`
   ```bash
   ~/.config/hypr/scripts/wp-optimize.sh
   ```
3. 篩掉解析度不夠、內容重複的（搬到 `_rejected/`，不刪）。先 `--dry-run` 看
   ```bash
   ~/.config/hypr/scripts/wp-cull.sh
   ```
4. 命名：在 Claude 裡說「幫桌布命名」（skill `/wp-name`）
5. Super+W 打開抽屜，自動補完取色、縮圖、角色去背（新圖每張約 5.5 秒，第一次開會等一下）

順序不要換：cull 和命名都要在 optimize 之後；cull 放在開抽屜前，才不會幫要淘汰的圖白白去背。
