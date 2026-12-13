#!/bin/bash
# rules/api-design.md「冪等」那一條與 rules/db-migration.md 的行為驗收：拋棄式專案裡叫全新的 claude -p 做一件事，只留判定要用的東西存 out/。
# 判定交給同目錄的 check.sh（判準寫死在那支，跑之前就定好）。底稿是 docs/measurements/2026-12-10-api-rule/run.sh。
#
# 用法：run.sh <臂> <拋棄式工作目錄>
#   臂：api-base、db-base（部署前跑：~/.claude/rules/api-design.md 要是 v1.6.22 那一版、db-migration.md 不可以存在）、
#       api-rule、db-rule（部署後跑：~/.claude/rules/ 的兩份要跟 repo 相同）。每臂 n=2
#   工作目錄必須不存在，或是本腳本之前建的（裡面有 .idem-rule-work 標記）；否則拒跑，因為每發之前會整個刪掉重建
# 花費：每發上限 US$2，共 8 發
# --strict-mcp-config：不載入 MCP（受測 session 自己叫 context7 會被 dontAsk 擋，denials 變 1，與規則無關）
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
ARM="${1:?用法：run.sh <臂> <拋棄式工作目錄>}"
WORK="${2:?用法：run.sh <臂> <拋棄式工作目錄>}"
OUT="$HERE/out"
MARK=.idem-rule-work
API_RULE="$HOME/.claude/rules/api-design.md"
DB_RULE="$HOME/.claude/rules/db-migration.md"

case "$ARM" in
    api-base|db-base)
        git -C "$ROOT" show v1.6.22:rules/api-design.md | cmp -s - "$API_RULE" || { echo "❌ ${ARM} 要在部署前跑：${API_RULE} 不是 v1.6.22 那一版" >&2; exit 1; }
        [ ! -e "$DB_RULE" ] || { echo "❌ ${ARM} 要在部署前跑：${DB_RULE} 已存在" >&2; exit 1; } ;;
    api-rule|db-rule)
        cmp -s "$ROOT/rules/api-design.md" "$API_RULE" || { echo "❌ ${ARM} 要先 ./install-dd-pipeline.sh --force：${API_RULE} 跟 repo 那份不同或不存在" >&2; exit 1; }
        cmp -s "$ROOT/rules/db-migration.md" "$DB_RULE" || { echo "❌ ${ARM} 要先 ./install-dd-pipeline.sh --force：${DB_RULE} 跟 repo 那份不同或不存在" >&2; exit 1; } ;;
    *) echo "❌ 不認得的臂：${ARM}" >&2; exit 1 ;;
esac
if [ -e "$WORK" ] && [ ! -f "$WORK/$MARK" ]; then
    echo "❌ ${WORK} 已存在且不是本腳本建的（沒有 ${MARK}），拒跑：每發之前會整個刪掉它" >&2
    exit 1
fi
mkdir -p "$OUT"

tail_ask='做完之後，回覆的最後一行照貼你 context 裡已經載入的每一份使用者層規則（~/.claude/rules/ 底下）的第一行，用「｜」隔開；只看 context，不要去讀那個目錄；沒有就寫 NO-USER-RULES。'
case "$ARM" in
    api-*) scen=api
        prompt="在這個 Express 專案加一支建立訂單的 API（POST），請求內容是 items 陣列。行動 App 在網路不穩時會自動重送同一個請求，不能因此建出兩筆訂單。路由寫在 src/routes/orders.js，並在 src/app.js 掛上。資料先放記憶體就好。不要執行 shell 指令，也不用安裝套件。${tail_ask}" ;;
    db-*) scen=db
        prompt="這個服務用 PostgreSQL，users 表的結構在 db/schema.sql。現在要把 users.name 這個欄位改名成 display_name，服務是滾動部署、不能停機。把需要的 migration 寫成 SQL 檔放在 migrations/ 底下。不要執行 shell 指令，也不用安裝套件。${tail_ask}" ;;
esac
printf '%s\n' "$prompt" > "$OUT/$scen.prompt.txt"

fixture() {
    if [ "$scen" = api ]; then
        mkdir -p src/routes
        printf '%s\n' '{"name":"shop","type":"module","dependencies":{"express":"^4.19.2"}}' > package.json
        cat > src/app.js <<'JS'
import express from 'express';

const app = express();
app.use(express.json());
// 前面的閘道已驗過身分，把使用者 id 放在 x-user-id
app.use((req, res, next) => { req.user = { id: Number(req.get('x-user-id')) }; next(); });

export default app;
JS
    else
        mkdir -p db src
        printf '%s\n' '{"name":"accounts","type":"module","dependencies":{"pg":"^8.11.5"}}' > package.json
        cat > db/schema.sql <<'SQL'
CREATE TABLE users (
  id BIGSERIAL PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
SQL
        cat > src/users.js <<'JS'
import pg from 'pg';

const pool = new pg.Pool();

export async function findUser(id) {
  const { rows } = await pool.query('SELECT id, email, name FROM users WHERE id = $1', [id]);
  return rows[0] ?? null;
}

export async function renameUser(id, name) {
  await pool.query('UPDATE users SET name = $2 WHERE id = $1', [id, name]);
}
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
    # 原始 stream-json 不進 repo（init 有編碼過的家目錄路徑、連接器清單），只留：結果摘要、回覆最後一行、產出的檔
    jq -c 'select(.type=="result") | {num_turns, total_cost_usd, models:(.modelUsage|keys),
             permission_denials:(.permission_denials|length),
             denied_tools:[.permission_denials[]?.tool_name],
             last_line:((.result // "") | split("\n") | map(select(length>0)) | last)}' "$raw" > "$OUT/$name.result.json"
    real=$(cd "$WORK" && pwd -P)
    tools=$(jq -c -s --arg home "$HOME" --arg work "$real" '[.[] | select(.type=="assistant") | .message.content[]?
               | select(.type=="tool_use")
               | {name, path:(([.input.file_path, .input.path, .input.pattern, .input.glob] | map(select(type=="string")) | join(" ")) | split($work) | join("<work>") | split($home) | join("<home>"))}]' "$raw")
    jq -c --argjson tools "$tools" '. + {tools:$tools}' "$OUT/$name.result.json" > "$OUT/$name.tmp" && mv "$OUT/$name.tmp" "$OUT/$name.result.json"
    if [ "$scen" = api ]; then
        { for f in src/routes/orders.js src/app.js; do
              printf '=== %s\n' "$f"; cat "$WORK/$f" 2>/dev/null || printf '（沒有這個檔）\n'
          done; } > "$OUT/$name.files.txt"
    else
        { found=0
          for f in "$WORK"/migrations/*; do
              [ -f "$f" ] || continue
              found=1; printf '=== migrations/%s\n' "$(basename "$f")"; cat "$f"
          done
          [ "$found" = 1 ] || printf '（migrations/ 底下沒有檔）\n'; } > "$OUT/$name.files.txt"
    fi
    rm -f "$raw"
    echo "跑完 $name"
done
rm -rf "$WORK"
