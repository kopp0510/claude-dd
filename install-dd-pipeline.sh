#!/bin/bash

# ═══════════════════════════════════════════════════════════════════
# DD Pipeline 安裝程式
# 基於多種 Driven Development 方法論的自動化開發流程
# ═══════════════════════════════════════════════════════════════════

set -e

# 顏色定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# 符號定義
CHECK="✅"
CROSS="❌"
WARN="⚠️"
INFO="📋"
ROCKET="🚀"

# 路徑定義
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # 本 repo 根目錄（部署來源）
CLAUDE_DIR="$HOME/.claude"
COMMANDS_DIR="$CLAUDE_DIR/commands"
TEMPLATES_DIR="$CLAUDE_DIR/templates/dd"
AGENTS_DIR="$CLAUDE_DIR/agents"
SKILLS_DIR="$CLAUDE_DIR/skills"
SCRIPTS_DIR="$CLAUDE_DIR/scripts"
OUTPUT_STYLES_DIR="$CLAUDE_DIR/output-styles"
RULES_DIR="$CLAUDE_DIR/rules"
WORKFLOWS_DIR="$CLAUDE_DIR/workflows"       # skill 附帶的 Workflow 腳本（見 install_skill_workflows）

# Skills 部署清單（使用率盤點制：只保留實證常用的元件，其餘刪除、git 歷史可回溯）
# 註：原 misc 桶（11 skills / 5 NS commands）與 deprecated 桶（34 skills /
# 17 agents / 6 dd 指令 / 13 NS commands）均已於 2026-08-04 刪除。
PROMOTED_SKILLS=(
    "client-quote"           # user-invoked（disable-model-invocation）：業者需求估價，附 Python 標準庫腳本
    "code-simplifier"
    "dd-loop"                # 8 步迴圈的做法細則：全域 §3.9 明寫呼叫
    "design-brainstorm"
    "frontend-design"
    "gate-guard"             # 只有 hook 的 plugin：擋 Claude 用 --no-verify 繞過 CLAUDE.md gate
    "plan-review"
    "security-audit"         # user-invoked（disable-model-invocation）；vendored 自 cloudflare/security-audit-skill
    "self-improving-agent"
    "task-planner"
    "tech-diagram-gif"
    "verification-gate"
    "worktree-manager"
    "writing-great-skills"   # user-invoked（disable-model-invocation），零 context 稅
)

# 部署集合
BUILTIN_SKILLS=("${PROMOTED_SKILLS[@]}")
ALL_SKILLS=("${PROMOTED_SKILLS[@]}")

# Agents（同 skills 的盤點基準）
# - PROMOTED：實證用過（senior-devops、security-auditor）+ 2 個官方 agent 本地備份
#   （code-simplifier、code-reviewer；plugin 未裝時的 fallback，確保離線/新環境可用）
PROMOTED_AGENTS=(
    "code-simplifier"
    "code-reviewer"
    "senior-devops"
    "security-auditor"
)

BUILTIN_AGENTS=("${PROMOTED_AGENTS[@]}")
ALL_AGENTS=("${PROMOTED_AGENTS[@]}")

# DD commands（平面 .md 檔案）
# 2026-07-23 重整：dd-init 改造為「6 步開發迴圈」初始化；原多階段 pipeline
# （dd-start/arch/approve/dev/test/dx）已於 2026-08-04 刪除，見 git 歷史
DD_COMMANDS=(
    "dd-init"
    "dd-stop"
    "dd-agents"
)

ALL_DD_COMMANDS=("${DD_COMMANDS[@]}")

# 命名空間 commands（目錄型）。2026-11-15 起是空的：唯一的 workflow-review 退場了（見 UPGRADING.md）。
# 部署、比對、解除安裝的程式碼都留著，加回名字就會動
NS_COMMANDS=()

ALL_NS_COMMANDS=("${NS_COMMANDS[@]}")

# 輔助腳本（部署到 ~/.claude/scripts/；check-claude-md.sh 由 /dd-init 掛進專案 pre-commit）
DD_SCRIPTS=(
    "check-claude-md.sh"
    "dd-init-upgrade.sh"
    "dd-stop.sh"
    "dd-agents-md.sh"
)

# Output styles（部署到 ~/.claude/output-styles/；使用者用 /output-style 自己開關，安裝不改任何 outputStyle 設定）
DD_OUTPUT_STYLES=(
    "adhd.md"
)

# 使用者層規則（部署到 ~/.claude/rules/；不帶 paths: 的規則每個專案的每個 session 都會載入）
DD_RULES=(
    "api-design.md"
    "db-migration.md"
)

# 必要的 MCP
REQUIRED_MCP=(
    "playwright"
)

# 可選的 MCP
OPTIONAL_MCP=(
    "context7"
    "sequential-thinking"
    "serena"
    "google-docs"
    "googleDrive"
)

# 官方 Plugins
OFFICIAL_PLUGINS=(
    "claude-md-management"
    "skill-creator"
)

PLUGINS_MARKETPLACE="claude-plugins-official"

# 輔助函數
print_header() {
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}═══════════════════════════════════════════════════════════════════${NC}"
    echo ""
}

print_step() {
    echo -e "${BLUE}${INFO} 步驟 $1：$2${NC}"
}

print_success() {
    echo -e "├── $1: ${GREEN}${CHECK}${NC}"
}

print_fail() {
    echo -e "├── $1: ${RED}${CROSS}${NC}"
}

print_warn() {
    echo -e "├── $1: ${YELLOW}${WARN}${NC}"
}

print_last_success() {
    echo -e "└── $1: ${GREEN}${CHECK}${NC}"
}

print_last_fail() {
    echo -e "└── $1: ${RED}${CROSS}${NC}"
}

# 檢查指令是否存在
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# 檢查目錄是否存在
dir_exists() {
    [ -d "$1" ]
}

# 檢查檔案是否存在
file_exists() {
    [ -f "$1" ]
}

# 互動詢問（read 的安全包裝）：非互動環境（curl | bash、CI）下 read 遇 EOF
# 會在 set -e 之下中止整個腳本，故互動詢問一律經此函式 — 無 TTY 時採用預設值
# 結果放在 REPLY
ask() {
    local prompt="$1" default="$2"
    if [ -t 0 ]; then
        read -r -p "$prompt" REPLY || REPLY=""
        REPLY="${REPLY:-$default}"
    else
        REPLY="$default"
        echo "${prompt}${default}（非互動環境，採用預設值）"
    fi
}

# 覆蓋既有部署前先備份到 ~/.claude/backups/（每次執行共用一個備份目錄），
# 防止使用者對已部署檔案的本地修改被無聲抹除
BACKUP_ROOT=""
backup_before_overwrite() {
    local category="$1" target="$2"
    [ -e "$target" ] || return 0
    if [ -z "$BACKUP_ROOT" ]; then
        BACKUP_ROOT="$CLAUDE_DIR/backups/pre-install-$(date +%Y-%m-%d-%H%M%S)"
    fi
    mkdir -p "$BACKUP_ROOT/$category"
    if [ -L "$target" ] && [ -f "$target" ]; then
        # 目標是指向檔案的 symlink：備份它指到的內容。GNU 的 cp -r 只複製連結本身，
        # 呼叫端接著 cp 寫穿連結，備份讀出來就變成新內容（macOS 的 cp -r 會跟著連結，所以只在 Linux 丟）
        cp -L "$target" "$BACKUP_ROOT/$category/"
    else
        cp -r "$target" "$BACKUP_ROOT/$category/"
    fi
}

print_backup_notice() {
    if [ -n "$BACKUP_ROOT" ]; then
        echo -e "${YELLOW}📦 覆蓋前的舊版已備份至：${BACKUP_ROOT}（確認無需保留後可刪）${NC}"
        echo ""
    fi
}

# 用 jq 就地改寫 JSON 檔：先寫暫存檔，成功才回寫原檔
# 回寫用 cat 而非 mv，保留原檔 inode / 權限 / symlink 身分（settings.json 可能被
# dotfiles 管理器 symlink 到別處，mv 會把它換成獨立實體檔且權限變 0600）
# 失敗（JSON 損毀等）回傳 1 且原檔不動，呼叫端須用 `|| ...` 接住，以免 set -e 中止安裝
# 空檔、只有空白、頂層不是物件、檔案裡不只一個 JSON 值也算失敗：jq 對空輸入 exit 0 而且什麼都不印
# （照著寫回去就是「回報成功、實際沒寫」），對 null 會把整個檔改寫成物件，對 `{} {}` 會兩個都改再黏著寫回；
# python3 那條對這幾種都報錯，兩條要一致。用 -s 把整個檔收成陣列再檢查「剛好一個、而且是物件」：
# 不加 -s 的 `jq -e` 只看最後一個值，`null {}` 會被放行
# 用法：jq_inplace <檔案> <jq 參數...>
jq_inplace() {
    local file="$1"
    shift
    jq -e -s 'length == 1 and (.[0] | type) == "object"' "$file" >/dev/null 2>&1 || return 1
    local tmp
    tmp=$(mktemp)
    if jq "$@" "$file" > "$tmp"; then
        cat "$tmp" > "$file" || { rm -f "$tmp"; return 1; }
        rm -f "$tmp"
    else
        rm -f "$tmp"
        return 1
    fi
}

