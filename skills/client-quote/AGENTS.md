# client-quote

手動叫的 skill（`disable-model-invocation: true`）：業者需求 → 工時、時程、內部報價單、業者版報價單。

## 關鍵檔案

| 檔案 | 用途 |
|---|---|
| `SKILL.md` | 流程 |
| `references/estimation.md` | 拆工與估工時的判準；`references/quote-json.md` 是 JSON 欄位 |
| `scripts/quote.py` | 計算、產生兩份報價單、洩漏檢查、版本差異、結案比對 |
| `scripts/read_sources.py` | 盤點資料夾、把 Office 檔與信件轉文字、估工時之前遮住金額 |
| `scripts/test_client_quote.py` | 兩支腳本的測試，CI 的 `lint` job 會跑 |
| `LICENSE.txt` | 借了哪些概念、哪些沒借 |

## 改之前先看

- **改完 `scripts/` 就跑**：`python3 skills/client-quote/scripts/test_client_quote.py`
- **只用 Python 標準庫，支援 3.9 以上**：macOS 內建的 `/usr/bin/python3` 是 3.9
- **測試與乾跑先設 `CLIENT_QUOTE_HOME`** 指到暫存目錄，免得假資料混進真的費率
- **真實案件、費率、業者名稱不進 repo**：這是公開 repo，示範數字用虛構的
- **費率與結案紀錄放 `~/.config/client-quote/`**：安裝時整個 skill 目錄會被刪掉重放
- **測試用 subprocess 跑腳本，不 import**：import 會留下 `__pycache__`，安裝時跟著複製過去

## 加欄位時要一起改

- 必填欄位：測試檔的範例跟著加，`test_every_required_field` 從範例自動展開
- 會出現在業者版的欄位：`render_client` 與 `references/quote-json.md`「哪些會出現在業者版」
- 內部金額：`internal_values()`，不然 `check` 不會比對它

## 腳本擋不到的

- 語意：「我們用 AI 三天就做完」這種句子，靠 `SKILL.md` 步驟 7 的人工通讀
- 部分金額：表頭寫「預算」、數字在下一列的表格遮不到
- 工時準不準：`backtest` 只能事後比
