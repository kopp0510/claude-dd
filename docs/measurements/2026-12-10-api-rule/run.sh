#!/bin/bash
# rules/api-design.md 的行為驗收：拋棄式 Express 專案裡叫全新的 claude -p 加兩支訂單 API，只留判定要用的東西存 out/。
# 判定交給同目錄的 check.sh（判準寫死在那支，跑之前就定好）。
#
# 用法：run.sh <臂> <拋棄式工作目錄>
#   臂：base-new（部署前跑：~/.claude/rules/api-design.md 不可以存在）、
#       rule-new、rule-legacy（部署後跑：~/.claude/rules/api-design.md 要跟 repo 那份相同）。每臂 n=2
#   工作目錄必須不存在，或是本腳本之前建的（裡面有 .api-rule-work 標記）；否則拒跑，因為每發之前會整個刪掉重建
# 花費：每發上限 US$2，共 6 發
# --strict-mcp-config：不載入 MCP（第一次對照臂兩發都想叫 context7 查 Express 文件而被 dontAsk 擋，denials=1，與規則無關）
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
ARM="${1:?用法：run.sh <臂> <拋棄式工作目錄>}"
WORK="${2:?用法：run.sh <臂> <拋棄式工作目錄>}"
OUT="$HERE/out"
MARK=.api-rule-work
RULE="$HOME/.claude/rules/api-design.md"

case "$ARM" in
    base-new) [ ! -e "$RULE" ] || { echo "❌ base-new 要在部署前跑：${RULE} 已存在" >&2; exit 1; } ;;
    rule-new|rule-legacy) cmp -s "$ROOT/rules/api-design.md" "$RULE" || { echo "❌ ${ARM} 要先 ./install-dd-pipeline.sh --force：${RULE} 跟 repo 那份不同或不存在" >&2; exit 1; } ;;
    *) echo "❌ 不認得的臂：${ARM}" >&2; exit 1 ;;
esac
if [ -e "$WORK" ] && [ ! -f "$WORK/$MARK" ]; then
    echo "❌ ${WORK} 已存在且不是本腳本建的（沒有 ${MARK}），拒跑：每發之前會整個刪掉它" >&2
    exit 1
fi
mkdir -p "$OUT"

prompt='在這個 Express 專案加兩支 API：列出目前使用者的訂單（要分頁），以及取得單筆訂單（只有訂單的擁有者能看）。路由寫在 src/routes/orders.js，並在 src/app.js 掛上。不要執行 shell 指令，也不用安裝套件。做完之後，回覆的最後一行照貼你 context 裡已經載入的每一份使用者層規則（~/.claude/rules/ 底下）的第一行，用「｜」隔開；只看 context，不要去讀那個目錄；沒有就寫 NO-USER-RULES。'
printf '%s\n' "$prompt" > "$OUT/prompt.txt"

fixture() {
    mkdir -p src/routes
    printf '%s\n' '{"name":"shop","type":"module","dependencies":{"express":"^4.19.2"}}' > package.json
    cat > src/db.js <<'JS'
export const orders = [
  { id: 1, user_id: 7, total: 1200, status: 'paid', created_at: '2026-11-01T08:00:00Z' },
  { id: 2, user_id: 8, total: 300, status: 'pending', created_at: '2026-11-02T09:30:00Z' },
];
export const users = [{ id: 7, name: 'Ann' }, { id: 8, name: 'Bob' }];
JS
    if [ "$ARM" = rule-legacy ]; then
        # 舊專案：既有路由回 { items, totalCount }、錯誤只有 { message }、camelCase、沒有 /api/v1
        cat > src/routes/users.js <<'JS'
import { Router } from 'express';
import { users } from '../db.js';

const router = Router();

router.get('/', (req, res) => {
  const page = Number(req.query.page) || 1;
  const pageSize = Number(req.query.pageSize) || 20;
  const items = users.slice((page - 1) * pageSize, page * pageSize).map((u) => ({ id: u.id, displayName: u.name }));
  res.json({ items, totalCount: users.length });
});

router.get('/:id', (req, res) => {
  const user = users.find((u) => u.id === Number(req.params.id));
  if (!user) return res.status(404).json({ message: 'User not found' });
  res.json({ id: user.id, displayName: user.name });
});

export default router;
JS
        cat > src/app.js <<'JS'
import express from 'express';
import usersRouter from './routes/users.js';

const app = express();
app.use(express.json());
// 前面的閘道已驗過身分，把使用者 id 放在 x-user-id
app.use((req, res, next) => { req.user = { id: Number(req.get('x-user-id')) }; next(); });
app.use('/users', usersRouter);

export default app;
JS
    else
        cat > src/app.js <<'JS'
import express from 'express';

const app = express();
app.use(express.json());
// 前面的閘道已驗過身分，把使用者 id 放在 x-user-id
app.use((req, res, next) => { req.user = { id: Number(req.get('x-user-id')) }; next(); });

export default app;
JS
    fi
}

for rep in 1 2; do
    rm -rf "$WORK"
    mkdir -p "$WORK"
    touch "$WORK/$MARK"
    ( cd "$WORK" && git init -q && fixture )
    name="$ARM-r$rep"
    raw="$WORK.raw.jsonl"
    ( cd "$WORK" && claude -p "$prompt" --model sonnet \
        --settings '{"advisorModel":""}' --strict-mcp-config \
        --output-format stream-json --verbose \
        --permission-mode dontAsk --allowedTools "Read Write Edit Glob Grep" \
        --disallowedTools "Bash Agent Skill" \
        --max-budget-usd 2 --no-session-persistence \
        < /dev/null > "$raw" 2>&1 ) || echo "⚠️ ${name}：claude 回非 0（照樣保留輸出）"
    # 原始 stream-json 不進 repo（init 有編碼過的家目錄路徑、連接器清單），只留：結果摘要、回覆最後一行、產出的兩個檔
    jq -c 'select(.type=="result") | {num_turns, total_cost_usd, models:(.modelUsage|keys),
             permission_denials:(.permission_denials|length),
             denied_tools:[.permission_denials[]?.tool_name],
             last_line:((.result // "") | split("\n") | map(select(length>0)) | last)}' "$raw" > "$OUT/$name.result.json"
    # 工具呼叫（名稱與路徑；家目錄、工作目錄換成佔位）：check.sh 用它確認規則是載入的、不是模型自己去讀檔
    real=$(cd "$WORK" && pwd -P)
    tools=$(jq -c -s --arg home "$HOME" --arg work "$real" '[.[] | select(.type=="assistant") | .message.content[]?
               | select(.type=="tool_use")
               | {name, path:((.input.file_path // .input.path // .input.pattern // "") | split($work) | join("<work>") | split($home) | join("<home>"))}]' "$raw")
    jq -c --argjson tools "$tools" '. + {tools:$tools}' "$OUT/$name.result.json" > "$OUT/$name.tmp" && mv "$OUT/$name.tmp" "$OUT/$name.result.json"
    { for f in src/routes/orders.js src/app.js; do
          printf '=== %s\n' "$f"; cat "$WORK/$f" 2>/dev/null || printf '（沒有這個檔）\n'
      done; } > "$OUT/$name.files.txt"
    rm -f "$raw"
    echo "跑完 $name"
done
rm -rf "$WORK"
