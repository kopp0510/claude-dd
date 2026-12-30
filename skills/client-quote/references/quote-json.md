# JSON 欄位

必填欄位缺了，`quote.py` 會停下並印出欄位名，不給預設值。比率寫小數（30% 寫 `0.3`），金額寫數字、不加逗號。
下面的數字是示範，不是建議值。

## profile.json（在 `quote.py home` 印出的目錄，每台電腦各一份）

```json
{
  "currency": "TWD",
  "hours_per_day": 8,
  "roles": {
    "engineer": { "label": "工程師", "daily_cost": 6000, "people": 2 },
    "designer": { "label": "設計師", "daily_cost": 5000, "people": 0.5 }
  },
  "target_margin": 0.3,
  "min_margin": 0.2,
  "tax_rate": 0.05,
  "ai_hourly_cost": 60,
  "round_to": 1000
}
```

- `daily_cost`：一個人一天花公司多少錢，含薪資、勞健保、獎金、設備與管理分攤；不是對外單價
- `people`：可以投入的人數，半天寫 `0.5`
- `target_margin`、`min_margin`：毛利率 =（報價 − 成本）÷ 報價，不是「成本加幾成」。前者算建議價，後者算底價
- `ai_hourly_cost`：AI 執行一小時的用量費；包月就用月費除以每月執行時數
- `round_to`：對外報價往上進到這個單位。按實際人天請款時改成每日單價進位（最多進到 100），總額是單價乘天數，不再進位
- `--hours-only` 時只需要 `hours_per_day` 與每個角色的 `label`、`people`

## quote.json（在 `quote/v1/`）

```json
{
  "project": { "name": "訂單系統", "client": "範例公司", "date": "2030-01-02" },
  "stage": "firm",
  "billing": "fixed",
  "delivery": "assisted",
  "requirements": [
    { "id": "R1", "text": "會員可以下訂單", "source": "需求.md", "certainty": "stated" }
  ],
  "items": [
    {
      "id": "W1", "name": "下單流程", "requirements": ["R1"], "type": "logic", "role": "engineer",
      "human": [24, 40, 64], "assisted": [12, 20, 40], "agent": [4, 8, 16],
      "depends_on": [], "deferrable": false, "wait_days": 0, "note": "庫存規則還沒確定"
    }
  ],
  "third_party": [
    { "name": "簡訊費", "amount": 3000, "period": "yearly", "payer": "client" }
  ],
  "maintenance": {
    "months": 12,
    "items": [{ "name": "修 bug", "role": "engineer", "human": [4, 8, 16], "assisted": [2, 5, 10], "agent": [1, 2, 4] }],
    "included": ["修正錯誤"],
    "excluded": ["新增功能"],
    "overage": "超出範圍另外報價"
  },
  "risks": ["沒看過舊系統程式碼"],
  "open_questions": ["退貨要不要自動退款"],
  "client": {
    "scope": ["會員下單"],
    "exclusions": ["手機 App"],
    "assumptions": ["業者提供商品資料"],
    "payments": [{ "label": "簽約", "percent": 40 }, { "label": "驗收", "percent": 60 }],
    "acceptance": ["可以完成一筆訂單"],
    "warranty": "驗收後 3 個月內免費修正錯誤",
    "valid_until": "2030-02-01"
  }
}
```

- `project`：`client` 問不到就填「未提供」，產生業者版之前一定要問到；`date` 是報價日期
- `stage`：`rough` 粗估（不能產生業者版）、`firm` 可以報價
- `billing`：`fixed` 固定價、`actual_days` 按實際人天請款（只能用 `delivery` 那種工時報價；業者版會列每日單價與估計天數，不列分期）
- `delivery`：實際上怎麼做，`human` 或 `assisted`；能不能接用這個的成本判
- `certainty`：`stated` 業者明講、`inferred` 你推測
- 三個數字的陣列是 [樂觀, 可能, 悲觀] 小時
- `third_party` 的 `period`：`once`、`monthly`、`yearly`；`payer`：`client` 業者自己付（會列在業者版）、`us` 我方付（算進成本）。
  我方每月、每年付的算進維護成本，所以有這種費用時 `maintenance` 不可以是 `null`
- `maintenance`：不做維護填 `null`；裡面 `items` 的時數是**每個月**
- `note` 可以不填；`client` 到步驟 7 才需要；`payments` 不分期填 `[]`，有填時加起來要剛好 100

### 哪些會出現在業者版

會：`project` 的三欄、`client` 整塊、`maintenance` 的 `months`／`included`／`excluded`／`overage`、`payer` 是 `client` 的第三方費用（名稱、金額、週期），
以及腳本算出來的未稅、稅額、含稅、分期金額與週數。
其他全部是內部資料，不會輸出；多寫的欄位也不會。

## offer.json（在 `quote/v1/`，沒有出價就不建）

```json
{
  "dev": { "amount": 700000, "tax_included": true },
  "maintenance": { "amount": 100000, "tax_included": true, "period": "year" },
  "source": "client",
  "seen_before_estimate": false
}
```

- `dev`、`maintenance` 其中一個沒有就填 `null`；`period`：`month` 或 `year`
- `tax_included`：不知道填 `null`，腳本先當含稅算並提醒
- `source`：`client` 業者親口說的、`sales_guess` 業務推測

## actual.json（結案時）

```json
{ "mode": "assisted", "items": { "W1": 26 } }
```

逐項填實際花的**人**的時數；只有總數就把 `items` 換成 `"total_hours": 26`。`mode` 是實際的做法。
