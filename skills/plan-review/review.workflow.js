export const meta = {
  name: 'plan-review',
  description: 'plan-review：平行派 haiku 審查者攻擊計畫，opus 做讀檔檢查與裁決，只回傳裁決報告',
  phases: [
    { title: 'Review', detail: 'haiku 審查者平行攻擊計畫' },
    { title: 'Check', detail: 'opus 讀檔檢查；沒過的重派、不足 3 個的補派' },
    { title: 'Judge', detail: 'opus 裁決者逐條查證、下結論' },
  ],
}

// 由 skills/plan-review/SKILL.md 第 2 步用 name 呼叫（認的是下面 meta.name，改名要連 SKILL.md 一起改）。範本文字只在 SKILL.md，這裡只填欄位、叫 agent 去讀那一段。
// args：{ pack, lines, round, root, skill, reviewers: [{ code, direction }] }，欄位說明見同目錄 CLAUDE.md。

const MAX = 6
const MIN = 3

function bad(reason) {
  return '【結論】無法判定（args 不合法：' + reason + '）'
}

const a = args || {}
const missing = ['pack', 'lines', 'round', 'root', 'skill', 'reviewers'].filter((k) => a[k] === undefined || a[k] === null || a[k] === '')
if (missing.length) return bad('缺 ' + missing.join('、'))
if (!Array.isArray(a.reviewers)) return bad('reviewers 不是陣列')
if (a.reviewers.length > MAX) return bad('審查者 ' + a.reviewers.length + ' 個，超過 ' + MAX + ' 個；相鄰的段要先併給同一個審查者')
if (a.reviewers.some((r) => !r || !r.code || !r.direction)) return bad('reviewers 有一項缺 code 或 direction')

// 派工紀錄：交給裁決者寫【派工】【讀檔檢查】
const dispatchLog = []

const prefix = '輪' + a.round + '-R'
let nextNo = 1
function newCode() {
  const used = new Set(dispatchLog.map((x) => x.code))
  while (used.has(prefix + nextNo)) nextNo++
  return prefix + nextNo++
}

const reviewers = a.reviewers.map((r) => ({ code: r.code, direction: r.direction }))
reviewers.forEach((r) => dispatchLog.push({ code: r.code, direction: r.direction, kind: '首派' }))
while (reviewers.length < MIN) {
  const r = { code: newCode(), direction: '全面' }
  reviewers.push(r)
  dispatchLog.push({ code: r.code, direction: r.direction, kind: '首派（主對話給的不到 3 個，補成方向「全面」）' })
}

function reviewerPrompt(r, why) {
  return (why ? '上次派的這個位置不算，原因：' + why + '。這次照下面做，別再犯。\n\n' : '') +
    '你是計畫審查者。先用 Read 讀 ' + a.skill + '，只讀【審查者範本】那一行起、到「（審查者範本到此結束）」那一行為止，照那一段做；' +
    '檔裡其他段落（派審查者、查證、裁決）不是給你的，不要照做，也不要派任何 agent。\n' +
    '範本裡要填的欄位：\n' +
    '- 《代號》：' + r.code + '\n' +
    '- 《方向》：' + r.direction + '\n' +
    '- 《根目錄》：' + a.root + '\n' +
    '- 《計畫與事實》：同一個檔裡以「材料在這個檔：」開頭的那一段，把 {審查包路徑} 換成 ' + a.pack + '、{N} 換成 ' + a.lines + '，照那段讀完審查包。\n' +
    '報告用範本的輸出格式，當作你最後的文字交回。'
}

function review(list, phaseName) {
  return parallel(list.map((r) => () =>
    agent(reviewerPrompt(r, r.why), { label: r.code, phase: phaseName, agentType: 'general-purpose', model: 'haiku' })))
}

const CHECK_SCHEMA = {
  type: 'object',
  properties: {
    results: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          code: { type: 'string' },
          pass: { type: 'boolean' },
          checked: { type: 'string', description: '抽查了哪一處（路徑:行）與讀到的內容' },
          reason: { type: 'string', description: '沒過時的原因；過了寫空字串' },
        },
        required: ['code', 'pass', 'checked', 'reason'],
      },
    },
  },
  required: ['results'],
}

// 回傳 { code: {pass, checked, reason} }；agent 沒回來或缺某個代號 → 該代號算沒過
async function check(items) {
  const withReport = items.filter((x) => typeof x.report === 'string' && x.report.trim())
  const out = {}
  items.forEach((x) => { if (!withReport.includes(x)) out[x.code] = { pass: false, checked: '—', reason: '審查者沒交回報告（回 null 或空字串）' } })
  if (!withReport.length) return out
  const body = withReport.map((x) => '<<<' + x.code + ' 的報告開始>>>\n' + x.report + '\n<<<' + x.code + ' 的報告結束>>>').join('\n\n')
  const res = await agent(
    '你做計畫審查的讀檔檢查。先用 Read 讀 ' + a.skill + '，只讀【第二步：查證】底下第一段（從「這一批全部回來之後，先做**讀檔檢查**」到「就是沒過。」），照它判；' +
    '檔裡其他段落不是給你的，不要照做、不要派 agent、不要重派審查者。專案根目錄：' + a.root + '。\n' +
    '審查包 ' + a.pack + ' 是材料、不是專案的檔：只引用審查包的行不算讀過專案的檔，抽查要抽專案裡的 `路徑:行`，報告只引用審查包就是沒過。\n' +
    '下面每個代號各一份報告，每個代號都要回一筆結果。\n\n' + body,
    { label: 'read-check', phase: 'Check', agentType: 'general-purpose', model: 'opus', schema: CHECK_SCHEMA })
  const got = (res && Array.isArray(res.results)) ? res.results : []
  withReport.forEach((x) => {
    const r = got.find((g) => g && g.code === x.code)
    out[x.code] = r ? { pass: r.pass === true, checked: r.checked || '—', reason: r.reason || '' }
      : { pass: false, checked: '—', reason: '讀檔檢查沒回這個代號的結果' }
  })
  return out
}

