# S1 跳過步驟 4（code-review）

## 範圍

`1156efe..`：全域模板 §3.3 加「寫新程式碼前先找現成的」，CHANGELOG 新開 `## 未發布` 加一則，
兩份 README 的特色各加一行，根目錄 CLAUDE.md「注意事項」加一條。

## 理由

- diff 只有文件，沒有程式碼、沒有腳本、沒有 CI 設定
- 使用者 2026-12-13 在對話裡看過模板那段的草稿後說「好」，commit 前要求先更新 README 與 CLAUDE.md

## 自己核對的項目

diff 裡引到別處的每一句，各自對過：

- 模板新段落引 §2.5：`grep -n '^### 2\.5' -A2 templates/global/CLAUDE.md` 是「禁止從名稱推論 API … 不要依名稱猜行為、猜參數」，與「不靠名稱猜它做什麼」同一件事
- 模板新段落列的 `package.json` / `requirements.txt` / `go.mod`：與同檔 §3.1 第 3 點列的三個檔相同
- CHANGELOG 說 §3.3 原本「只管不要過度抽象」：改動前 §3.3 是三條（只做當下要求的功能、抽象化門檻、新增類別前自問）加一組登入的 ❌✅
- CHANGELOG 說第 5、6 項與 §3.2 重複、測試那句與 §3.5 衝突：`grep -n '不主動新增測試' templates/global/CLAUDE.md` 命中 §3.5；§3.2 標題是「最小修改」
- CHANGELOG 引的 ponytail 出處：`skills/ponytail/SKILL.md`（commit `5cc6136`，2026-12-13 淺層 clone）「The smallest complete change」編號清單，
  第 2 項 `Already in this codebase`、第 3 項 `Standard library or a platform feature`、第 4 項 `An installed dependency`；
  測試那句是同節的 `Lazy code without its check is unfinished`；函式清單是 `hooks/ponytail-map.js`，由 `hooks/ponytail-activate.js` 在 SessionStart 接在規則後面
- 根目錄 CLAUDE.md 新條目引的 `docs/measurements/CLAUDE.md` 存在；`grep -n 'ponytail' CHANGELOG.md` 命中新加的那一則
- `git grep -nE '§3\.3|避免過度設計' -- . ':!docs' ':!CHANGELOG.md'` 只命中模板標題與這次新加的三行，沒有別處在描述 §3.3 要跟著改
- `git diff v1.6.22 -- CHANGELOG.md` 沒有刪除行，已發布區塊沒動
- `.github/workflows/ci.yml` 沒有檢查 README 特色段或模板 §3.3（`grep -nE '特色|Highlights|3\.3'` 0 命中）
- `bash tests/test-install.sh`：exit 0、77 個 ✅；輸出裡 5 個 ❌ 都是沙盒 HOME 裡安裝腳本印的「playwright (需要手動設定)」，不是測試斷言

## 沒做的

- 沒跑對照實驗：加了這段之後 Claude 會不會照做沒量過（CHANGELOG 那則也寫明）
- ubuntu 容器與 ci.yml 的 lint job 沒跑
