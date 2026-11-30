[English](README.md) | [繁體中文](README.zh-TW.md)

# DD Pipeline (claude-dd)

> A portable Claude Code profile — turning "did the AI actually follow the rules?" into output you can see and gates that can block you

**What it is**: a Claude Code profile you can carry between machines — skills, agents, commands, scripts, output styles, and a global `CLAUDE.md`. Clone the repo, run one bash script, and your whole working style is installed into `~/.claude/`. This repo is the source of truth; `~/.claude/` is always a deployment of it.

**What it actually does**: three things, with honestly different strengths.

1. **A pre-commit hook that blocks commits** when a directory containing code has no `CLAUDE.md`, or has one that wasn't staged in the same commit. This one is real enforcement — it's a shell script with `exit 1`, it doesn't care what the AI decided.
2. **A global `CLAUDE.md`** that tells Claude to cite a source for API signatures, version numbers, and project facts, and bans hedges like "should be" / "probably".
3. **An 8-step loop** stamped into each project's `CLAUDE.md` so every feature increment goes through simplify → review → re-verify before the final commit.

**Only #1 is enforcement.** Claude Code loads `CLAUDE.md` as context, not configuration ([docs](https://code.claude.com/docs/en/memory): "Claude treats them as context, not enforced configuration"), so #2 and #3 only raise the floor and leave an auditable record. Anything that must happen every time belongs in a hook.

**Who it's for**: people (or small teams) who use Claude Code daily, keep re-typing the same corrections, want them to survive a machine change, and would rather have a commit blocked than docs that no longer match the code.

**Who it's not for**: anyone after a lightweight setup (the gate will block you, sometimes for a one-off change), or a team that doesn't yet agree stale docs are a real problem. The rule text, skill definitions and installer output are in Traditional Chinese. The mechanisms are language-independent, but adopting it in another language takes more than translating the global template: the block `/dd-init` stamps into each project (and the commit message it uses), the upgrade script that recognises that block by matching its lines, the gate's messages, and most skill and agent descriptions (which decide when each one gets picked) are in Chinese too.

## Highlights

- **Fewer stops to ask** — reversible steps just happen (including local commits and running existing tests); it only stops for destructive actions, scope changes, or information only you can give. Pushing is always left to you
- **Criteria for writing docs and comments** — `skills/dd-loop/writing.md`, pointed to from §3.10 of the global CLAUDE.md, which applies even to projects that don't run the loop: enumerate instead of writing counts, print the cited line when checking a line-number reference, and when fixing "the same claim stated in N places", search by the criterion rather than by the first sentence you found
- **Explicit skill triggering** — when a skill should have fired and didn't, a concrete reason is written out, so skipping leaves an auditable line
- **Usage-inventory model** — only components with an evidenced usage record are kept, all shipped by default
- **Global CLAUDE.md template** — the single source for all of the above, deployed to `~/.claude/CLAUDE.md` after an interactive diff

## Installation

### Prerequisites

