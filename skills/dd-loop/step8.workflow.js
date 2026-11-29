export const meta = {
  name: 'dd-loop-step8',
  description: 'dd-loop 步驟 8：每份記憶檔派一個 agent 平行審查，可驗證的錯直接改那一份，只回傳每份的報告',
  phases: [
    { title: 'Audit', detail: '每份記憶檔一個 sonnet agent' },
  ],
}

// 由 skills/dd-loop/SKILL.md「步驟 8：先算範圍」用 name 呼叫（認的是上面 meta.name，改名要連 SKILL.md 一起改）。
// args：{ root, files: [相對於 root 的路徑], docfile }，欄位說明見同目錄 CLAUDE.md。

function bad(reason) {
  return '【步驟 8】無法執行（args 不合法：' + reason + '）'
}

const a = args || {}
const missing = ['root', 'files', 'docfile'].filter((k) => a[k] === undefined || a[k] === null || a[k] === '')
if (missing.length) return bad('缺 ' + missing.join('、'))
if (!Array.isArray(a.files) || !a.files.length) return bad('files 不是非空陣列')
if (a.files.some((f) => typeof f !== 'string' || !f)) return bad('files 有一項不是路徑字串')

const OUTPUT =
  '只准改這一份檔，其他檔一律不動（別的 agent 同時在審別份）。不 commit、不派 agent。\n' +
  '最後交回（當作你最後的文字）：第一行寫「改了 N 處」或「沒改」；接著每一處：改了什麼（原句 → 新句）、用來驗證的指令與它的輸出原文；' +
  '最後一節「主觀建議（沒改）」列出其他建議，沒有就寫「無」。'

function prompt(file) {
  const path = a.root + '/' + file
  const how = a.docfile === 'CLAUDE.md'
    ? '用 Skill 工具呼叫 claude-md-management:claude-md-improver，只審 ' + path + ' 這一份，不要 find 全部。' +
      '它的 Phase 4「先問使用者再改」在這裡改成：實跑驗證得出來的錯（指令、檔名、數量、路徑與實際不符）直接改這一份，主觀建議（太囉嗦、結構可更好）不改、只列出。\n'
    : '這個專案的記憶檔叫 ' + a.docfile + '，claude-md-improver 找不到它，不要叫那個 skill。' +
      '先用 Read 讀 ~/.claude/skills/dd-loop/writing.md 整份，照那些判準審 ' + path + ' 這一份：' +
      '實跑驗證得出來的錯（指令、檔名、數量、路徑與實際不符）直接改這一份，主觀建議不改、只列出。\n'
  return '你在跑 8 步開發迴圈的步驟 8：審一份本輪動過的記憶檔。專案根目錄：' + a.root + '。\n' + how + OUTPUT
}

phase('Audit')
const results = await parallel(a.files.map((f) => () =>
  agent(prompt(f), { label: f, phase: 'Audit', agentType: 'general-purpose', model: 'sonnet' })))

return a.files.map((f, i) => {
  const r = results[i]
  const body = (typeof r === 'string' && r.trim()) ? r : '沒交回（回 null 或空字串）'
  return '<<<' + f + '>>>\n' + body
}).join('\n\n')