# python3 版就地改寫：讀入 JSON 為 data，執行變更敘述後寫回原檔（open('w') 截斷
# 寫入，同樣保留 inode / symlink）。變更敘述透過 env 取用 KEY=VAL 參數。
# 呼叫端撰寫變更敘述時：用單引號或 quoted heredoc（避免 shell 先展開 $），
# 且首行不得縮排（敘述會原樣插入 python 原始碼頂層）
# 失敗（JSON 損毀等）回傳非零且原檔不動（載入失敗即退出，不會走到寫入）；頂層不是物件也算失敗（同 jq_inplace）
# 讀檔用 utf-8-sig：開頭有 UTF-8 BOM 時 jq 會略過它照常解析，python 預設的 utf-8 會報錯；
# 本檔所有用 python3 讀 JSON 的地方都一樣（兩條路徑寫回時都不帶 BOM）
py_inplace() {
    local file="$1" mutate="$2"
    shift 2
    env JSON_FILE="$file" "$@" python3 -c "
import json, os
env = os.environ
path = env['JSON_FILE']
with open(path, encoding='utf-8-sig') as f:
    data = json.load(f)
if not isinstance(data, dict):
    raise SystemExit(1)
$mutate
with open(path, 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write('\n')
"
}

# 就地改寫 JSON 的統一入口：有 jq 用 jq，否則用 python3（install_plugins 已保證其一存在）
# KEY=VAL 參數同時提供給 jq（--arg KEY VAL）與 python（環境變數），兩邊用同名取值
# 失敗回傳非零且原檔不動，呼叫端須以 `|| ...` 接住，以免 set -e 中止安裝
# 用法：json_edit <檔案> <jq filter> <python 變更敘述> [KEY=VAL ...]
json_edit() {
    local file="$1" jq_filter="$2" py_mutate="$3"
    shift 3
    if command_exists "jq"; then
        local jq_args=() kv
        for kv in "$@"; do
            jq_args+=(--arg "${kv%%=*}" "${kv#*=}")
        done
        jq_inplace "$file" "${jq_args[@]}" "$jq_filter"
    else
        py_inplace "$file" "$py_mutate" "$@"
    fi
}

# 顯示使用說明
show_help() {
    echo "DD Pipeline 安裝程式"
    echo ""
    echo "用法: $0 [選項]"
    echo ""
    echo "選項:"
    echo "  --check             只檢查環境（不安裝）"
    echo "  --force             例行更新用：同一般安裝，另外全域 CLAUDE.md 不問直接覆蓋（先備份）"
    echo "  --commands-only     只安裝 DD Commands（不安裝 skills）"
    echo "  --uninstall         移除 DD Pipeline（本 repo 部署過的檔案，並取消登記官方 Plugin）"
    echo "  --yes               跳過 --uninstall 的確認詢問（供自動化使用；"
    echo "                      其餘互動詢問於非互動環境一律採預設值）"
    echo "  --update            更新 skills/agents 到最新版"
    echo "  --help              顯示此說明"
    echo ""
    echo "安裝內容："
    echo "  - ${#PROMOTED_SKILLS[@]} 個 Skills（實證常用）"
    echo "  - ${#PROMOTED_AGENTS[@]} 個 Agents（2 個實證 + 2 個官方備份）"
    echo "  - ${#OFFICIAL_PLUGINS[@]} 個官方 Plugin（claude-md-management：巢狀 CLAUDE.md 維護依賴；skill-creator：skill 建立與 eval）"
    echo "  - ${#DD_COMMANDS[@]} 個 DD Command（dd-init：8 步開發迴圈初始化；dd-stop：暫停與恢復迴圈；dd-agents：記憶檔從 CLAUDE.md 轉成 AGENTS.md）+ ${#NS_COMMANDS[@]} 個命名空間 Command"
    local style_list
    style_list=$(printf '%s ' "${DD_OUTPUT_STYLES[@]}")
    echo "  - ${#DD_OUTPUT_STYLES[@]} 個 Output Style（${style_list% }；用 /output-style 開關）"
    local rule_list
    rule_list=$(printf '%s ' "${DD_RULES[@]}")
    echo "  - ${#DD_RULES[@]} 個使用者層規則（${rule_list% }；部署到 ~/.claude/rules/，每個專案都會載入）"
    echo "  - 1 個全域 CLAUDE.md（互動式比對覆蓋）"
    echo ""
}

# 自動壓縮視窗（context 長到多少 token 時 Claude Code 自動壓縮）的設定狀態。只讀、不改檔。回傳其中一個字：
#   env         這個 shell 的環境變數 CLAUDE_CODE_AUTO_COMPACT_WINDOW 是 100000–1000000 的純數字（不讀檔）
#   envodd      那個環境變數非空、但不是上面那種值（5、0400000、200k、abc）
#   unparseable settings.json 解析不了，或內容不是「剛好一個物件」
#   all         最上層 autoCompactWindow 是有效值（個別模型另外有沒有值都回這個）
#   outofrange  最上層有這個鍵、不是 null、也不是有效值（範圍外、非整數、字串、布林）
#   permodel    最上層沒有這個鍵（或是 null），modelSettings 底下至少一個模型是有效值
#   none        檔案不存在，或兩處都沒有有效值（只看 ~/.claude/settings.json；專案層等其他設定檔沒查，印出的句子要照實講）
#   unknown     缺 jq 與 python3，檔案裡有這個鍵的字樣（只有字串證據）
# 「有效值」= 100000–1000000 之間、值是整數的數字（400000.0 算、布林不算）；範圍取自官方文件 settings-reference 的 autoCompactWindow 條目（2026-11-15 讀的）。
# 比大小用的是轉成浮點數之後的值（99999.99999999999999999 等於 100000，算有效）。
# 個別模型的值不是有效值（"auto"、布林、範圍外）就當那一格沒有有效值；modelSettings 或某個模型的值不是物件時略過。
# jq 與 python3 兩條路徑的型別護欄要對齊，改任何一條先跑 tests/test-install.sh 的 T2（acw 那幾列）。
# 已知沒對齊的輸入（2026-11-15 審查時實測，都要刻意造才會有）：小寫的 nan（jq 收、python3 不收）、幾千層的巢狀（兩邊的深度上限不同）。
# 只認這個 shell 的環境變數，不認 settings.json 的 env 區塊（官方文件沒說那樣設有沒有效）。
autocompact_state() {
    local file="$1" out="" env_val="${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-}"

    if [ -n "$env_val" ]; then
        # 先確定整個值是「1–9 開頭、最多 7 位的一串數字」才拿去比大小：
        # 開頭是 0、或長到超出整數範圍的值丟給 [ -ge ] 會印 shell 錯誤
        case "$env_val" in
            *[!0-9]*|0*) echo "envodd"; return ;;
        esac
        if [ "${#env_val}" -le 7 ] && [ "$env_val" -ge 100000 ] && [ "$env_val" -le 1000000 ]; then
            echo "env"
        else
            echo "envodd"
        fi
        return
    fi

    file_exists "$file" || { echo "none"; return; }

    if command_exists "jq"; then
        # -s 與「剛好一個頂層物件」的理由同 plugin_enabled_state。
        # `. * 1`：jq 拿數字字面值的原樣比大小，先算一次換成浮點數，結論才跟 python3 的 float 一樣（jq 1.7、1.7.1、1.8.1 實測）
        out=$(jq -r -s '
            def valid: type == "number" and ((. * 1) as $n | $n >= 100000 and $n <= 1000000 and $n == ($n | floor));
            if length != 1 or (.[0] | type) != "object" then error("not a single top-level object")
            else .[0] as $d
                | if ($d | has("autoCompactWindow")) and $d.autoCompactWindow != null then
                      (if ($d.autoCompactWindow | valid) then "all" else "outofrange" end)
                  else ($d.modelSettings // {}) as $m
                      | if ($m | type) != "object" then "none"
                        elif ([$m[] | select(type == "object") | .autoCompactWindow | select(valid)] | length) > 0 then "permodel"
                        else "none" end
                  end
            end' "$file" 2>/dev/null) || out=""
    elif command_exists "python3"; then
        out=$(SETTINGS_FILE="$file" python3 -c '
import json, os, sys
# 跟 jq 對齊的兩處：不合法的 UTF-8 位元組換成替代字元照樣解析；幾千位的整數照收（python 預設超過 4300 位就報錯，3.13.2 實測；沒有這個設定的舊版不用放寬）
if hasattr(sys, "set_int_max_str_digits"):
    sys.set_int_max_str_digits(0)
try:
    with open(os.environ["SETTINGS_FILE"], encoding="utf-8-sig", errors="replace") as f:
        data = json.load(f)
except Exception:
    sys.exit(1)
if not isinstance(data, dict):
    sys.exit(1)
def valid(v):
    # 範圍先比：NaN 與無限大不會走到 int()；布林雖是 int 的子類別，但 True 等於 1、過不了範圍
    return isinstance(v, (int, float)) and 100000 <= v <= 1000000 and v == int(v)
top = data.get("autoCompactWindow")
if top is not None:
    print("all" if valid(top) else "outofrange")
else:
    models = data.get("modelSettings")
    hit = isinstance(models, dict) and any(
        isinstance(m, dict) and valid(m.get("autoCompactWindow")) for m in models.values())
    print("permodel" if hit else "none")
' 2>/dev/null) || out=""
    else
        # 兩者皆缺：只有字串證據，鍵在也證明不了值有沒有效、設在哪一層
        grep -q '"autoCompactWindow"' "$file" 2>/dev/null && echo "unknown" || echo "none"
        return
    fi

    # 空輸出 = 解析失敗或空檔：回報「無從判定」而非「沒設」
    [ -n "$out" ] && echo "$out" || echo "unparseable"
}

# AGENTS.md 要不要跟 CLAUDE.md 一起讀的設定狀態（官方文件 https://code.claude.com/docs/en/memory.md 「Choose which instruction files load」，2026-11-26 讀的）。
# 只讀、不改檔。設定位置是 pluginConfigs → <ID> → options.instructionFiles；v2.1.285 前 ID 是 agents-md@builtin，之後兩個 ID 都讀，
# 所以兩個都查。Claude Code 也讀 --settings 檔與 managed settings，這裡只看 ~/.claude/settings.json。回傳其中一個字：
#   and / or / claudemd / managedonly  值是官方列的四種之一（claude-md-and-agents-md / claude-md-or-agents-md（預設）/ claude-md / managed-only）
#   odd         值是字串、但不是那四種
#   conflict    兩個 ID 都有字串值而且不同（文件沒寫誰贏）
#   none        檔案不存在，或兩個 ID 都沒有字串值（中間任何一層不是物件也算沒有）
#   unparseable settings.json 解析不了，或內容不是「剛好一個物件」
#   unknown     缺 jq 與 python3，檔案裡有 instructionFiles 字樣（只有字串證據）
# 護欄與 autocompact_state 同一套；jq 與 python3 兩條路徑要對齊，改任何一條先跑 tests/test-install.sh 的 T2（agents 那幾列）。
# 已知沒對齊的輸入（2026-11-26 審查時實測，都要刻意造才會有，autocompact_state 也一樣）：小寫的 nan（jq 收、python3 不收）、落單的 surrogate 如 \ud800（jq 不收、python3 收）。
agents_md_state() {
    local file="$1" out=""

    file_exists "$file" || { echo "none"; return; }

    if command_exists "jq"; then
        out=$(jq -r -s '
            def iv($id): .pluginConfigs
                | (if type == "object" then .[$id] else null end)
                | (if type == "object" then .options else null end)
                | (if type == "object" then .instructionFiles else null end)
                | (if type == "string" then . else null end);
            if length != 1 or (.[0] | type) != "object" then error("not a single top-level object")
            else [.[0] | iv("cc-plugin-agents-md@builtin"), iv("agents-md@builtin")] | map(select(. != null)) | unique
                | if length == 0 then "none"
                  elif length > 1 then "conflict"
                  elif .[0] == "claude-md-and-agents-md" then "and"
                  elif .[0] == "claude-md-or-agents-md" then "or"
                  elif .[0] == "claude-md" then "claudemd"
                  elif .[0] == "managed-only" then "managedonly"
                  else "odd" end
            end' "$file" 2>/dev/null) || out=""
    elif command_exists "python3"; then
        out=$(SETTINGS_FILE="$file" python3 -c '
import json, os, sys
# 跟 jq 對齊的兩處同 autocompact_state：不合法的 UTF-8 位元組換成替代字元、幾千位的整數照收
if hasattr(sys, "set_int_max_str_digits"):
    sys.set_int_max_str_digits(0)
try:
    with open(os.environ["SETTINGS_FILE"], encoding="utf-8-sig", errors="replace") as f:
        data = json.load(f)
except Exception:
    sys.exit(1)
if not isinstance(data, dict):
    sys.exit(1)
def iv(i):
    v = data.get("pluginConfigs")
    for k in (i, "options", "instructionFiles"):
        v = v.get(k) if isinstance(v, dict) else None
    return v if isinstance(v, str) else None
vals = sorted(set(v for v in (iv("cc-plugin-agents-md@builtin"), iv("agents-md@builtin")) if v is not None))
names = {"claude-md-and-agents-md": "and", "claude-md-or-agents-md": "or", "claude-md": "claudemd", "managed-only": "managedonly"}
if not vals:
    print("none")
elif len(vals) > 1:
    print("conflict")
else:
    print(names.get(vals[0], "odd"))
' 2>/dev/null) || out=""
    else
        # 只有字串證據：有字樣 → unknown、沒字樣 → none；讀不到檔（grep 回 2）→ unparseable，不講成確定沒設
        local rc=0
        grep -q '"instructionFiles"' "$file" 2>/dev/null || rc=$?
        case "$rc" in 0) echo "unknown" ;; 1) echo "none" ;; *) echo "unparseable" ;; esac
        return
    fi

    [ -n "$out" ] && echo "$out" || echo "unparseable"
}

# 環境檢查樹裡自動壓縮視窗前一行：AGENTS.md 的載入設定。只提示，不影響結束碼；預設值不是錯，不印 ⚠
print_agents_md_line() {
    local state="$1" name="AGENTS.md 載入"
    case "$state" in
        and)
            echo -e "├── ${name}：settings.json 設為 claude-md-and-agents-md（CLAUDE.md 與 AGENTS.md 都讀）: ${GREEN}${CHECK}${NC}" ;;
        claudemd)
            echo -e "├── ${name}：settings.json 設為 claude-md，不讀 AGENTS.md" ;;
        managedonly)
            echo -e "├── ${name}：settings.json 設為 managed-only，不讀任何 AGENTS.md" ;;
        odd)
            echo -e "├── ${YELLOW}⚠ ${name}：settings.json 的 instructionFiles 不是官方文件列的四種值之一，Claude Code 怎麼處理無從判定${NC}" ;;
        conflict)
            echo -e "├── ${YELLOW}⚠ ${name}：settings.json 裡 cc-plugin-agents-md@builtin 與舊 ID agents-md@builtin 的值不同，以哪個為準無從判定${NC}" ;;
        unparseable)
            echo -e "├── ${YELLOW}⚠ ${name}：settings.json 無法解析，無從判定有沒有設${NC}" ;;
        unknown)
            echo -e "├── ${YELLOW}⚠ ${name}：缺 jq 與 python3，settings.json 裡有 instructionFiles 字樣但無從判定${NC}" ;;
        none|or)
            if [ "$state" = or ]; then
                echo -e "├── ${name}（可選）：settings.json 設為預設值 claude-md-or-agents-md"
            else
                echo -e "├── ${name}（可選）：~/.claude/settings.json 沒設（其他設定檔沒查），預設是 claude-md-or-agents-md"
            fi
            echo -e "│   預設下，工作目錄以上有 CLAUDE.md、.claude/CLAUDE.md 或 CLAUDE.local.md 就不讀 AGENTS.md。兩種都要讀：/config 把"
            echo -e "│   Project instructions 設成 claude-md-and-agents-md，或照 https://code.claude.com/docs/en/memory.md 寫進 settings.json 的 pluginConfigs" ;;
        *)
            # 沒列到的狀態字（日後新增或拼錯）不可以掉成「沒設」
            echo -e "├── ${YELLOW}⚠ ${name}：無從判定（狀態「${state}」）${NC}" ;;
    esac
}

