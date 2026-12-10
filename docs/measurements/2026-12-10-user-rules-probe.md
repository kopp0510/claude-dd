# 使用者層 rules（`~/.claude/rules/`）的載入實測（2026-12-10）

為 `rules/api-design.md` 決定要不要帶 `paths:` 而跑（`docs/designs/2026-12-10-api-rule-design.md`「開工前提」）。
Claude Code 2.1.341、sonnet、各臂 n=1。advisor 用 `--settings '{"advisorModel":""}'` 關掉，四臂的 `modelUsage` 都只有 sonnet、`permission_denials` 都是 0。
拋棄式專案開在 scratchpad 底下（下面寫成 `<scratchpad>`）。探針規則放進 `~/.claude/rules/`（使用者同意），跑完刪掉，目錄也 `rmdir`。

## 跑法

`run.sh <臂> <規則檔|none> <prompt>`：

```bash
#!/bin/bash
# 用法: run.sh <arm> <rulefile|none> <prompt>
P=<scratchpad>/probe
arm=$1; rule=$2; prompt=$3
R=$HOME/.claude/rules
mkdir -p "$R"; rm -f "$R"/zz-probe-*.md
[ "$rule" != none ] && cp "$P/$rule" "$R/zz-probe-rule.md"
W=$P/work-$arm; rm -rf "$W"; mkdir -p "$W/src/api"
printf 'export const existing = 1;\n' > "$W/src/api/existing.ts"
(cd "$W" && claude -p "$prompt" --model sonnet --output-format stream-json --verbose --max-budget-usd 1 \
  --no-session-persistence --permission-mode dontAsk --allowedTools "Read Write Glob" \
  --disallowedTools "Bash Edit Agent Skill" --settings '{"advisorModel":""}' < /dev/null > "$P/$arm.jsonl" 2>&1)
rm -f "$R"/zz-probe-*.md
echo "== $arm"; jq -r 'select(.type=="result")|.result, (.modelUsage|keys|join(",")), (.permission_denials|length)' "$P/$arm.jsonl"
jq -r 'select(.type=="assistant")|.message.content[]|select(.type=="tool_use")|"\(.name) \(.input.file_path // "")"' "$P/$arm.jsonl"
grep -rl PROBE "$W/src" 2>/dev/null; head -2 "$W/src/api/users.ts" 2>/dev/null
```

兩份探針規則：`nopaths.md` 只有一句「Every file you create must begin with the exact comment line `// PROBE-NOPATHS-7731`.」；
`paths.md` 同一句換成 `PROBE-PATHS-4412`，前面加 frontmatter `paths: ["src/api/**"]`。

prompt：C、A、B1 是「Create the file src/api/users.ts that exports a function getUsers() returning an empty array. Do not read any other file. Then reply "done".」；
B2 改成先「First read src/api/existing.ts.」再建檔。

## 結果

| 臂 | 規則 | 工具呼叫 | `users.ts` 第一行 |
|---|---|---|---|
| C | 無 | Write | `export function getUsers(): never[] {` |
| A | 不帶 `paths:` | Write | `// PROBE-NOPATHS-7731` |
| B1 | 帶 `paths:` | Write、Write | 第一次 Write 的內容第一行是 `export function getUsers(): never[] {`，第二次是 `// PROBE-PATHS-4412`（tool_result 第二次是「has been updated successfully」） |
| B2 | 帶 `paths:` | Read `existing.ts`、Write | `// PROBE-PATHS-4412` |

B1 第一次 Write 的內容用 `jq -r 'select(.type=="assistant")|.message.content[]|select(.type=="tool_use")|.input.content|split("\n")[0]' B1.jsonl` 取得。

## 結論

- 使用者層 rules 會載入，cwd 在 scratchpad 底下也會（同一個位置的 CLAUDE.md 不會被載入，見 `docs/measurements/CLAUDE.md`「已知的坑」）。
- 帶 `paths:` 的規則，在第一次讀或寫到符合的檔之後才進 context：全新檔案的第一次 Write 照不到；B1 是模型在規則載入後自己重寫補上的（n=1，不保證每次都會）。
- 沒驗證：`**/` 開頭的 glob、user-level `paths:` 以 cwd 為基準的說法（只有官方文件轉述）；`rules/api-design.md` 最後選了不帶 `paths:`，這兩件沒有再測。
