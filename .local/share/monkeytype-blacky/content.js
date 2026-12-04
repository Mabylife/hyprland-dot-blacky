// Monkeytype 即時跟著 matugen 換色（2026-12-05）
// matugen 換桌布時把顏色寫進這個資料夾的 theme.css；這裡每 2 秒讀一次，內容變了就換掉頁面上的 <style>。
// 不重新整理、不打斷打字測試，也不動 Monkeytype 自己的設定和帳號（只在頁面上用 !important 蓋掉顏色變數）。
// 為什麼放在擴充功能裡：Chromium 不吃使用者樣式表；擴充功能也只能讀自己資料夾裡的檔案（實測未解壓擴充功能每次 fetch 都讀到磁碟上的新內容）
const VARS = ["bg", "main", "caret", "sub", "sub-alt", "text", "error", "error-extra", "colorful-error", "colorful-error-extra"];
const style = document.createElement("style");
style.id = "blacky-matugen";
let last = "";
let ours = {}; // 變數名 → 我們的顏色（#rrggbb）

// 任何 CSS 顏色字串 → 統一格式，方便比對（#rrggbb 或 rgba(...)）
const ctx = document.createElement("canvas").getContext("2d");
function norm(c) {
  ctx.fillStyle = "#000";
  ctx.fillStyle = c.trim();
  return ctx.fillStyle;
}

// Monkeytype 自己主題的顏色：它的 <style> 裡、不含 !important 的 :root { --bg-color: … }
function theirs() {
  const out = {};
  for (const sheet of document.styleSheets) {
    if (sheet.ownerNode === style) continue;
    let rules;
    try { rules = sheet.cssRules; } catch (e) { continue; }
    for (const r of rules) {
      if (r.selectorText !== ":root" || !r.style.getPropertyValue("--bg-color")) continue;
      for (const v of VARS) {
        const val = r.style.getPropertyValue(`--${v}-color`);
        if (val) out[v] = norm(val); // 後面的規則蓋前面的，和瀏覽器一樣
      }
    }
  }
  return out;
}

// 鍵盤（keymap）的鍵：Monkeytype 用 JS 把主題顏色算好寫死在 inline 的 --keybgcolor / --keycolor，
// 蓋 :root 的變數管不到。這裡記住「哪個顏色是哪個角色」（Monkeytype 主題的原色，加上我們換上去過的每一組），
// 把鍵上屬於某個角色的顏色換成那個角色現在的顏色；其他值（按下時的高亮、動畫中間值）不動，所以按鍵回饋照常
const KEY_PROPS = ["--keybgcolor", "--keycolor"];
const roleOf = new Map(); // 正規化後的顏色 → 角色
function learn(colors) {
  for (const v of VARS) if (colors[v] && !roleOf.has(norm(colors[v]))) roleOf.set(norm(colors[v]), v);
}
function remap(el) {
  for (const p of KEY_PROPS) {
    const val = el.style.getPropertyValue(p);
    if (!val) continue;
    const role = roleOf.get(norm(val));
    const to = role && ours[role];
    if (to && norm(to) !== norm(val)) el.style.setProperty(p, to);
  }
}
function remapAll() {
  learn(theirs());
  for (const el of document.querySelectorAll('[style*="--key"]')) remap(el);
}

new MutationObserver((records) => {
  if (!Object.keys(ours).length) return;
  for (const r of records) {
    if (r.type === "attributes") remap(r.target);
    else for (const n of r.addedNodes) {
      if (n.nodeType !== 1) continue;
      if (n.matches('[style*="--key"]')) remap(n);
      for (const el of n.querySelectorAll('[style*="--key"]')) remap(el);
    }
  }
}).observe(document, { subtree: true, childList: true, attributes: true, attributeFilter: ["style"] });

async function tick() {
  let css;
  try {
    css = await (await fetch(chrome.runtime.getURL("theme.css") + "?" + Date.now(), { cache: "no-store" })).text();
  } catch (e) {
    return; // 擴充功能被重新載入或停用時會失敗，下次再試
  }
  if (css !== last) {
    last = css;
    style.textContent = css;
    ours = {};
    for (const v of VARS) {
      const m = css.match(new RegExp(`--${v}-color:\\s*([^;!]+)`));
      if (m) ours[v] = m[1].trim();
    }
    learn(ours); // 下次換桌布時，鍵上現在這組顏色也認得出來
  }
  // 放在最後面，和 Monkeytype 的主題 <style> 同為 :root 時才會贏（它換主題時會重插自己的 <style>）
  const parent = document.head || document.documentElement;
  if (parent.lastElementChild !== style) parent.appendChild(style);
  remapAll();
}

tick();
setInterval(tick, 2000);