# 環境檢查樹的最後一行：自動壓縮視窗有沒有設。只提示，不影響結束碼
print_autocompact_line() {
    local state="$1" name="自動壓縮視窗"
    case "$state" in
        env)
            echo -e "└── ${name}：這個 shell 設了環境變數 CLAUDE_CODE_AUTO_COMPACT_WINDOW（優先於 settings.json）: ${GREEN}${CHECK}${NC}" ;;
        envodd)
            echo -e "└── ${YELLOW}⚠ ${name}：環境變數 CLAUDE_CODE_AUTO_COMPACT_WINDOW 的值不是 100000–1000000 的純數字，Claude Code 會不會採用無從判定${NC}" ;;
        unparseable)
            echo -e "└── ${YELLOW}⚠ ${name}：settings.json 無法解析，無從判定有沒有設${NC}" ;;
        all)
            echo -e "└── ${name}：settings.json 最上層已設（有個別設定的模型以個別值為準）: ${GREEN}${CHECK}${NC}" ;;
        outofrange)
            echo -e "└── ${YELLOW}⚠ ${name}：settings.json 最上層 autoCompactWindow 的值不是 100000–1000000 之間的整數，實際用多少無從判定${NC}" ;;
        permodel)
            echo -e "└── ${YELLOW}⚠ ${name}（可選）：只設在個別模型，沒設過的模型不適用${NC}"
            echo -e "    ${YELLOW}在 settings.json 最上層加 \"autoCompactWindow\"，沒有個別設定的模型也會套用${NC}" ;;
        unknown)
            echo -e "└── ${YELLOW}⚠ ${name}：缺 jq 與 python3，settings.json 裡有 autoCompactWindow 字樣但無從判定${NC}" ;;
        *)
            echo -e "└── ${YELLOW}⚠ ${name}（可選）：~/.claude/settings.json 與這個 shell 的環境變數都沒有有效的設定（其他設定檔沒查）${NC}"
            echo -e "    ${YELLOW}都沒設時 Claude Code 用它替各模型調的預設視窗。想提早壓縮：/autocompact <token 數>（v2.1.288 起只存給當下的模型），${NC}"
            echo -e "    ${YELLOW}或在 settings.json 最上層加 \"autoCompactWindow\"（每個模型）${NC}" ;;
    esac
}

# 檢查基礎環境
check_environment() {
    if [ "${COMMANDS_ONLY:-false}" = true ]; then
        print_step "1/2" "檢查基礎環境"
    else
        print_step "1/7" "檢查基礎環境"
    fi

    local all_ok=true

    # 檢查 Claude Code CLI
    if command_exists "claude"; then
        local cc_version
        cc_version=$(claude --version 2>/dev/null | grep -oE '^[0-9]+\.[0-9]+\.[0-9]+' || true)
        if [ -n "$cc_version" ]; then
            print_success "Claude Code CLI (v$cc_version)"
            # 原生 opt-in 功能最低版本：Workflow ≥ 2.1.154
            local min_native="2.1.154"
            if [ "$(printf '%s\n%s\n' "$min_native" "$cc_version" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" != "$min_native" ]; then
                echo -e "│   ${YELLOW}⚠ 版本 < ${min_native}：原生 Workflow/Worktree 等 opt-in 功能不可用（pipeline 預設流程不受影響）${NC}"
            fi
        else
            print_success "Claude Code CLI（版本無法解析，略過版本檢查）"
        fi
    else
        print_fail "Claude Code CLI"
        all_ok=false
    fi

    # 檢查 Node.js
    if command_exists "node"; then
        print_success "Node.js ($(node -v))"
    else
        print_fail "Node.js"
        all_ok=false
    fi

    # 檢查 Git
    if command_exists "git"; then
        print_success "Git"
    else
        print_fail "Git"
        all_ok=false
    fi

    # 檢查 Bash
    if command_exists "bash"; then
        print_success "Bash"
    else
        print_fail "Bash"
        all_ok=false
    fi

    # 檢查 ffmpeg（可選：tech-diagram-gif 的 GIF 匯出用；缺少時該 skill 退化交付 SVG）
    if command_exists "ffmpeg"; then
        print_success "ffmpeg（可選，GIF 匯出）"
    else
        echo -e "├── ${YELLOW}⚠ ffmpeg 未安裝（可選）：tech-diagram-gif 將退化交付 SVG${NC}"
        echo -e "│   ${YELLOW}安裝：macOS \`brew install ffmpeg\`；Debian/Ubuntu \`sudo apt install ffmpeg\`${NC}"
    fi

    # AGENTS.md 載入設定（可選，只提示）
    print_agents_md_line "$(agents_md_state "$CLAUDE_DIR/settings.json")"

    # 自動壓縮視窗（可選，只提示）
    print_autocompact_line "$(autocompact_state "$CLAUDE_DIR/settings.json")"

    echo ""

    if [ "$all_ok" = false ]; then
        echo -e "${RED}基礎環境檢查失敗，請先安裝缺少的工具${NC}"
        exit 1
    fi
}

