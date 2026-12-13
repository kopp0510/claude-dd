# HTTP JSON API 格式

先看這三條，它們優先於下面每一條：
1. 專案已經有固定的 API 格式（既有 endpoint 的回應包裝、欄位命名、分頁、錯誤格式），或專案的 CLAUDE.md、rules 寫了 API 規範：照專案的，不改成這份的格式。寫新 endpoint 之前先讀一支既有的 endpoint 確認格式。
2. 使用者沒要求，就不改既有 API 的格式。要改時開新版本路徑（例如 `/api/v2`），舊版本不動。
3. 只管 REST 風格的 JSON API；GraphQL、gRPC、webhook 接收端照各自的慣例。

新專案、或專案裡還沒有可以照的前例時：
- 路徑：`/api/v1/<資源>`，資源用複數、小寫、kebab-case 的名詞；從屬關係用巢狀（`/users/:id/orders`）；不是 CRUD 的動作用 `POST /orders/:id/cancel`。
- 方法：GET 讀、POST 建立、PATCH 部分更新、PUT 整筆取代、DELETE 刪除。
- 狀態碼：200 成功、201 建立（帶 `Location`）、204 沒有內容、400 格式錯、401 沒登入、403 登入了但角色不能做這類操作、404 找不到、409 狀態衝突、422 欄位驗證失敗、429 限流（帶 `Retry-After`）、500 伺服器錯誤。
- 擁有權：資源不存在、和資源不屬於這個使用者，都回同樣的 404，不讓人試出資料存在。
- JSON 欄位用 snake_case；時間用 ISO 8601 UTC（`2025-01-15T10:30:00Z`）。
- 成功：`{"data": <資源>}`；列表：`{"data": [...], "meta": {...}}`。
- 錯誤：`{"error": {"code": "<snake_case>", "message": "<給人看的>", "details": [{"field": "...", "code": "...", "message": "..."}]}}`；`details` 只在欄位驗證錯誤時出現。不回 stack trace 或 SQL 錯誤。
- 分頁：預設 `?page=&per_page=`，`meta` 是 `{"page", "per_page", "total"}`；沒有上限的串流或無限捲動才用 `?cursor=&limit=`，`meta` 是 `{"next_cursor", "has_next"}`。
- 篩選與排序：`?status=active`；範圍用 `price[gte]=10`；多個值用逗號；`sort=-created_at`（`-` 是倒序）。
- 版本：加欄位、加選填參數不升版；刪欄位、改名、改型別要升版。
- 冪等：會產生副作用、客戶端可能重試的 POST 收 `Idempotency-Key` header；鍵代表這一次意圖，重試不換鍵；鍵只在同一個使用者底下比對，別人送同一把鍵當成新的請求。同一把鍵重送：第一次做完了就回第一次的結果；第一次還在處理回 409 `request_in_progress`；請求內容跟第一次不同回 409 `idempotency_key_reused`。
- 每支 endpoint：輸入用 schema 驗證、檢查擁有權。