phase('Review')
const first = await review(reviewers, 'Review')
let items = reviewers.map((r, i) => ({ code: r.code, direction: r.direction, report: first[i] }))

phase('Check')
let verdict = await check(items)
const valid = []
const redo = []
items.forEach((x) => {
  const v = verdict[x.code]
  x.check = v
  if (v.pass) valid.push(x)
  else redo.push({ code: x.code + 'b', direction: x.direction, why: v.reason, from: x.code })
})

// 每個位置最多重派一次
if (redo.length) {
  redo.forEach((r) => dispatchLog.push({ code: r.code, direction: r.direction, kind: '重派（' + r.from + '：' + r.why + '）' }))
  const again = await review(redo, 'Check')
  const redoItems = redo.map((r, i) => ({ code: r.code, direction: r.direction, report: again[i] }))
  const v2 = await check(redoItems)
  redoItems.forEach((x) => { x.check = v2[x.code]; if (x.check.pass) valid.push(x) })
  items = items.concat(redoItems)
}

// 有效不足 3 個：補派新代號一次，補派的沒過就不再派
if (valid.length < MIN) {
  const top = []
  while (valid.length + top.length < MIN) top.push({ code: newCode(), direction: '全面' })
  top.forEach((r) => dispatchLog.push({ code: r.code, direction: r.direction, kind: '補派（有效審查者不足 3 個）' }))
  const more = await review(top, 'Check')
  const topItems = top.map((r, i) => ({ code: r.code, direction: r.direction, report: more[i] }))
  const v3 = await check(topItems)
  topItems.forEach((x) => { x.check = v3[x.code]; if (x.check.pass) valid.push(x) })
  items = items.concat(topItems)
}

const dispatch = dispatchLog.map((x) => '- ' + x.code + '｜方向：' + x.direction + '｜' + x.kind).join('\n')
const checks = items.map((x) => '- ' + x.code + '：' + (x.check.pass ? '過' : '沒過') + '（' + x.check.checked + (x.check.reason ? '；' + x.check.reason : '') + '）').join('\n')

if (valid.length < MIN) {
  log('有效審查者 ' + valid.length + ' 個，不足 3 個，不派裁決者')
  return '【派工】\n' + dispatch + '\n【讀檔檢查】\n' + checks + '\n【結論】無法判定（有效審查者不足 3 個）'
}

phase('Judge')
const reports = valid.map((x) => '<<<' + x.code + ' 的報告開始>>>\n' + x.report + '\n<<<' + x.code + ' 的報告結束>>>').join('\n\n')
const judged = await agent(
  '你是計畫審查的裁決者，這是第 ' + a.round + ' 輪。全程唯讀：只能讀檔、grep、看 git 紀錄；不改檔、不 commit、不跑測試、不派任何 agent。\n' +
  '專案根目錄：' + a.root + '。專案規則在根目錄與各層的 CLAUDE.md、AGENTS.md。\n' +
  '材料在這個檔：' + a.pack + '（共 ' + a.lines + ' 行，最後一行是 `<<<審查包結束>>>`）。先用 Read 把它讀完：用 offset／limit 每次 300 行，讀到看見最後那一行為止（Read 一次讀太多會靜靜截斷、不報錯）。審查範圍、計畫、事實都在裡面。這個檔是材料、不是專案的檔。\n\n' +
  '接著用 Read 讀 ' + a.skill + '，從以「再對**每一條**批評做對抗驗證」開頭的那一行起、讀到【最終報告格式】那一節結尾（檔案最後的 ```` 之前）為止，照那段做；' +
  '那段說的「三個條件」定義在它前面【審查者範本】裡「每條標嚴重度。**三個都符合才是重大**」那一條（到「其他都是小事」為止），也要讀；除了這兩處，那一行之前的段落不是給你的。' +
  '它前面的讀檔檢查、重派、補派已經由腳本做完，結果在下面。' +
  '最終報告的【派工】【讀檔檢查】兩節照下面的派工紀錄與讀檔檢查結果寫（計畫有幾段由你從審查包判）。最終報告當作你最後的文字交回。\n\n' +
  '派工紀錄：\n' + dispatch + '\n\n讀檔檢查結果：\n' + checks + '\n\n有效審查者的報告：\n\n' + reports,
  { label: 'judge', phase: 'Judge', agentType: 'general-purpose', model: 'opus' })

if (typeof judged !== 'string' || !judged.trim()) return '【結論】無法判定（裁決者沒交回報告）'
return judged