# 檢查內建 Skills（僅檢查，不安裝）
check_builtin_skills() {
    print_step "2/7" "檢查內建 Skills"
    echo -e "├── 來源：${CYAN}DD Pipeline 內建${NC}"

    local count=${#BUILTIN_SKILLS[@]}
    local i=0
    local installed=0
    local missing=0
    local stale=0
    local unknown=0

    for skill in "${BUILTIN_SKILLS[@]}"; do
        i=$((i + 1))
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"
        local source="$SCRIPT_DIR/skills/$skill"

        if dir_exists "$SKILLS_DIR/$skill"; then
            # 比法跟 install_builtin_skills 一樣（diff -rq），所以這裡報不同的，重跑安裝就會覆蓋。
            # diff 接在 || 前面：內容不同回 1，單獨成行會被 set -e 中止。回 2 以上是比不了（例如部署的檔讀不到），
            # 不可以併進「不同」：那時重跑安裝會在覆蓋前的備份那一步失敗
            local cmp_rc=0
            if [ -d "$source" ]; then
                diff -rq "$source" "$SKILLS_DIR/$skill" > /dev/null 2>&1 || cmp_rc=$?
            fi
            if [ "$cmp_rc" -eq 0 ]; then
                echo -e "$tree_char $skill: ${GREEN}${CHECK} 已安裝${NC}"
            elif [ "$cmp_rc" -eq 1 ]; then
                echo -e "$tree_char $skill: ${YELLOW}已安裝（與 repo 不同，重跑安裝會更新）${NC}"
                stale=$((stale + 1))
            else
                echo -e "$tree_char $skill: ${YELLOW}已安裝（無法比對：部署的檔讀不到或比對失敗）${NC}"
                unknown=$((unknown + 1))
            fi
            installed=$((installed + 1))
        else
            echo -e "$tree_char $skill: ${YELLOW}未安裝${NC}"
            missing=$((missing + 1))
        fi
    done

    echo ""
    echo -e "├── 已安裝：${GREEN}$installed${NC} / $count"
    if [ "$stale" -gt 0 ]; then
        echo -e "├── 與 repo 不同：${YELLOW}${stale}${NC}（重跑安裝會更新；只提示，不影響結束碼）"
    fi
    if [ "$unknown" -gt 0 ]; then
        echo -e "├── 無法比對：${YELLOW}${unknown}${NC}（先看那幾個部署的檔讀不讀得到；重跑安裝可能在備份時失敗）"
    fi
    if [ "$missing" -gt 0 ]; then
        echo -e "└── 未安裝：${YELLOW}$missing${NC}（執行安裝可補齊）"
    else
        echo -e "└── ${GREEN}全部已安裝${NC}"
    fi
    echo ""
}

# 判斷 plugin 在 settings.json 的啟用狀態，回傳
# enabled / disabled / none / unparseable / unknown（比照 mcp_scope() 的降級分級）。
# 不可用字串 grep 下定論：`enabledPlugins` 是 {key: bool}，停用是「鍵在、值為 false」，
# grep 只看得到鍵在 —— 實測 ralph-wiggum 值為 false 卻被舊版回報「已啟用」。
plugin_enabled_state() {
    local key="$1" file="$2" out=""

    file_exists "$file" || { echo "none"; return; }

    if command_exists "jq"; then
        # 型別護欄與 python3 分支對齊：enabledPlugins 非物件時回 none（頂層是物件、只是那個鍵型別不對），
        # 而不是讓 filter 報錯。頂層不是物件、或檔案裡不只一個 JSON 值則刻意報錯、落到下面的 unparseable：
        # 整個檔不是設定檔的形狀時講「未啟用」是把不確定講成確定（2026-11-14 改，原本回 none；與 mcp_scope 同一條規則）。
        # -s 把整個檔收成陣列：不加的話 `{} {}` 會印兩行，落到呼叫端的「未啟用」
        out=$(jq -r -s --arg key "$key" '
            if length != 1 or (.[0] | type) != "object" then error("not a single top-level object")
            else .[0] | (.enabledPlugins // {}) as $e
                | if ($e | type) != "object" then "none"
                  elif $e[$key] == true then "enabled"
                  elif $e[$key] == false then "disabled"
                  else "none" end
            end' "$file" 2>/dev/null) || out=""
    elif command_exists "python3"; then
        out=$(PLUGIN_KEY="$key" SETTINGS_FILE="$file" python3 -c '
import json, os, sys
try:
    with open(os.environ["SETTINGS_FILE"], encoding="utf-8-sig") as f:
        data = json.load(f)
except Exception:
    sys.exit(1)
if not isinstance(data, dict):
    sys.exit(1)
enabled = data.get("enabledPlugins")
value = enabled.get(os.environ["PLUGIN_KEY"]) if isinstance(enabled, dict) else None
print("enabled" if value is True else "disabled" if value is False else "none")
' 2>/dev/null) || out=""
    else
        # 兩者皆缺：只有字串證據，鍵在也證明不了是 true 還是 false
        grep -q "\"$key\"" "$file" 2>/dev/null && echo "unknown" || echo "none"
        return
    fi

    # 空輸出 = 解析失敗或空檔：回報「無從判定」而非「沒啟用」
    [ -n "$out" ] && echo "$out" || echo "unparseable"
}

# 檢查 Plugins（僅檢查，不安裝）
check_plugins() {
    print_step "5/7" "檢查官方 Plugins"

    local settings_file="$CLAUDE_DIR/settings.json"
    local count=${#OFFICIAL_PLUGINS[@]}
    local i=0

    for plugin in "${OFFICIAL_PLUGINS[@]}"; do
        i=$((i + 1))
        local plugin_key="${plugin}@${PLUGINS_MARKETPLACE}"
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        case "$(plugin_enabled_state "$plugin_key" "$settings_file")" in
            enabled)     echo -e "$tree_char $plugin: ${GREEN}${CHECK} 已啟用${NC}" ;;
            disabled)    echo -e "$tree_char $plugin: ${YELLOW}已停用（settings.json 記為 false）${NC}" ;;
            unparseable) echo -e "$tree_char $plugin: ${YELLOW}${WARN} settings.json 無法解析，啟用狀態無從判定${NC}" ;;
            unknown)     echo -e "$tree_char $plugin: ${YELLOW}${WARN} 缺 jq 與 python3，疑似已設定但啟用與否未知${NC}" ;;
            *)           echo -e "$tree_char $plugin: ${YELLOW}未啟用${NC}" ;;
        esac
    done

    echo ""
}