- [Claude Code CLI](https://claude.com/claude-code), Node.js, Git, Bash — all four are hard requirements; the installer exits if one is missing
- Required MCP: `playwright` — the installer checks for it but will not install it, so set up [playwright MCP](https://github.com/microsoft/playwright-mcp) first
- **`jq` or `python3`** (either one) — soft dependency. Without both, the plugin step is skipped entirely and the MCP check degrades to string matching, yet the install still succeeds
- Optional: `ffmpeg` — GIF export in tech-diagram-gif; without it that skill delivers SVG. On macOS: `brew install ffmpeg`
- Optional: an auto-compact window — `/autocompact <tokens>` saves one for the current model (Claude Code v2.1.288 and later), a top-level `"autoCompactWindow"` in `~/.claude/settings.json` applies to every model. The environment check reports what it finds in that file and in the `CLAUDE_CODE_AUTO_COMPACT_WINDOW` environment variable — other settings files are not read — and never changes anything; why it matters is under [What the main session costs](#what-the-main-session-costs)
- Optional: reading `AGENTS.md` alongside `CLAUDE.md` — by default Claude Code skips `AGENTS.md` when there is a `CLAUDE.md`, `.claude/CLAUDE.md`, or `CLAUDE.local.md` in the working directory or above it; to read both, set Project instructions to `claude-md-and-agents-md` in `/config` ([official docs](https://code.claude.com/docs/en/memory.md)). The environment check reports the value in `~/.claude/settings.json` — other settings files are not read — and never changes anything
- Optional: an OS-enforced sandbox for `/security-audit` — upstream requires one that disables external networking, uses a sanitized allowlisted environment, enforces resource limits, and allows writes only to assigned scratch paths. Without it the full audit does not execute target code, and leads that need execution stay `needs_validation`. Whether Claude Code's own sandbox provides all four controls is not verified
- The claude-md-management and skill-creator plugins must already be present locally (via the official marketplace). The installer only registers a plugin it can already find on disk — it never downloads one. Install `skill-creator` yourself once first: `claude plugin install skill-creator@claude-plugins-official`. If claude-md-management isn't on disk either, the same form installs it: `claude plugin install claude-md-management@claude-plugins-official`

### First-time install

```bash
git clone https://github.com/kopp0510/claude-dd.git
cd claude-dd
./install-dd-pipeline.sh
```

> If `install-dd-pipeline.sh` isn't executable, run `chmod +x install-dd-pipeline.sh` first.

The installer reports its progress as 7 steps (`1/7` … `7/7`):

1. Check the environment (the hard requirements above; missing any one aborts the install). It also reports the AGENTS.md loading setting and whether an auto-compact window is set — optional, notices only, they never abort
2. Install 13 promoted Skills into `~/.claude/skills/`
3. Install 4 promoted Agents into `~/.claude/agents/` (local backups of code-simplifier / code-reviewer, plus senior-devops / security-auditor)
4. Check MCP servers (read-only — reports scope, installs nothing)
5. Register the official plugins (claude-md-management — the dependency behind nested CLAUDE.md maintenance; skill-creator — authoring and eval-testing skills). A plugin that isn't on disk is skipped with `Plugin 檔案不存在`; one with no readable version is skipped with the `claude plugin install` command to run; one whose `installed_plugins.json` or `settings.json` can't be updated — the file is empty, corrupt, or not exactly one JSON object — is skipped with a warning. Registration comes first and enabling second, so a failed registration doesn't go on to enable the plugin
6. Install the `/dd-init` and `/dd-stop` commands into `~/.claude/commands/`
7. **Diff the global CLAUDE.md** (`~/.claude/CLAUDE.md`): if it differs from the repo template, the diff is shown and you're asked whether to overwrite — keeping your local copy is the default. **On a machine with no global CLAUDE.md yet, this step asks whether to install it and defaults to No** (non-interactive runs take the default too) — answer `y`, or use `--force`, to actually get the full profile. `--force` also skips the diff prompt and overwrites; see [Upgrading](#upgrading)

Plus unnumbered steps: at the end of step 2, the Workflow scripts that `plan-review` and `dd-loop` (step 8 of the loop) carry are also copied into `~/.claude/workflows/` (the Workflow tool only runs saved scripts by `name` from there); before step 2, every skill's `hooks.json` command paths are checked (a relative path aborts); between steps 6 and 7, `check-claude-md.sh` (the gate itself), `dd-init-upgrade.sh` (sorts template lines from your own when `/dd-init` upgrades an old stamp) and `dd-stop.sh` (what `/dd-stop` runs) go into `~/.claude/scripts/` and `adhd.md` (the ADHD response style) into `~/.claude/output-styles/`.

### What installing changes

Worth knowing before you run it:

- **Same-name files are replaced, with or without `--force`.** A skill, agent, command, script, output style or skill Workflow script (`~/.claude/workflows/<skill>.<file>.workflow.js`) already under `~/.claude/` with the same name as one in this repo and different content is replaced by the repo version. The old copy goes to `~/.claude/backups/pre-install-<timestamp>/` first, and the path is printed at the end. The install also deletes the command files an older version of this repo deployed — `dd-help.md`, `dd-docs.md`, `dd-revise.md`, `dd-status.md` under `~/.claude/commands/` — backing each up the same way; a file of your own with one of those names goes too. `dd-stop.md` used to be on that list; the name now belongs to the new `/dd-stop`, so an old copy is replaced by the new one (backed up first). What `--force` adds is the global `CLAUDE.md`: it is overwritten without asking.
- **Two settings files are edited in place and not backed up**: `enabledPlugins` in `~/.claude/settings.json`, and the two official plugins' entries in `~/.claude/plugins/installed_plugins.json`. Only those keys change, but the whole file is written back out, so its formatting may differ afterwards.
- **The global template changes the language Claude uses.** Once it is in place — you answered `y` at step 7 on a fresh machine, chose `o` (or `s`, then `y`) when you already had a different file, or used `--force` — it tells Claude to respond in Traditional Chinese, and to write commit messages in Traditional Chinese unless the project says otherwise. `/dd-init` also commits its changes to your project with a Chinese commit message.
- **Two hooks become global**, because they ship inside skills: `gate-guard` (before every Bash call; it needs `jq` or `python3` to read the command and lets everything through when neither is installed; see the gate rules below) and the error capture from `self-improving-agent` (after every Bash call — it matches the command's output text, not its exit status, so a command that succeeded but printed `error:` or `failed` also gets a reminder injected into the conversation).
- **Claude removes the git worktrees it opens.** Once the global template is in place, §5.2 tells Claude to remove each worktree directory it created (including ones you asked it to create) before reporting back, without asking, unless you tell it to keep one — the template counts as your consent for that one kind of deletion. A worktree a subagent left behind with changes waits until those changes are brought in (merged, cherry-picked, or you say to drop them). It asks first when the worktree still holds uncommitted changes or ignored files that exist only there (an edited `.env`, say), and it does not delete the branch unless you ask (§5.3).
- **Where it has been run**: CI runs the test suites on `ubuntu-latest` and on `macos-latest` with the system `/bin/bash` (3.2). Windows has not been tested. The installer warns, and carries on, when Claude Code is older than 2.1.154.

### Install options

```bash
./install-dd-pipeline.sh --help              # show help
./install-dd-pipeline.sh --check             # check the environment only, install nothing
./install-dd-pipeline.sh --force             # routine update: like a plain run, plus the global CLAUDE.md is overwritten without asking
./install-dd-pipeline.sh --commands-only     # install commands only
./install-dd-pipeline.sh --update            # update skills and agents
./install-dd-pipeline.sh --uninstall         # remove the files this repo deployed and unregister the two official plugins (details below)
./install-dd-pipeline.sh --uninstall --yes   # uninstall without confirmation (for automation; in non-interactive environments every prompt takes its default)
```

`--check` also compares each deployed skill and agent with this repo, the same way the installer does. One that differs is marked "與 repo 不同" ("differs from the repo"; the installer's output is in Traditional Chinese), which means re-running the installer would overwrite it. A deployed file that cannot be read is marked "無法比對" ("cannot compare") instead. The comparison only reports: it changes no file and does not affect the exit code. Commands, scripts, output styles, the Workflow scripts in `~/.claude/workflows/` and the global CLAUDE.md are not compared.

`--uninstall` removes the skills, agents, commands, scripts and output styles this repo deployed — and with the skills, the two global hooks and the Workflow scripts they put in `~/.claude/workflows/`. It goes by the current deploy list, so components this repo has since retired (the `review` skill and the `workflow-review` command) stay where they are; neither a re-install nor `--uninstall` removes them — [UPGRADING.md](UPGRADING.md) *(Traditional Chinese)* has the manual cleanup. It also takes claude-md-management and skill-creator out of `enabledPlugins` in `settings.json` and out of `installed_plugins.json`, even if you had installed them yourself before this repo; other plugins are left alone. (That step needs `jq` or `python3` and a file that parses; otherwise it tells you what to remove by hand.)

What it leaves behind, and what that means:

- **Your global `CLAUDE.md`** is not touched. If it is this repo's template, it still tells Claude to run the loop — to call the `dd-loop` skill and `~/.claude/scripts/check-claude-md.sh` — and both are now gone. Replace or remove it yourself.
- **`~/.claude/backups/`** stays. Files the install replaced are not put back; they are only in there.
- **What `/dd-init` put into your projects** stays: the stamped block and the pre-commit hook. A hook written by `/dd-init` from v1.3.0 on prints a warning and lets the commit through when the gate script is missing. An older one — a bare `"$HOME/.claude/scripts/check-claude-md.sh" || exit 1` — or a hook of your own that calls the gate and fails on a non-zero exit, will fail every commit until you take that line out.

## Upgrading

Routine update:

```bash
git pull && ./install-dd-pipeline.sh --force
```

> **`--force` overwrites your global `CLAUDE.md` without asking.** The interactive diff described above only runs *without* `--force`. The previous version is backed up to `~/.claude/backups/pre-install-<timestamp>/` and the path is printed in the completion message, so it is recoverable — but if you have local edits you want to keep, run the installer without `--force` first and choose `k` (keep local).

For upgrades from older layouts, for moving an existing project onto the 8-step cycle, and for cleaning up retired components after an update, see [UPGRADING.md](UPGRADING.md) *(Traditional Chinese)*.
Structural changes over time are in [CHANGELOG.md](CHANGELOG.md) *(Traditional Chinese)*.

## The core loop: 8-step development cycle

Every **feature increment** runs this (defined in global CLAUDE.md §3.9; the project-specific version is stamped in by `/dd-init`):

```
1. Implement + get the first round of tests passing (never enter a commit with a red light)
2. commit (first one — preserves a restore point from before simplification)
3. code-simplifier (on that increment's diff)
4. code-review (on that increment's diff, run in full — one exception below; Critical/Important findings must be fixed before continuing)
5. Re-verify — rerun the tests, plus curl against the real API / drive a real browser with playwright (screenshots go to .screenshots/)
6. commit (final version)
7. Capture what this round taught you (only if there is something) — `/revise-claude-md` folds any gotcha, command or convention into `CLAUDE.md`
8. Score & fix the CLAUDE.md files this round touched — compute the scope first, then `claude-md-improver` audits only those files
```

Step 7 adds, step 8 checks — and the order matters: run 8 first and step 7 would immediately drop new content into the files it just cleaned up. Skipping 7 does not skip 8: the CLAUDE.md edits the gate forces need auditing too — the gate only confirms something was written, not that it was written correctly. Steps 3, 4 and 8 all measure the increment from its recorded start (set with `~/.claude/scripts/check-claude-md.sh --start-segment` before step 1, read back with `--segment-base`; with a `task-planner` progress table, the start in the table wins), because the last commit alone misses most of it. While the loop is paused with `/dd-stop on`, `--start-segment` records nothing (it prints a line that starts with 「迴圈暫停中」; the script's output is in Chinese): only steps 1 and 2 run then.

Three quality mechanisms, one axis each: the simplifier owns readability, code-review owns correctness and compliance (plus a 12-item Fowler code-smell baseline, carried only when the change adds or restructures code), and real-environment verification owns behaviour. Step 4 has one exception: when the increment's diff is all data, configuration, comments or documentation, or the change is already fully covered by the project's mechanical checks, no agent is dispatched — you check it yourself and attach the evidence. Otherwise the main session **dispatches at least three reviewers itself, in parallel through the Workflow tool** (the global CLAUDE.md §7.4 carries the user's consent to use Workflow for steps 4 and 8 and for plan-review, so installing the template counts as consent; to decline, keep your own copy with k in the interactive comparison, don't update it with `--force`, and delete that sentence; only when that sentence is missing or Workflow cannot be used does it fall back to the Agent tool in a single message, and it tells the user it did) (one run only finds part of it; the five-run experiment is in [CHANGELOG.md](CHANGELOG.md) *(Traditional Chinese)* — search for 「兩發聯集平均」), then verifies each finding against the code; there is no separate adjudicator in between (comparison in `docs/measurements/2026-10-23-reviewer-real-sessions.md`). What goes into the dispatch and how reports are filed: `skills/dd-loop/SKILL.md` (global §3.9 keeps the step list, its gates and the verification lessons, and calls this skill).

**Work that spans several increments** goes to `task-planner` first: it splits the work into ordered increments with small tasks inside each, and writes the progress table into a design doc under `docs/designs/`. A small task runs only steps 1 and 2; once every small task in an increment is committed, the increment runs steps 3–8. The draft goes through `plan-review` before anything is written, and a new session or `/compact` picks up from the table. You don't have to ask: before complex work Claude estimates how many increments it needs and calls `task-planner` itself at two or more (rules in `templates/global/CLAUDE.md` §4.1 and `skills/task-planner/SKILL.md`).

![claude-dd: how big work runs](diagrams/claude-dd-task-planner.gif)

![claude-dd: how a plan gets reviewed](diagrams/claude-dd-plan-review.gif)

![claude-dd 8-step development loop](diagrams/claude-dd-dev-loop.gif)

Step 1 proves the thing you built is right; step 5 proves that simplifying it and applying review findings didn't break it. Different purposes — neither substitutes for the other.

The full path from zero to daily use (install once, stamp each project once, put the plan for complex work through `plan-review`, then every feature increment runs the same loop):

![claude-dd usage flow](diagrams/claude-dd-usage-flow.gif)

### What the review step costs

Step 4 is the expensive one. When an increment contains hand-written code, the main session dispatches at least three reviewers, and the `agents/code-reviewer.md` shipped here sets `model: sonnet` (opus until 2026-11-26); an increment that is all data, configuration, comments or documentation, or is fully covered by mechanical checks, dispatches none. Two measurements exist. They measure different things, and neither is a price per increment:

- **Time per reviewer in real sessions, before the current way of dispatching**: 311 reviewer runs taken on 2026-10-23 from the maintainer's own session logs (roughly the previous 30 days) — median 11.8 minutes, 90th percentile 27.7 minutes. This is wall time: it includes model thinking and tool execution, and a reviewer that was woken up to continue has the idle gap counted in. The dispatch rules changed the next day (the diff is now handed over as one prepared file, and the main session dispatches the reviewers itself); real sessions have not been measured again since.
- **One whole review under the current rules, on a bench**: 2026-10-24, four runs over two fixed test diffs of 203 and 249 lines. A whole run took 221–327 seconds (average 269) and its slowest single reviewer 139–226 seconds; cost was US$3.89–6.89 per run (average 5.13), read from the last result record, which the measurement itself notes may be low. Four runs on small fixed diffs are too few to budget with.

Both are in `docs/measurements/2026-10-23-reviewer-real-sessions.md`, with the method and the limits.

### What the main session costs

The other large share is the main session itself: every request carries the whole conversation so far, until Claude Code compacts it. When that happens is the auto-compact window. One job from 2026-11-14 (UTC), measured afterwards from the session log (one session, n=1; nothing here is converted to money):

- 124 main-session requests over 104 minutes; the context each one carried grew from 244,546 to 759,029 tokens. The model in use (`claude-fable-5-2`) had no auto-compact window saved when `~/.claude/settings.json` was read right after the job.
- Earlier in the same session, the model that had a 400,000-token window in that same read (`claude-opus-5-5`) compacted automatically 12 times, at 366,594–385,382 tokens each. The model without one compacted automatically once, at 969,715 — one observation on one model, not a figure for others. After `/autocompact 400000` was run for that model, its next automatic compaction came at 371,343.

`/autocompact <tokens>` saves the window for the current model only (Claude Code v2.1.288 and later; earlier versions saved one window for every model), so when no top-level value is set, switching to a model you have not set puts you back on that model's default. A top-level `"autoCompactWindow"` in `~/.claude/settings.json` applies to every model, and a per-model value takes precedence over it; the `CLAUDE_CODE_AUTO_COMPACT_WINDOW` environment variable takes precedence over the settings. The installer's environment check (step 1, also run by `--check`) reads `~/.claude/settings.json` and that environment variable and reports what it finds there; it does not read other settings files, and it only reports. What compacting earlier does to the quality of later work was not measured.

Method, script and limits: `docs/measurements/2026-11-15-main-session-context.md`.

### CLAUDE.md maintenance rules (enforced by pre-commit gate)

- Every folder containing code needs a `CLAUDE.md`, updated in the same batch as the code. The cascade upward through the parent layers is a §3.9 rule, **not** something the gate checks — it only looks at the directory whose code changed, so a stale parent produces no signal at all
- The gate is `~/.claude/scripts/check-claude-md.sh`, hooked by `/dd-init` into `.git/hooks/pre-commit`, or into the `core.hooksPath` directory when one is set (this repo is). For projects that manage hooks with the pre-commit framework or lefthook, `/dd-init` does not add the gate automatically — it hands you a snippet to add to `.pre-commit-config.yaml` / `lefthook.yml` yourself; with husky v9, `/dd-init` writes it into `.husky/pre-commit` itself. When the gate script is missing (a collaborator without claude-dd), it only warns and the commit goes through; when it blocks, the message tells the AI how to fix it
- **The memory filename is configurable**: it defaults to `CLAUDE.md`, and `git config --local dd.docfile GEMINI.md` makes the gate look for that name instead, for repos allowed only one specific filename. Only `--local` is read (it lives in `.git/config`, is never committed, so every clone sets it itself): a global setting, `-c dd.docfile=…` and `GIT_CONFIG_PARAMETERS` do not take effect. Only a bare filename is accepted (no path or spaces, not starting with `-`), and it must not be a code filename (an extension on the gate's code list, e.g. `main.py`); otherwise every commit exits 1.
  Once set, step 8 of the loop computes its scope by that filename too; `claude-md-improver` only looks for `CLAUDE.md`-style filenames (never `AGENTS.md`), so in such a project step 8 skips it and reviews each file against the criteria in `skills/dd-loop/writing.md`.
  If you set it to `AGENTS.md`, note that Claude Code skips `AGENTS.md` by default when there is also a `CLAUDE.md`, `.claude/CLAUDE.md`, or `CLAUDE.local.md` in the working directory or above it; set Project instructions to `claude-md-and-agents-md` in `/config` ([official docs](https://code.claude.com/docs/en/memory.md); the environment check reports the current value)
- It only fires on code extensions (`js|ts|py|go|rs|sh|…`) and skips `node_modules`, `dist`, `.screenshots`, `migrations` and friends. A markdown- or config-only change does not trigger it *by itself* — but see the next point: SKIP debt blocks it anyway
- Escape hatch for checkpoint commits (step 2): `SKIP_DOC_CHECK=1 git commit`. The final commit (step 6) must pass cleanly. Skipping is not a pardon: the gate tracks every directory skipped since the increment's start, and the next normal commit — even one with no code in it — is blocked until those directories' `CLAUDE.md` files are updated
- `git commit --no-verify` / `-n` skips the gate entirely. When Claude tries it, `gate-guard` denies the command and points to `SKIP_DOC_CHECK=1`. It only guards Claude — a human typing `--no-verify` in a terminal is not stopped; it is installed globally, so it applies even in projects without the gate
- To switch the gate and steps 3–8 off for a while: `/dd-stop on`; `/dd-stop off` switches them back on and `/dd-stop status` shows where things stand. It applies to this clone only (the flag lives in `.git/config`; the pause notice Claude reads goes into an untracked `CLAUDE.local.md`). Pausing defers, it does not pardon: directories whose code changed during the pause without a `CLAUDE.md` update are listed when you resume, and later commits are blocked until they are updated. The gate half is enforced by the script; the Claude half relies on Claude following the notice, and conversations that are already open have to be restarted to see it. While paused, your own terminal commits pass too, and the gate is paused in the repo's other worktrees as well

## Why nested CLAUDE.md files

The gate demands one `CLAUDE.md` per code-bearing directory rather than one big file at the root. That's a deliberate trade, and it isn't free.

**The mechanism** (from the [official docs](https://code.claude.com/docs/en/memory)): `CLAUDE.md` files *above* your working directory are "loaded in full at launch", while files in *subdirectories* "load on demand when Claude reads files in those directories". Everything discovered is concatenated, not overridden, ordered from the filesystem root down — so the file closest to where you're working is read last.

**Why it's worth it**

- **Context is the scarce resource.** The docs recommend keeping a single `CLAUDE.md` under 200 lines, because "longer files consume more context and reduce adherence". A monorepo can't describe every subsystem in 200 lines. Nesting lets `src/api/CLAUDE.md` cost nothing until Claude actually opens something in `src/api/`.
- **`@import` does not solve this.** It's the obvious alternative and it doesn't work for context: imported files "still load and enter the context window at launch". Splitting a big file into imports buys you organization, not budget. Real subdirectory files are the only mechanism that defers loading.
- **The docs go where the change goes.** A rule about the API layer sitting next to the API layer is more likely to be updated when that layer changes — which is precisely what the gate enforces by requiring the same-batch update.

**What it costs, what's already mitigated, and what's left**

- **Documentation theatre.** The gate verifies a file exists and was staged. It cannot verify the content is true.
  *Mitigation*: the gate's message dictates the repair format (read the directory, then write its job, key files, conventions and relationship to the parent), and §3.9 of the global template requires writing what you actually read.
  *Residual*: that is context, not enforcement — a determined shortcut still passes; the gate only raises the cost of faking it.
- **Friction on small changes.** Adding a `CLAUDE.md` for a directory you only meant to touch once is real overhead.
  *Mitigation*: it only fires on code extensions; `SKIP_DOC_CHECK=1` covers checkpoint commits, but only defers — the next normal commit still asks for the file.
  *Residual*: the first commit that puts code into a new directory costs you a file.
- **More files, more contradictions.** "If two rules contradict each other, Claude may pick one arbitrarily."
  *Mitigation*: step 8 of the loop runs `claude-md-improver` on the files the round touched, and §3.9 asks for a check up the parent layers.
  *Residual*: nothing *detects* a contradiction; periodic review is still on you.
- **Nested files don't survive `/compact`.** Per the docs, root `CLAUDE.md` is re-injected after compaction but nested files "are not re-injected automatically; they reload the next time Claude reads a file in that subdirectory".
  *Mitigation*: editing code in that directory means reading a file there first, which reloads it.
  *Residual*: only changing code from memory after a compaction without reading anything there.

If those trade-offs still sound worse than the problem you have, use a single root `CLAUDE.md` and leave the gate out: it only runs in a project where `/dd-init` hooked it, so don't run `/dd-init` there. In a project that already has it and only needs a break, use `/dd-stop on` (the `CLAUDE.md` updates skipped meanwhile are due when you resume). The 8-step loop still runs from §3.9 of the global template. Two things stay on either way: `gate-guard` keeps Claude from committing with `--no-verify` in every project (as long as `jq` or `python3` is installed), and §3.9 still asks — as prose, with nothing enforcing it — for nested `CLAUDE.md` updates.

## Commands

| Command | Description |
|---------|-------------|
| `/dd-init` | Initialise a project: stamp the 8-step cycle into `CLAUDE.md`, hook up the pre-commit gate, create `.screenshots/` (only when the project has a frontend — pure backend/CLI skips it), verify plugin dependencies |
| `/dd-stop on` / `off` / `status` | Pause or resume the 8-step loop (steps 3–8) and the pre-commit gate in this project, or show the current state. While paused only implementing, testing and committing happen; the `CLAUDE.md` updates skipped meanwhile are due on resume |
| `/output-style ADHD` | Turn on the ADHD response style (short first — 10 lines per reply by default — then action first, numbered steps, progress every turn, short lists, no preamble or closers; written in Traditional Chinese); `/output-style default` turns it off. Claude Code reads style files at startup, so restart after installing. It applies to the current project only (saved to `.claude/settings.local.json`); for a default everywhere, set `"outputStyle": "ADHD"` in `~/.claude/settings.json` — a project's own `.claude/settings*.json` `outputStyle` still wins |

## Promoted Skills (13, deployed by default)

> "Promoted" means the component has an evidenced usage record and therefore ships by default. One exception: `gate-guard` is a safeguard for the gate, not a skill that earned its place through use.

| Skill | Description |
|-------|-------------|
| code-simplifier | Code simplification (the wrapper used at step 3 of the loop) |
| dd-loop | How each step of the 8-step loop is done (start point and range, step-4 dispatch and filed reports, step-8 range); global §3.9 calls it at the start of each increment and before steps 3, 4 and 8 |
| design-brainstorm | Socratic design dialogue — look facts up yourself, only ask the human about decisions |
| frontend-design | Frontend visual design |
| gate-guard | Hook-only plugin (no skill): stops Claude from bypassing the `CLAUDE.md` gate with `git commit --no-verify` / `-n` / `-c core.hooksPath=` (turning hooks off beforehand with `git config core.hooksPath` is not caught) |
| plan-review | Adversarial plan review — 3+ reviewers (haiku) attack the plan in parallel through a Workflow script, then an adjudicator (Opus) keeps only the criticism that checks out |
| security-audit | Security guidance and vulnerability review; the full-audit workflow (reconnaissance → coverage-led hunting waves → independent validation → report artifacts) runs only on an explicit audit request (vendored from [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill), user-invoked — run it with `/security-audit`) |
| self-improving-agent | Memory auditing and knowledge distillation |
| task-planner | Feature-increment planning, with the progress table written into the design doc |
| tech-diagram-gif | Technical diagrams with GIF export (style specs vendored from [fireworks-tech-graph](https://github.com/yizhiyanhua-ai/fireworks-tech-graph)) |
| verification-gate | Pre-completion gate — claiming done requires fresh evidence |
| worktree-manager | Git worktree isolation |
| writing-great-skills | Reference for writing skills (vendored from [mattpocock/skills](https://github.com/mattpocock/skills), user-invoked) |

## Official plugins (managed by the installer)

| Plugin | Purpose |
|--------|---------|
| claude-md-management | Auditing and updating nested CLAUDE.md files (`claude-md-improver` skill + `/revise-claude-md`) — the documentation-maintenance dependency of the 8-step cycle |
| skill-creator | Authoring skills and measuring them: interview → draft → run the same eval prompts with and without the skill → grade → iterate. Complements `writing-great-skills`, which is the reference for *how to write* one. Its `scripts/quick_validate.py` needs PyYAML (`pip3 install pyyaml`); the rest of the skill works without it |

### Recommended third-party plugin (not managed by the installer)

| Plugin | Purpose | Install |
|--------|---------|---------|
| [claude-mem](https://github.com/thedotmack/claude-mem) | Cross-conversation memory (records sessions via lifecycle hooks, with bundled search tools) | `npx claude-mem install` |

> claude-mem is a plugin, not an MCP server, so the installer's MCP check does not see it.

## MCP

The installer checks for MCP servers but never installs them, and it **distinguishes configuration scope**. A ✅ requires the server to be under the root `mcpServers` key of `~/.claude.json` (official scope name `user`, available in every project). A server configured only under an individual project (official scope `local`) is reported as "configured in N projects only" — it is unavailable elsewhere, which for a working method built around portability is equivalent to not installed.

Degraded states are reported distinctly, so "I can't tell" never turns into a confident claim:

| Situation | Reported as |
|---|---|
| `~/.claude.json` can't be parsed (corrupt), or isn't exactly one JSON object | 無法判定 — cannot determine |
| Neither `jq` nor `python3`, name found by string match | 疑似已設定…範圍未知 — probably configured, scope unknown |
| Neither `jq` nor `python3`, name not found | 未安裝 — not installed (a required MCP also gets a ❌) |

That last row is the honest caveat: a string-match miss is reported as not installed, though it can't actually prove that.

> **Limitation**: the third official scope (`project` — a `.mcp.json` in the project root) does not live in `~/.claude.json`, so this check cannot see it and will under-report in that case. For the complete picture use `claude mcp list`, which lists all three scopes.

When installing an MCP server, specify user scope so it is available in every project:

```bash
claude mcp add --scope user context7 -- npx -y @upstash/context7-mcp@latest
```

### Required

| MCP | Description | Source |
|-----|-------------|--------|
| playwright | Browser automation (frontend verification at step 5 of the loop) | [playwright-mcp](https://github.com/microsoft/playwright-mcp) |

### Optional

| MCP | Description | Source |
|-----|-------------|--------|
| context7 | Version-accurate official library documentation (backs global CLAUDE.md §2.5, "never infer an API from its name") | [@upstash/context7-mcp](https://github.com/upstash/context7) |
| sequential-thinking | Sequential reasoning | [@modelcontextprotocol/server-sequential-thinking](https://www.npmjs.com/package/@modelcontextprotocol/server-sequential-thinking) |
| serena | Code assistant | [serena](https://github.com/oraios/serena) |
| google-docs | Google Docs integration | [google-docs-mcp](https://github.com/a-bonus/google-docs-mcp) |
| googleDrive | Google Drive integration | [gdrive-mcp-server](https://github.com/felores/gdrive-mcp-server) |

## Cleaning up foreign leftovers (manual)

The installer only manages what **this repo deployed**. Leftovers written into `~/.claude/skills/` by other sources — third-party skill installers, older install bundles — have to be cleaned up by hand. The known shapes:

| Type | Example | Risk |
|---|---|---|
| Install-bundle zip | `~/.claude/skills/*.zip` | Pure junk: never loaded, just takes up space |
| Category subdirectories | `~/.claude/skills/{communication,development,documentation,git,security}/` | Contain skills with the same names as this repo's agents (e.g. `code-reviewer`, `security-auditor`) and collide with them |

To find them:

```bash
find ~/.claude/skills -maxdepth 1 -name '*.zip'                    # zip leftovers (in zsh an unmatched glob is an error, hence find)
ls -d ~/.claude/skills/{communication,development,documentation,git,security} 2>/dev/null  # category-directory leftovers
```

Once you have confirmed they are not DD pipeline content, remove them by hand with `rm` / `rm -rf`.

## License

MIT License

Vendored content, each shipping its own upstream licence file:

| Path | Licence | Upstream |
|------|---------|----------|
| `skills/writing-great-skills/LICENSE.txt` | MIT | [mattpocock/skills](https://github.com/mattpocock/skills) — the Fowler smell baseline section of `agents/code-reviewer.md` is adapted from the same source |
| `skills/frontend-design/LICENSE.txt` | Apache-2.0 | attribution/NOTICE terms apply |
| `skills/tech-diagram-gif/LICENSE.txt` | MIT | fireworks-tech-graph contributors (style rules only; see the file for exactly which parts) |
| `skills/self-improving-agent/LICENSE` | MIT | Reza Rezvani |
| `agents/LICENSE.txt` | Apache-2.0 | [anthropics/claude-plugins-official](https://github.com/anthropics/claude-plugins-official) — `agents/code-simplifier.md` differs from the file of the same name in the official `code-simplifier` plugin only in the frontmatter `model` and a one-line change notice; `agents/code-reviewer.md` is a modified file that shares only some lines with the files of the same name in the official `pr-review-toolkit` and `feature-dev` plugins (the file lists the comparison commands and line counts) |
| `skills/security-audit/LICENSE.txt` | MIT | [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill) (Cloudflare, Inc.) |
| `output-styles/LICENSE.txt` | MIT | [ayghri/i-have-adhd](https://github.com/ayghri/i-have-adhd) (rules only; see the file for where each section went) |

Intake rules: [CLAUDE.md, "第三方 Skill / Agent 收編檢查清單"](CLAUDE.md) *(Traditional Chinese)*.

## Contributing

Issues and pull requests are welcome.