# 驗證 Skills 的 hook 路徑（防止相對路徑：hook command 以 cwd 為基準執行，
# 相對路徑在非 skill 目錄跑 Bash 時會找不到腳本 → 發現即中止部署 exit 1）
validate_skill_hooks() {
    local errors=0

    print_step "前置" "驗證 Skill hook 路徑"

    while IFS= read -r hooks_file; do
        while IFS= read -r cmd; do
            # 命令若以直譯器開頭（如 node "$HOME/..."），改檢查其第一個參數的路徑
            local path_to_check="$cmd"
            case "${cmd%% *}" in
                bash|sh|zsh|node|python|python3|npx|deno)
                    path_to_check="${cmd#* }"
                    path_to_check="${path_to_check#\"}"
                    path_to_check="${path_to_check#\'}"
                    ;;
            esac
            case "$path_to_check" in
                /*|\$HOME/*|~/*|\$\{CLAUDE_PLUGIN_ROOT\}*)
                    # 絕對路徑或可展開變數開頭 → 合法
                    ;;
                *)
                    echo -e "├── ${RED}${CROSS} 相對路徑 hook：${NC}${hooks_file#"$SCRIPT_DIR"/}"
                    echo -e "│   command: ${YELLOW}$cmd${NC}"
                    echo -e "│   修正方式：改為 ${GREEN}\$HOME/.claude/skills/<skill-name>/...${NC}"
                    errors=$((errors + 1))
                    ;;
            esac
        done < <(grep -oE '"command"[[:space:]]*:[[:space:]]*"(\\.|[^"\\])*"' "$hooks_file" 2>/dev/null | sed 's/.*:[[:space:]]*"//; s/"$//; s/\\"/"/g')
    done < <(find "$SCRIPT_DIR/skills" -name "hooks.json" 2>/dev/null)

    if [ "$errors" -gt 0 ]; then
        echo -e "└── ${RED}發現 $errors 個 hook 相對路徑問題，中止部署${NC}"
        echo -e "    （hook 由 Claude Code 以當前工作目錄為基準執行，相對路徑會在其他專案中失效）"
        exit 1
    fi

    echo -e "└── ${GREEN}${CHECK} 所有 skill hook 路徑合法${NC}"
    echo ""
}

# 安裝內建 Skills
install_builtin_skills() {
    print_step "2/7" "安裝內建 Skills"
    echo -e "├── 來源：${CYAN}DD Pipeline 內建${NC}"

    local count=${#BUILTIN_SKILLS[@]}
    local i=0

    mkdir -p "$SKILLS_DIR"

    for skill in "${BUILTIN_SKILLS[@]}"; do
        i=$((i + 1))
        local source="$SCRIPT_DIR/skills/$skill"
        local target="$SKILLS_DIR/$skill"
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        if [ -d "$source" ]; then
            # 內容相同一律報「已是最新」（--force 也不重寫），不同才備份後覆蓋
            if [ ! -d "$target" ]; then
                cp -r "$source" "$target"
                echo -e "$tree_char $skill: ${GREEN}已安裝（新）${NC}"
            elif diff -rq "$source" "$target" > /dev/null 2>&1; then
                echo -e "$tree_char $skill: ${YELLOW}已是最新${NC}"
            else
                backup_before_overwrite "skills" "$target"
                rm -rf "$target"
                cp -r "$source" "$target"
                if [ "$FORCE" = true ]; then
                    echo -e "$tree_char $skill: ${GREEN}已更新（強制）${NC}"
                else
                    echo -e "$tree_char $skill: ${CYAN}已更新${NC}"
                fi
            fi
        else
            echo -e "$tree_char $skill: ${RED}來源不存在${NC}"
        fi
    done

    install_skill_workflows
    echo ""
}

# skill 目錄裡的 *.workflow.js 另外複製到 ~/.claude/workflows/<skill>.<檔名>，讓 Workflow 工具用 name 叫得到。
# Workflow 的 scriptPath 叫 skills/ 底下那份會被拒（2026-11-30 實測：錯誤訊息說只收工作目錄或加入的目錄）；
# name 認的是腳本 meta.name，不是檔名（同日實測），檔名前面加 skill 名只是免得不同 skill 的同名檔互蓋
install_skill_workflows() {
    local skill f name target
    for skill in "${BUILTIN_SKILLS[@]}"; do
        for f in "$SCRIPT_DIR/skills/$skill"/*.workflow.js; do
            [ -f "$f" ] || continue
            mkdir -p "$WORKFLOWS_DIR"
            name="$skill.$(basename "$f")"
            target="$WORKFLOWS_DIR/$name"
            if [ ! -f "$target" ]; then
                cp "$f" "$target"
                echo -e "└── workflow ${name}: ${GREEN}已安裝（新）${NC}"
            elif cmp -s "$f" "$target"; then
                echo -e "└── workflow ${name}: ${YELLOW}已是最新${NC}"
            else
                backup_before_overwrite "workflows" "$target"
                cp "$f" "$target"
                echo -e "└── workflow ${name}: ${GREEN}已更新${NC}"
            fi
        done
    done
}

# 檢查內建 Agents（僅檢查，不安裝）
check_builtin_agents() {
    print_step "3/7" "檢查內建 Agents"
    echo -e "├── 來源：${CYAN}DD Pipeline 內建${NC}"

    local count=${#BUILTIN_AGENTS[@]}
    local i=0
    local installed=0
    local missing=0
    local stale=0
    local unknown=0

    for agent in "${BUILTIN_AGENTS[@]}"; do
        i=$((i + 1))
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"
        local source="$SCRIPT_DIR/agents/$agent.md"

        if file_exists "$AGENTS_DIR/$agent.md"; then
            # 比法跟 install_builtin_agents 一樣（cmp -s）；回 1 是不同、回 2 以上是比不了，理由同 check_builtin_skills
            local cmp_rc=0
            if [ -f "$source" ]; then
                cmp -s "$source" "$AGENTS_DIR/$agent.md" || cmp_rc=$?
            fi
            if [ "$cmp_rc" -eq 0 ]; then
                echo -e "$tree_char $agent: ${GREEN}${CHECK} 已安裝${NC}"
            elif [ "$cmp_rc" -eq 1 ]; then
                echo -e "$tree_char $agent: ${YELLOW}已安裝（與 repo 不同，重跑安裝會更新）${NC}"
                stale=$((stale + 1))
            else
                echo -e "$tree_char $agent: ${YELLOW}已安裝（無法比對：部署的檔讀不到或比對失敗）${NC}"
                unknown=$((unknown + 1))
            fi
            installed=$((installed + 1))
        else
            echo -e "$tree_char $agent: ${YELLOW}未安裝${NC}"
            missing=$((missing + 1))
        fi
    done

    echo ""
    echo -e "├── 已安裝：${GREEN}$installed${NC} / $count"
    if [ "$stale" -gt 0 ]; then
        echo -e "├── 與 repo 不同：${YELLOW}${stale}${NC}（重跑安裝會更新；只提示，不影響結束碼）"
    fi
    if [ "$unknown" -gt 0 ]; then
        echo -e "├── 無法比對：${YELLOW}${unknown}${NC}（先看那幾個部署的檔讀不讀得到；重跑安裝可能在備份時失敗）"
    fi
    if [ "$missing" -gt 0 ]; then
        echo -e "└── 未安裝：${YELLOW}$missing${NC}（執行安裝可補齊）"
    else
        echo -e "└── ${GREEN}全部已安裝${NC}"
    fi
    echo ""
}

# 安裝內建 Agents
install_builtin_agents() {
    print_step "3/7" "安裝內建 Agents"
    echo -e "├── 來源：${CYAN}DD Pipeline 內建${NC}"

    local count=${#BUILTIN_AGENTS[@]}
    local i=0

    mkdir -p "$AGENTS_DIR"

    for agent in "${BUILTIN_AGENTS[@]}"; do
        i=$((i + 1))
        local source="$SCRIPT_DIR/agents/$agent.md"
        local target="$AGENTS_DIR/$agent.md"
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        if [ -f "$source" ]; then
            # 內容相同一律報「已是最新」（--force 也不重寫），不同才備份後覆蓋
            if [ ! -f "$target" ]; then
                cp "$source" "$target"
                echo -e "$tree_char $agent: ${GREEN}已安裝（新）${NC}"
            elif cmp -s "$source" "$target"; then
                echo -e "$tree_char $agent: ${YELLOW}已是最新${NC}"
            else
                backup_before_overwrite "agents" "$target"
                cp "$source" "$target"
                if [ "$FORCE" = true ]; then
                    echo -e "$tree_char $agent: ${GREEN}已更新（強制）${NC}"
                else
                    echo -e "$tree_char $agent: ${CYAN}已更新${NC}"
                fi
            fi
        else
            echo -e "$tree_char $agent: ${RED}來源不存在${NC}"
        fi
    done

    echo ""
}

# 檢查 MCP
# 判定單一 MCP 在 ~/.claude.json 中的設定範圍，輸出下列其一：
#   global      — 根層 mcpServers（官方 scope 名稱為 user；所有專案皆可用，profile 要的就是這個）
#   local:<N>   — 僅出現在 N 個專案的 projects.<路徑>.mcpServers（官方 scope 名稱為 local）
#   none        — 檔案不存在，或解析成功但找不到
#   unparseable — 檔案存在但 JSON 解析失敗（損毀 / 截斷），或內容不是「剛好一個物件」（null、陣列、字串、接連兩個值…），有無安裝無從判定
#   unknown     — 無 jq 也無 python3，只能字串比對，連「是否真的設定」都僅為字串證據
# 兩點必須留意：
#   1) 純字串 grep 會把別的專案的 scoped 設定誤判為已安裝，故需真正解析 JSON
#   2) 官方第三種 scope（project = 專案根目錄的 .mcp.json）不在此檔內，本函式看不到
mcp_scope() {
    local mcp="$1" file="$2" out=""

    file_exists "$file" || { echo "none"; return; }

    if command_exists "jq"; then
        # 型別護欄與 python3 分支對齊：非物件的 mcpServers / projects 條目一律略過，
        # 而不是讓整條 filter 報錯（報錯會被誤讀成「沒安裝」）。頂層不是物件、或檔案裡不只一個 JSON 值
        # 則刻意報錯、落到下面的 unparseable：整個檔不是設定檔的形狀時，講「沒安裝」是把不確定講成確定
        # （頂層是 null 時 jq 原本回 none、python3 回 unparseable；`{…} {}` 時 jq 原本印兩行，落到呼叫端的「未安裝」）
        out=$(jq -r -s --arg name "$mcp" '
            def hasmcp($o): ($o | type) == "object" and (($o.mcpServers // {}) | type) == "object"
                            and (($o.mcpServers // {}) | has($name));
            if length != 1 or (.[0] | type) != "object" then error("not a single top-level object")
            else .[0]
                | if hasmcp(.) then "global"
                  else
                    (((.projects // {}) | if type == "object" then [to_entries[] | select(hasmcp(.value))] | length else 0 end)) as $n
                    | if $n > 0 then "local:\($n)" else "none" end
                  end
            end' "$file" 2>/dev/null) || out=""
    elif command_exists "python3"; then
        out=$(MCP_NAME="$mcp" MCP_FILE="$file" python3 -c '
import json, os, sys
name, path = os.environ["MCP_NAME"], os.environ["MCP_FILE"]
try:
    with open(path, encoding="utf-8-sig") as f:
        data = json.load(f)
except Exception:
    sys.exit(1)
def hasmcp(o):
    return isinstance(o, dict) and isinstance(o.get("mcpServers") or {}, dict) \
           and name in (o.get("mcpServers") or {})
if not isinstance(data, dict):
    sys.exit(1)
if hasmcp(data):
    print("global")
else:
    projects = data.get("projects") or {}
    n = sum(1 for p in projects.values() if hasmcp(p)) if isinstance(projects, dict) else 0
    print("local:%d" % n if n else "none")
' 2>/dev/null) || out=""
    else
        grep -q "\"$mcp\"" "$file" 2>/dev/null && echo "unknown" || echo "none"
        return
    fi

    # 空輸出 = 解析失敗或空檔：回報「無法判定」而非「沒安裝」
    # （對一個要求可稽核的腳本，把不確定講成確定的斷言是最該避免的錯誤）
    [ -n "$out" ] && echo "$out" || echo "unparseable"
}

# 依範圍輸出一行；$1=樹狀符號 $2=名稱 $3=範圍 $4=縮排 $5=額外說明（可空）
# 必要與可選兩區塊共用，避免同一份 scope→訊息映射寫兩次而漂移
print_mcp_line() {
    local tree="$1" mcp="$2" scope="$3" indent="$4" extra="$5"
    case "$scope" in
        global)
            echo -e "${indent}${tree} $mcp: ${GREEN}${CHECK}${NC}" ;;
        local:*)
            echo -e "${indent}${tree} $mcp: ${YELLOW}${WARN} 僅 ${scope#local:} 個專案設定（非全域${extra}）${NC}" ;;
        unparseable)
            echo -e "${indent}${tree} $mcp: ${YELLOW}${WARN} 無法判定（~/.claude.json 解析失敗或內容不是物件，檔案損毀？）${NC}" ;;
        unknown)
            echo -e "${indent}${tree} $mcp: ${YELLOW}${WARN} 疑似已設定（缺 jq/python3，僅字串比對，範圍未知）${NC}" ;;
        *)
            echo -e "${indent}${tree} $mcp: ${YELLOW}未安裝${NC}" ;;
    esac
}

check_mcp() {
    print_step "4/7" "檢查 MCP"

    local claude_json="$HOME/.claude.json"
    local scope

    echo "│"
    echo -e "├── ${CYAN}必要：${NC}"

    for mcp in "${REQUIRED_MCP[@]}"; do
        scope=$(mcp_scope "$mcp" "$claude_json")
        if [ "$scope" = "none" ]; then
            print_fail "$mcp (需要手動設定)"
        else
            print_mcp_line "├──" "$mcp" "$scope" "" "，迴圈步驟 5 在其他專案不可用"
        fi
    done

    echo "│"
    echo -e "└── ${CYAN}可選（推薦）：${NC}"

    local count=${#OPTIONAL_MCP[@]}
    local i=0
    local tree

    for mcp in "${OPTIONAL_MCP[@]}"; do
        i=$((i + 1))
        tree="├──"
        [ "$i" -eq "$count" ] && tree="└──"
        scope=$(mcp_scope "$mcp" "$claude_json")
        print_mcp_line "$tree" "$mcp" "$scope" "    " "，其他專案用不到"
    done

    echo ""
}

# 這次執行真的啟用成功的官方 plugin（install_plugins 填、show_completion 讀）。
# 完成訊息只列這些：被跳過的（檔案不在、取不到版本、設定檔更新失敗）與沒跑這一步的（--commands-only）不可以印成「已啟用」
ENABLED_PLUGINS=()

# 安裝官方 Plugins
install_plugins() {
    print_step "5/7" "啟用官方 Plugins"

    # JSON 讀寫需要 jq 或 python3 其一；皆缺時跳過此步驟（而非在 set -e 下中止、留下半套安裝）
    if ! command_exists "jq" && ! command_exists "python3"; then
        echo -e "└── ${YELLOW}${WARN} 缺少 jq 與 python3，跳過 Plugin 設定（安裝其一後重跑可補齊）${NC}"
        echo ""
        return
    fi

    local settings_file="$CLAUDE_DIR/settings.json"
    local installed_file="$CLAUDE_DIR/plugins/installed_plugins.json"
    local plugins_base="$CLAUDE_DIR/plugins/marketplaces/$PLUGINS_MARKETPLACE/plugins"

    # installed_plugins.json 的登記敘述（迴圈不變，先備好）：jq 與 python 兩路徑
    # 須維持等價 — 已存在就更新 version / lastUpdated / installPath，否則新建整筆。
    # plugins 是 null 當成沒有這個鍵；既有登記的第一筆不是物件（[null]、["x"]）兩條都報錯、不改檔
    # —— jq 原本會把 null 那筆寫成只有三個欄位的物件並回報成功
    # shellcheck disable=SC2016  # 單引號內的 $key/$path/$ver/$ts 是 jq 變數，不可由 shell 展開
    local jq_register='
        if (.plugins[$key] // [] | length) > 0 then
            if (.plugins[$key][0] | type) != "object" then error("first entry is not an object")
            else
                .plugins[$key][0].version = $ver |
                .plugins[$key][0].lastUpdated = $ts |
                .plugins[$key][0].installPath = $path
            end
        else
            .plugins[$key] = [{
                "scope": "global",
                "projectPath": "",
                "installPath": $path,
                "version": $ver,
                "installedAt": $ts,
                "lastUpdated": $ts
            }]
        end
    '
    local py_register
    py_register=$(cat <<'PYEOF'
entry = {'scope': 'global', 'projectPath': '', 'installPath': env['path'],
         'version': env['ver'], 'installedAt': env['ts'], 'lastUpdated': env['ts']}
if data.get('plugins') is None:
    data['plugins'] = {}
plugins = data['plugins']
if plugins.get(env['key']):
    plugins[env['key']][0].update(version=env['ver'], lastUpdated=env['ts'], installPath=env['path'])
else:
    plugins[env['key']] = [entry]
PYEOF
)

    local count=${#OFFICIAL_PLUGINS[@]}
    local i=0

    for plugin in "${OFFICIAL_PLUGINS[@]}"; do
        i=$((i + 1))
        local plugin_key="${plugin}@${PLUGINS_MARKETPLACE}"
        local plugin_dir="$plugins_base/$plugin"
        local plugin_json="$plugin_dir/.claude-plugin/plugin.json"
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        # 檢查 Plugin 檔案是否存在
        if [ ! -f "$plugin_json" ]; then
            echo -e "$tree_char $plugin: ${RED}Plugin 檔案不存在${NC}"
            continue
        fi

        # 讀取版本號（解析失敗時跳過該 plugin，不中止安裝）
        # 兩條路徑都只接受 JSON 字串，非字串（null / 數字 / array / object）一律回空字串
        # 當成「這裡沒有版本」；檔案裡不只一個 JSON 值也一樣（jq 加 -s 才看得出來，python3 本來就報錯）。少了這道型別護欄兩路徑會不等價：`"version": null` 在
        # jq 印出 "null"、在 python3 印出 "None"，後者會繞過下方守衛寫出
        # installPath=.../None 這種指向不存在目錄的紀錄。
        local version=""
        if command_exists "jq"; then
            version=$(jq -r -s 'if length == 1 then (.[0].version | if type == "string" then . else "" end) else "" end' "$plugin_json" 2>/dev/null) || version=""
        else
            version=$(PLUGIN_JSON="$plugin_json" python3 -c '
import json, os
value = json.load(open(os.environ["PLUGIN_JSON"], encoding="utf-8-sig")).get("version")
print(value if isinstance(value, str) else "")
' 2>/dev/null) || version=""
        fi
        # plugin.json 沒有可用 version 時（官方 skill-creator 即如此，marketplace
        # 目錄與 cache 兩份都沒有這個欄位），改讀 installed_plugins.json 裡 Claude Code
        # 自己記的值 — 缺 version 時它填內容雜湊（實測 skill-creator 為 85cce0381e78）。
        # 不可自行編一個版本號：下方 installPath 用它組出 cache 路徑，編錯會指向不存在
        # 的目錄。同樣的型別護欄，理由同上。
        if [ -z "$version" ]; then
            if command_exists "jq"; then
                version=$(jq -r -s --arg key "$plugin_key" 'if length == 1 then (.[0].plugins[$key][0].version | if type == "string" then . else "" end) else "" end' "$installed_file" 2>/dev/null) || version=""
            else
                version=$(INSTALLED_JSON="$installed_file" PLUGIN_KEY="$plugin_key" python3 -c '
import json, os
data = json.load(open(os.environ["INSTALLED_JSON"], encoding="utf-8-sig"))
entry = (data.get("plugins") or {}).get(os.environ["PLUGIN_KEY"]) or [{}]
value = entry[0].get("version") if isinstance(entry[0], dict) else None
print(value if isinstance(value, str) else "")
' 2>/dev/null) || version=""
            fi
        fi
        # 只陳述「查過哪兩個地方、都沒拿到」，不宣稱成因 — 走到這裡的情況不只一種
        # （未安裝過／檔案損毀／entry 是空陣列／entry 在但 version 不是字串），
        # 腳本分辨不出是哪一種時就不要講死（同 mcp_scope() 的 unknown 處理）。
        if [ -z "$version" ]; then
            local cont_char="│  "
            [ "$i" -eq "$count" ] && cont_char="   "
            echo -e "$tree_char $plugin: ${YELLOW}${WARN} plugin.json 與 installed_plugins.json 都取不到版本字串，跳過${NC}"
            echo -e "$cont_char （若尚未安裝過，先跑 claude plugin install ${plugin}@${PLUGINS_MARKETPLACE}）"
            continue
        fi

        # 先登記、再啟用：登記（installed_plugins.json）失敗就跳過，settings.json 不動 —— 反過來做的話，
        # 登記失敗時 settings.json 已經寫成啟用，留下「啟用了一個沒登記的 plugin」，完成訊息卻說沒啟用。
        # 啟用失敗時留下的是「登記了但沒啟用」；Claude Code 怎麼看待這兩種半套狀態都沒有實測過，
        # 這個順序只保證完成訊息與 settings.json 講的是同一件事
        # 更新 installed_plugins.json — 登記 Plugin（讀寫失敗時跳過該 plugin，不在 set -e 下中止安裝）
        mkdir -p "$(dirname "$installed_file")"
        local install_path="$CLAUDE_DIR/plugins/cache/$PLUGINS_MARKETPLACE/$plugin/$version"
        local now
        now=$(date -u +"%Y-%m-%dT%H:%M:%S.000Z")
        # 檔案不存在時先種空骨架，讓下方只需處理「就地更新」一種路徑
        local installed_ok=true
        if [ ! -f "$installed_file" ] && ! echo '{"version":2,"plugins":{}}' > "$installed_file"; then
            installed_ok=false   # 連空骨架都寫不進去（權限等問題）
        else
            json_edit "$installed_file" "$jq_register" "$py_register" \
                "key=$plugin_key" "path=$install_path" "ver=$version" "ts=$now" || installed_ok=false
        fi

        if [ "$installed_ok" = false ]; then
            echo -e "$tree_char $plugin: ${YELLOW}${WARN} installed_plugins.json 更新失敗（檔案可能損毀），跳過${NC}"
            continue
        fi

        # 更新 settings.json — 啟用 Plugin（同上：不存在時先種空骨架，失敗就跳過）
        local settings_ok=true
        if [ ! -f "$settings_file" ] && ! echo '{}' > "$settings_file"; then
            settings_ok=false   # 連空骨架都寫不進去（權限等問題）
        else
            # shellcheck disable=SC2016  # 單引號內的 $key 是 jq 變數，不可由 shell 展開
            json_edit "$settings_file" \
                '.enabledPlugins[$key] = true' \
                "data['enabledPlugins'] = {} if data.get('enabledPlugins') is None else data['enabledPlugins']; data['enabledPlugins'][env['key']] = True" \
                "key=$plugin_key" || settings_ok=false
        fi
        if [ "$settings_ok" = false ]; then
            echo -e "$tree_char $plugin: ${YELLOW}${WARN} settings.json 更新失敗（檔案可能損毀），跳過${NC}"
            continue
        fi

        echo -e "$tree_char $plugin (v$version): ${GREEN}${CHECK} 已啟用${NC}"
        ENABLED_PLUGINS+=("$plugin")
    done

    echo ""
}

# 建立 DD Commands
create_commands() {
    if [ "${COMMANDS_ONLY:-false}" = true ]; then
        print_step "2/2" "建立 Commands"
    else
        print_step "6/7" "建立 Commands"
    fi

    mkdir -p "$COMMANDS_DIR"

    # 清理已移除的 DD Commands（2026-04 精簡）。dd-stop 原本也在這份清單裡，2026-11-17 這個名字給了新的指令
    # （暫停與恢復 8 步迴圈），所以拿掉：留著的話每次安裝都先刪掉它、再裝回去。舊機器上那份舊的 dd-stop.md 會被下面的部署覆蓋（先備份）
    local deprecated_dd=("dd-help" "dd-docs" "dd-revise" "dd-status")
    for old in "${deprecated_dd[@]}"; do
        if [ -f "$COMMANDS_DIR/$old.md" ]; then
            # 使用者可能改過這個檔：跟覆蓋一樣先備份，完成訊息會印備份位置
            backup_before_overwrite "commands" "$COMMANDS_DIR/$old.md"
            rm "$COMMANDS_DIR/$old.md"
            echo -e "├── ${YELLOW}🧹 已清理舊命令：${old}（刪除前已備份）${NC}"
        fi
    done

    local total=$(( ${#DD_COMMANDS[@]} + ${#NS_COMMANDS[@]} ))
    local i=0

    echo -e "├── ${BLUE}DD Pipeline Commands (${#DD_COMMANDS[@]} 個)${NC}"

    for cmd in "${DD_COMMANDS[@]}"; do
        i=$((i + 1))
        local target="$COMMANDS_DIR/$cmd.md"
        local source="$SCRIPT_DIR/commands/$cmd.md"
        local status=""
        local tree_char="├──"
        [ "$i" -eq "$total" ] && tree_char="└──"

        if [ ! -f "$source" ]; then
            echo -e "$tree_char $cmd: ${RED}源檔案不存在${NC}"
            continue
        fi

        if [ ! -f "$target" ]; then
            cp "$source" "$target"
            status="new"
        elif cmp -s "$source" "$target"; then
            status="uptodate"
        else
            backup_before_overwrite "commands" "$target"
            cp "$source" "$target"
            if [ "$FORCE" = true ]; then status="forced"; else status="updated"; fi
        fi

        case $status in
            new)     echo -e "$tree_char $cmd: ${GREEN}已安裝（新）${NC}" ;;
            forced)  echo -e "$tree_char $cmd: ${GREEN}已更新（強制）${NC}" ;;
            updated) echo -e "$tree_char $cmd: ${CYAN}已更新${NC}" ;;
            uptodate) echo -e "$tree_char $cmd: ${YELLOW}已是最新${NC}" ;;
        esac
    done

    # 沒有命名空間 command 時不印標題：上面最後一個 dd 指令已經用 └── 收尾
    if [ "${#NS_COMMANDS[@]}" -gt 0 ]; then
        echo -e "├── ${BLUE}命名空間 Commands (${#NS_COMMANDS[@]} 個)${NC}"
    fi

    for ns_cmd in "${NS_COMMANDS[@]}"; do
        i=$((i + 1))
        local target_dir="$COMMANDS_DIR/$ns_cmd"
        local source_dir="$SCRIPT_DIR/commands/$ns_cmd"
        local status=""
        local tree_char="├──"
        [ "$i" -eq "$total" ] && tree_char="└──"

        if [ ! -d "$target_dir" ]; then
            if [ -d "$source_dir" ]; then
                cp -r "$source_dir" "$target_dir"
                status="new"
            else
                echo -e "$tree_char $ns_cmd: ${RED}源檔案不存在${NC}"
                continue
            fi
        else
            # 比較目錄內容（README.md 不部署，排除比較以維持冪等）
            if diff -rq -x README.md "$source_dir" "$target_dir" >/dev/null 2>&1; then
                status="uptodate"
            else
                backup_before_overwrite "commands" "$target_dir"
                rm -rf "$target_dir"
                cp -r "$source_dir" "$target_dir"
                if [ "$FORCE" = true ]; then status="forced"; else status="updated"; fi
            fi
        fi

        # README.md 僅供 repo 瀏覽，不部署（否則會被列為可呼叫的 <ns>:README 條目）
        rm -f "$target_dir/README.md"

        case $status in
            new)     echo -e "$tree_char $ns_cmd: ${GREEN}已安裝（新）${NC}" ;;
            forced)  echo -e "$tree_char $ns_cmd: ${GREEN}已更新（強制）${NC}" ;;
            updated) echo -e "$tree_char $ns_cmd: ${CYAN}已更新${NC}" ;;
            uptodate) echo -e "$tree_char $ns_cmd: ${YELLOW}已是最新${NC}" ;;
        esac
    done

    echo ""
}

# 部署輔助腳本到 ~/.claude/scripts/
create_scripts() {
    echo -e "${BLUE}${INFO} 附加步驟：部署輔助腳本${NC}"

    mkdir -p "$SCRIPTS_DIR"

    local count=${#DD_SCRIPTS[@]}
    local i=0

    for s in "${DD_SCRIPTS[@]}"; do
        i=$((i + 1))
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        local source="$SCRIPT_DIR/scripts/$s"
        if [ ! -f "$source" ]; then
            echo -e "$tree_char $s: ${RED}源檔案不存在${NC}"
            continue
        fi

        # 與其他部署點同語意：內容相同報「已是最新」不重寫，不同才備份後覆蓋
        local target="$SCRIPTS_DIR/$s"
        if [ ! -f "$target" ]; then
            cp "$source" "$target"
            echo -e "$tree_char $s: ${GREEN}已安裝（新）${NC}"
        elif cmp -s "$source" "$target"; then
            echo -e "$tree_char $s: ${YELLOW}已是最新${NC}"
        else
            backup_before_overwrite "scripts" "$target"
            cp "$source" "$target"
            if [ "$FORCE" = true ]; then
                echo -e "$tree_char $s: ${GREEN}已更新（強制）${NC}"
            else
                echo -e "$tree_char $s: ${CYAN}已更新${NC}"
            fi
        fi
        chmod +x "$target"
    done
    echo ""
}

# 部署 output styles 到 ~/.claude/output-styles/（同 create_scripts 的語意，不需 chmod）
create_output_styles() {
    echo -e "${BLUE}${INFO} 附加步驟：部署 Output Styles${NC}"

    mkdir -p "$OUTPUT_STYLES_DIR"

    local count=${#DD_OUTPUT_STYLES[@]}
    local i=0

    for s in "${DD_OUTPUT_STYLES[@]}"; do
        i=$((i + 1))
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        local source="$SCRIPT_DIR/output-styles/$s"
        if [ ! -f "$source" ]; then
            echo -e "$tree_char $s: ${RED}源檔案不存在${NC}"
            continue
        fi

        local target="$OUTPUT_STYLES_DIR/$s"
        if [ ! -f "$target" ]; then
            cp "$source" "$target"
            echo -e "$tree_char $s: ${GREEN}已安裝（新）${NC}"
        elif cmp -s "$source" "$target"; then
            echo -e "$tree_char $s: ${YELLOW}已是最新${NC}"
        else
            backup_before_overwrite "output-styles" "$target"
            cp "$source" "$target"
            if [ "$FORCE" = true ]; then
                echo -e "$tree_char $s: ${GREEN}已更新（強制）${NC}"
            else
                echo -e "$tree_char $s: ${CYAN}已更新${NC}"
            fi
        fi
    done
    echo ""
}

# 部署使用者層規則到 ~/.claude/rules/（同 create_output_styles 的語意）
create_rules() {
    echo -e "${BLUE}${INFO} 附加步驟：部署使用者層規則${NC}"

    mkdir -p "$RULES_DIR"

    local count=${#DD_RULES[@]}
    local i=0

    for s in "${DD_RULES[@]}"; do
        i=$((i + 1))
        local tree_char="├──"
        [ "$i" -eq "$count" ] && tree_char="└──"

        local source="$SCRIPT_DIR/rules/$s"
        if [ ! -f "$source" ]; then
            echo -e "$tree_char $s: ${RED}源檔案不存在${NC}"
            continue
        fi

        local target="$RULES_DIR/$s"
        if [ ! -f "$target" ]; then
            cp "$source" "$target"
            echo -e "$tree_char $s: ${GREEN}已安裝（新）${NC}"
        elif cmp -s "$source" "$target"; then
            echo -e "$tree_char $s: ${YELLOW}已是最新${NC}"
        else
            backup_before_overwrite "rules" "$target"
            cp "$source" "$target"
            if [ "$FORCE" = true ]; then
                echo -e "$tree_char $s: ${GREEN}已更新（強制）${NC}"
            else
                echo -e "$tree_char $s: ${CYAN}已更新${NC}"
            fi
        fi
    done
    echo ""
}

# 移除安裝
uninstall() {
    print_header "${ROCKET} DD Pipeline 移除程式"

    echo "即將移除以下內容（本 repo 部署過的項目；更早的 misc/deprecated 部署請先依 UPGRADING.md 清理）："
    echo "├── ~/.claude/commands/ 中的 ${#ALL_DD_COMMANDS[@]} 個 DD Commands 與 ${#ALL_NS_COMMANDS[@]} 個命名空間 Commands"
    echo "├── ~/.claude/templates/dd/（舊版部署殘留；現行版本已不再部署文件模板）"
    echo "├── ~/.claude/skills/ 中的 ${#ALL_SKILLS[@]} 個內建 skill（連同它們放到 ~/.claude/workflows/ 的 Workflow 腳本）"
    echo "├── ~/.claude/agents/ 中的 ${#ALL_AGENTS[@]} 個內建 agent"
    echo "├── ~/.claude/scripts/ 中的 ${#DD_SCRIPTS[@]} 個輔助腳本（含 pre-commit gate — 移除後各專案掛著的 hook 會失效）"
    local style_list
    style_list=$(printf '%s ' "${DD_OUTPUT_STYLES[@]}")
    echo "├── ~/.claude/output-styles/ 中的 ${#DD_OUTPUT_STYLES[@]} 個 output style（${style_list% }；專案或 ~/.claude/settings.json 設為這些風格的，請改回 default）"
    local rule_list
    rule_list=$(printf '%s ' "${DD_RULES[@]}")
    echo "├── ~/.claude/rules/ 中的 ${#DD_RULES[@]} 個使用者層規則（${rule_list% }；同目錄裡你自己的規則不動）"
    # 由陣列生成，不寫死名字：寫死時漏掉 skill-creator，使用者同意移除一個、實際被取消登記兩個。
    # 用 printf 串接而非 IFS='、' —— IFS 在 C/POSIX locale 下逐「位元組」取，全形頓號 3 個
    # 位元組只會用第一個，接出亂碼（實測 bash 3.2：UTF-8 locale 下正常、LC_ALL=C 只剩 \343）。
    # 本機測不出來，正是不能用它的理由：使用者機器的 locale 不可控
    local plugin_list
    plugin_list=$(printf '、%s' "${OFFICIAL_PLUGINS[@]}")
    echo "└── 官方 Plugins 設定（${plugin_list#、}）"
    echo ""

    if [ "${ASSUME_YES:-false}" = true ]; then
        REPLY="y"
    else
        ask "確定要移除嗎？[y/N] " "N"
    fi

    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # 僅移除 ALL_DD_COMMANDS 列表中的命令（不動使用者自建的 dd-*.md）
        for cmd in "${ALL_DD_COMMANDS[@]}"; do
            rm -f "$COMMANDS_DIR/$cmd.md"
        done

        for ns_cmd in "${ALL_NS_COMMANDS[@]}"; do
            rm -rf "${COMMANDS_DIR:?}/$ns_cmd"
        done

        rm -rf "$TEMPLATES_DIR"

        # 僅移除 DD_SCRIPTS 列表中的腳本（不動使用者自己的）
        for s in "${DD_SCRIPTS[@]}"; do
            rm -f "$SCRIPTS_DIR/$s"
        done

        # 僅移除 DD_OUTPUT_STYLES 列表中的風格（不動使用者自己的）
        for s in "${DD_OUTPUT_STYLES[@]}"; do
            rm -f "$OUTPUT_STYLES_DIR/$s"
        done

        # 僅移除 DD_RULES 列表中的規則（不動使用者自己的）
        for r in "${DD_RULES[@]}"; do
            rm -f "$RULES_DIR/$r"
        done

        # 僅移除 ALL_SKILLS 列表中的 skill（不動使用者自己的），連同它部署到 workflows/ 的腳本
        for skill in "${ALL_SKILLS[@]}"; do
            rm -rf "${SKILLS_DIR:?}/$skill"
            rm -f "$WORKFLOWS_DIR/$skill."*.workflow.js
        done

        # 僅移除 ALL_AGENTS 列表中的 agent（不動使用者自己的）
        for agent in "${ALL_AGENTS[@]}"; do
            rm -f "$AGENTS_DIR/$agent.md"
        done

        # 清理 Plugin 設定（JSON 讀寫需要 jq 或 python3 其一）
        local settings_file="$CLAUDE_DIR/settings.json"
        local installed_file="$CLAUDE_DIR/plugins/installed_plugins.json"

        if ! command_exists "jq" && ! command_exists "python3"; then
            echo -e "${YELLOW}${WARN} 缺少 jq 與 python3，跳過 Plugin 設定清理（請手動移除 settings.json 的 enabledPlugins 與 plugins/installed_plugins.json 裡官方 Plugin 的項目）${NC}"
        else
        for plugin in "${OFFICIAL_PLUGINS[@]}"; do
            local plugin_key="${plugin}@${PLUGINS_MARKETPLACE}"

            # 從 settings.json 移除（解析失敗時警告後繼續，不中止移除流程）
            if [ -f "$settings_file" ]; then
                # shellcheck disable=SC2016  # 單引號內的 $key 是 jq 變數，不可由 shell 展開
                json_edit "$settings_file" \
                    'del(.enabledPlugins[$key])' \
                    "(data['enabledPlugins'] if data.get('enabledPlugins') is not None else {}).pop(env['key'], None)" \
                    "key=$plugin_key" \
                    || echo -e "${YELLOW}${WARN} settings.json 解析失敗，請手動移除 enabledPlugins 的 $plugin_key${NC}"
            fi

            # 從 installed_plugins.json 移除（同上，失敗不中止）
            if [ -f "$installed_file" ]; then
                # shellcheck disable=SC2016  # 單引號內的 $key 是 jq 變數，不可由 shell 展開
                json_edit "$installed_file" \
                    'del(.plugins[$key])' \
                    "(data['plugins'] if data.get('plugins') is not None else {}).pop(env['key'], None)" \
                    "key=$plugin_key" \
                    || echo -e "${YELLOW}${WARN} installed_plugins.json 解析失敗，請手動移除 $plugin_key${NC}"
            fi
        done
        fi

        echo -e "${GREEN}DD Pipeline 已移除${NC}"
    else
        echo "取消移除"
    fi
}

# 建立 / 比對全域 CLAUDE.md
create_global_claude_md() {
    print_step "7/7" "檢查全域 CLAUDE.md"
    echo -e "├── ${CYAN}模板 §7.4 有一句「使用者同意步驟 4、8 與 plan-review 用 Workflow 工具派 agent」：裝了就算同意；不同意就保留自己的版本（選 k、不要用 --force）並刪掉那句${NC}"

    local source="$SCRIPT_DIR/templates/global/CLAUDE.md"
    local target="$CLAUDE_DIR/CLAUDE.md"

    if [ ! -f "$source" ]; then
        echo -e "└── ${YELLOW}⚠️ repo 內無 templates/global/CLAUDE.md，跳過${NC}"
        return
    fi

    # 情境 1：本機無檔案
    if [ ! -f "$target" ]; then
        if [ "$FORCE" = true ]; then
            cp "$source" "$target"
            echo -e "└── ${GREEN}✅ 已從 repo 模板安裝全域 CLAUDE.md（--force）${NC}"
        else
            echo -e "├── ${CYAN}全域 CLAUDE.md 不存在${NC}"
            ask "│   是否從 repo 模板安裝？[y/N]: " "N"
            if [[ "$REPLY" =~ ^[Yy]$ ]]; then
                cp "$source" "$target"
                echo -e "└── ${GREEN}✅ 已安裝${NC}"
            else
                echo -e "└── ${YELLOW}跳過，保持無全域 CLAUDE.md${NC}"
            fi
        fi
        return
    fi

    # 情境 2：內容一致
    if cmp -s "$source" "$target"; then
        echo -e "└── ${GREEN}✅ 與 repo 版本一致${NC}"
        return
    fi

    # 情境 3：內容不同 — --force 靜默覆蓋（備份走統一機制，完成訊息會顯示位置）
    if [ "$FORCE" = true ]; then
        backup_before_overwrite "global" "$target"
        cp "$source" "$target"
        echo -e "└── ${GREEN}✅ 已用 repo 版本覆蓋（--force，舊版已備份）${NC}"
        return
    fi

    # 情境 4：內容不同 — 互動選單
    echo -e "├── ${YELLOW}⚠️ 全域 CLAUDE.md 與 repo 版本不同${NC}"
    echo ""
    echo "差異摘要（前 30 行）："
    diff "$target" "$source" | head -30
    echo ""
    echo "選項："
    echo "  o) 覆蓋（舊版自動備份到 ~/.claude/backups/，完成訊息會顯示位置）"
    echo "  k) 保留本地版本（推薦，預設）"
    echo "  s) 顯示完整 diff 後再決定"
    echo ""
    ask "選擇 [o/k/s，預設 k]: " "k"
    local choice="$REPLY"

    case $choice in
        o|O)
            backup_before_overwrite "global" "$target"
            cp "$source" "$target"
            echo -e "└── ${GREEN}✅ 已覆蓋，舊版已備份（完成訊息會顯示位置）${NC}"
            ;;
        s|S)
            # 內容不同時 diff 回 exit 1，腳本有 set -e，單獨執行會直接中止整個安裝
            # （上面情境 4 的 `diff | head -30` 沒事，是因為管線取的是 head 的結束狀態）
            diff "$target" "$source" || true
            echo ""
            ask "看完後要覆蓋嗎？[y/N]: " "N"
            if [[ "$REPLY" =~ ^[Yy]$ ]]; then
                backup_before_overwrite "global" "$target"
                cp "$source" "$target"
                echo -e "└── ${GREEN}✅ 已覆蓋，舊版已備份（完成訊息會顯示位置）${NC}"
            else
                echo -e "└── ${YELLOW}已保留本地版本${NC}"
            fi
            ;;
        *)
            echo -e "└── ${YELLOW}已保留本地版本${NC}"
            ;;
    esac
}

# 顯示完成訊息
show_completion() {
    print_header "✅ DD Pipeline 安裝完成！"

    print_backup_notice

    echo -e "${GREEN}📌 快速開始：${NC}"
    echo "   1. cd your-project"
    echo "   2. /dd-init  （蓋章 8 步開發迴圈 + 專案 CLAUDE.md）"
    echo "   3. 開發：實作+測試 → commit → 簡化 → review → 再測 → commit → 沉澱所學 → 評分修正"
    echo "   暫時不跑迴圈、不讓 gate 擋：/dd-stop on；恢復：/dd-stop off（暫停期間欠的 CLAUDE.md 恢復後要補）"
    echo "   記憶檔要改成 AGENTS.md：/dd-agents（內容搬到 AGENTS.md，每個目錄留一行 @AGENTS.md 的 CLAUDE.md）"
    echo ""
    # agent、plugin、output style、規則四段只在這次真的跑過那幾步時才印（--commands-only 四步都沒跑）
    if [ "$COMMANDS_ONLY" = false ]; then
        echo -e "${GREEN}📌 已安裝的內建 Agents（${#BUILTIN_AGENTS[@]} 個）：${NC}"
        echo "   供 wrapper skills 透過 Agent 工具調用"
        echo ""
        if [ "${#ENABLED_PLUGINS[@]}" -gt 0 ]; then
            echo -e "${GREEN}📌 已啟用的 Plugin（${#ENABLED_PLUGINS[@]} 個）：${NC}"
            # 名字一律走訪陣列；說明用 case 補。漏寫說明只會少一句話，不會像寫死清單那樣
            # 整個項目不見（數量從陣列來、名字用手打，才是最糟的組合：印「3 個」只列 2 個）
            for plugin in "${ENABLED_PLUGINS[@]}"; do
                case "$plugin" in
                    claude-md-management)
                        echo "   ${plugin} — 用 /revise-claude-md 與 /claude-md-improver 管理 CLAUDE.md" ;;
                    skill-creator)
                        echo "   ${plugin} — 建立新 skill 的鷹架" ;;
                    *)
                        echo "   ${plugin}" ;;
                esac
            done
        else
            echo -e "${YELLOW}📌 這次沒有啟用任何官方 Plugin（原因見上方步驟 5）${NC}"
        fi
        echo ""
        # 同上：名字走訪陣列，說明用 case 補（新增風格漏寫說明只會少一句，不會整個不見）
        echo -e "${GREEN}📌 已部署的 Output Style（${#DD_OUTPUT_STYLES[@]} 個；重開 Claude Code 後生效，只對目前專案，全域預設見 README）：${NC}"
        for s in "${DD_OUTPUT_STYLES[@]}"; do
            case "$s" in
                adhd.md)
                    echo "   ${s} — /output-style ADHD 開啟；/output-style default 關閉" ;;
                *)
                    echo "   ${s} — 用 /output-style <名稱> 開啟；/output-style default 關閉" ;;
            esac
        done
        echo ""
        echo -e "${GREEN}📌 已部署的使用者層規則（${#DD_RULES[@]} 個；在 ~/.claude/rules/，每個專案的每個 session 都會載入，新開的 session 才生效）：${NC}"
        for r in "${DD_RULES[@]}"; do
            case "$r" in
                api-design.md)
                    echo "   ${r} — HTTP JSON API 的格式；專案已有自己的格式時照專案的" ;;
                db-migration.md)
                    echo "   ${r} — 資料庫改結構：先加後刪、破壞性步驟單獨部署、要有跑過的回復做法；專案已有規範時照專案的" ;;
                *)
                    echo "   ${r}" ;;
            esac
        done
        echo ""
    fi
    echo -e "${GREEN}📌 查看說明：${NC}"
    echo "   參閱 README.zh-TW.md（繁體中文）/ README.md（English）"
    echo ""
}

# 主程式
main() {
    local CHECK_ONLY=false
    local FORCE=false
    local COMMANDS_ONLY=false
    local UNINSTALL=false
    local UPDATE=false
    local ASSUME_YES=false

    # 解析參數
    while [[ $# -gt 0 ]]; do
        case $1 in
            --check)
                CHECK_ONLY=true
                shift
                ;;
            --force)
                FORCE=true
                shift
                ;;
            --commands-only)
                COMMANDS_ONLY=true
                shift
                ;;
            --uninstall)
                UNINSTALL=true
                shift
                ;;
            --yes)
                ASSUME_YES=true
                shift
                ;;
            --update)
                UPDATE=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                echo "未知選項: $1"
                show_help
                exit 1
                ;;
        esac
    done

    # 移除模式
    if [ "$UNINSTALL" = true ]; then
        uninstall
        exit 0
    fi

    print_header "${ROCKET} DD Pipeline 安裝程式"

    # 檢查環境
    check_environment

    # 驗證 skill hook 路徑（發現相對路徑即中止，防止部署壞設定）
    validate_skill_hooks

    if [ "$CHECK_ONLY" = true ]; then
        # 檢查模式：只檢查狀態，不實際安裝（優先於 --update，維持「不安裝」的宣稱）
        check_builtin_skills
        check_builtin_agents
        check_mcp
        check_plugins
        echo -e "${GREEN}環境檢查完成${NC}"
        exit 0
    fi

    # 更新模式（參數解析完才執行）
    if [ "$UPDATE" = true ]; then
        FORCE=true
        install_builtin_skills
        install_builtin_agents
        print_backup_notice
        exit 0
    fi

    # 安裝內建 Skills / Agents / Plugins（--commands-only 時跳過，只裝 Commands）
    if [ "$COMMANDS_ONLY" = false ]; then
        # 安裝內建 Skills（核心功能）
        install_builtin_skills

        # 安裝內建 Agents（補齊 wrapper skills 依賴）
        install_builtin_agents

        # 檢查 MCP
        check_mcp

        # 啟用官方 Plugins
        install_plugins
    fi

    # 建立 Commands
    create_commands

    # 部署輔助腳本（除非只安裝 commands）
    if [ "$COMMANDS_ONLY" = false ]; then
        create_scripts
        create_output_styles
        create_rules
    fi

    # 檢查 / 安裝全域 CLAUDE.md（除非只安裝 commands）
    if [ "$COMMANDS_ONLY" = false ]; then
        create_global_claude_md
    fi

    # 顯示完成訊息
    show_completion
}

# 執行主程式（被 source 時不執行，供 CI 直接 source 取用陣列與函式；
# 從 stdin 餵入執行時 BASH_SOURCE 為空，fallback 到 $0 使 main 照常執行）
if [[ "${BASH_SOURCE[0]:-$0}" == "$0" ]]; then
    main "$@"
fi
