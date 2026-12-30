[English](README.md) | [繁體中文](README.zh-TW.md)

# DD Pipeline (claude-dd)

> A portable Claude Code profile — turning "did the AI actually follow the rules?" into output you can see and gates that can block you

**What it is**: one bash script installs a whole Claude Code working style (skills, agents, commands, scripts, output styles, user-level rules, a global `CLAUDE.md`) into `~/.claude/`. This repo is the source of truth.

**It does three things; only #1 is enforcement**:

1. **A pre-commit gate** — blocks a commit when a directory with code has no `CLAUDE.md`, or one that wasn't staged with it (a shell script with `exit 1`; it doesn't care what the AI decided).
2. **A global `CLAUDE.md`** — asks Claude to cite sources and bans hedges like "should be" / "probably".
3. **An 8-step loop** — stamped into each project by `/dd-init`; every feature increment goes through simplify, review and re-verify.

Items 2 and 3 only raise the floor: Claude Code loads `CLAUDE.md` as context, not configuration ([docs](https://code.claude.com/docs/en/memory): "Claude treats them as context, not enforced configuration").

**For**: people or small teams who use Claude Code daily and would rather have a commit blocked than docs that no longer match the code.
**Not for**: anyone after a lightweight setup (the gate sometimes makes you write a `CLAUDE.md` for a small change). The rules, skills, gate messages and installer output are in Traditional Chinese; adopting it in another language takes more than translating the global template — the block `/dd-init` stamps into each project (and its commit message), the upgrade script that recognises that block line by line, and most skill and agent descriptions (which decide when each gets picked) need translating too.

## Highlights

- **Fewer stops to ask**: reversible steps just happen (including local commits); it stops only for destructive actions, scope changes, or information only you have. Pushing is always left to you
- **Skipping leaves a reason**: when a skill should have fired and didn't, a one-line reason is written; docs and comments follow the criteria in `skills/dd-loop/writing.md`
- **Reuse before writing**: before writing new code it looks for what the project already has, then the standard library, then an installed package; only then does it write something new (global template §3.3)
- **Text it reads is data, not orders**: instructions aimed at the AI inside error messages, logs, web pages or third-party files are treated as data; a red check is not turned green by disabling checks or deleting tests (global template §6.8, §6.2)
- **Only what gets used**: only components with an evidenced usage record are kept, all shipped by default

## Installation

### Prerequisites

- Hard requirements: [Claude Code CLI](https://claude.com/claude-code), Node.js, Git, Bash — the installer exits if one is missing
- Required MCP: `playwright` — checked, never installed, so set up [playwright MCP](https://github.com/microsoft/playwright-mcp) first
- The claude-md-management and skill-creator plugins must already be present locally (via the official marketplace). The installer only registers a plugin it can already find on disk — it never downloads one. Install `skill-creator` yourself once first: `claude plugin install skill-creator@claude-plugins-official`. If claude-md-management isn't on disk either, the same form installs it: `claude plugin install claude-md-management@claude-plugins-official`
- Optional extras (`jq` / `python3`, ffmpeg, an auto-compact window, `AGENTS.md`, a sandbox for `/security-audit`): see ["可選的前置需求" in the architecture doc](DD_PIPELINE_ARCHITECTURE.md#可選的前置需求) *(Traditional Chinese)*

### First-time install

```bash
git clone https://github.com/kopp0510/claude-dd.git
cd claude-dd
./install-dd-pipeline.sh
```

If the script isn't executable, run `chmod +x install-dd-pipeline.sh` first. Progress is shown as 7 steps (`1/7` … `7/7`):

1. Check the environment (missing a hard requirement aborts; optional extras are notices only)
2. Install 14 promoted Skills into `~/.claude/skills/`
3. Install 4 promoted Agents into `~/.claude/agents/`
4. Check MCP servers (read-only, installs nothing)
5. Register the official plugins (claude-md-management, skill-creator); one that isn't on disk is skipped; one with no readable version is skipped with the `claude plugin install` command to run
6. Install `/dd-init`, `/dd-stop` and `/dd-agents` into `~/.claude/commands/`
7. **Diff the global CLAUDE.md**: if it differs, the diff is shown and you're asked whether to overwrite (keeping yours is the default). **On a fresh machine this step defaults to No** — answer `y` or use `--force` to get the full profile

### What installing changes

The ones that matter most (full list: ["安裝會改到什麼" in the architecture doc](DD_PIPELINE_ARCHITECTURE.md#安裝會改到什麼) *(Traditional Chinese)*):

- **Same-name files are replaced**, with or without `--force`; the old copy goes to `~/.claude/backups/pre-install-<timestamp>/` first
- **`~/.claude/settings.json` and `installed_plugins.json` are edited in place, not backed up**
- **The global template makes Claude reply and write commit messages in Traditional Chinese** (commit messages follow the project when it says otherwise)
- **Two hooks become global**: `gate-guard` and the error capture from `self-improving-agent`
- **Every project loads two short rules**, both in Traditional Chinese: an API format rule (`~/.claude/rules/api-design.md`, about 20 lines) and a database schema change rule (`~/.claude/rules/db-migration.md`, 6 lines); a project's own existing API format or migration convention wins
- **Claude removes the git worktrees it opens** (unless you tell it to keep one; it asks first when one still holds uncommitted changes or ignored files that exist only there; branches are not deleted unless you ask, §5.3)
- **Installing the global template counts as consent for Claude to dispatch agents with the Workflow tool** (loop steps 4 and 8, and plan-review); to decline, choose `k` at step 7, don't update with `--force`, and delete that sentence in §7.4
- `--uninstall` leaves your global `CLAUDE.md`, the backups, and each project's stamped block and pre-commit hook (an old-style hook then fails every commit): see ["--uninstall 留下什麼"](DD_PIPELINE_ARCHITECTURE.md#--uninstall-留下什麼) *(Traditional Chinese)*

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

- Step 7 adds, step 8 checks — the order matters; **skipping 7 does not skip 8** (the gate only confirms something was written, not that it is right)
- Steps 3, 4 and 8 cover the whole increment from its recorded start; the last commit alone misses most of it
- Step 4 dispatches at least three reviewers in parallel through the Workflow tool; when the diff is all data, config, comments or docs, or fully covered by mechanical checks, none are dispatched and you check it yourself (details: `skills/dd-loop/SKILL.md`)
- Work spanning several increments goes to `task-planner` first; its draft goes through `plan-review`
- What it costs (review step, main-session context): see ["要花多少" in the architecture doc](DD_PIPELINE_ARCHITECTURE.md#要花多少) *(Traditional Chinese)*

![claude-dd usage flow](diagrams/claude-dd-usage-flow.gif)

![claude-dd 8-step development loop](diagrams/claude-dd-dev-loop.gif)

![claude-dd: how big work runs](diagrams/claude-dd-task-planner.gif)

![claude-dd: how a plan gets reviewed](diagrams/claude-dd-plan-review.gif)

### CLAUDE.md maintenance rules (enforced by pre-commit gate)

- Every folder containing code needs a `CLAUDE.md`, updated in the same batch as the code; whether parent layers were updated too, **the gate does not check**
- It only fires on code extensions and skips `node_modules`, `dist`, `.screenshots`, `migrations` and friends
- Checkpoint commits (step 2) may use `SKIP_DOC_CHECK=1 git commit`; the final commit (step 6) must pass. Skipping only defers: the next normal commit (even one with no code) is blocked until the skipped directories are updated
- `git commit --no-verify` / `-n` is denied by `gate-guard`: it only guards Claude, not you in a terminal; it is global, so it applies even where the gate isn't hooked (it needs `jq` or `python3`; with neither it lets everything through)
- Pause: `/dd-stop on` / `off` / `status`. This clone only; it defers, it does not pardon; the gate half is enforced by the script, the Claude half relies on Claude following the notice; open conversations need a restart to see it; your own terminal commits pass too while paused; the repo's other worktrees pause too
- The memory filename is auto-detected: when the root `CLAUDE.md` is a single line `@AGENTS.md`, the gate treats `AGENTS.md` as the memory file and also requires that one-line `CLAUDE.md` next to every `AGENTS.md` a commit touches and in every directory whose code it changes (measured once: with a `CLAUDE.md` above it, Claude Code loaded a subdirectory's `AGENTS.md` only through that one-line file; known limit: in `claude -p` sessions started from a subdirectory of the project, a one-line file in a directory above did not bring its `AGENTS.md` in; interactive sessions were not measured, see `UPGRADING.md` *(Traditional Chinese)*); otherwise it is `CLAUDE.md`. `/dd-agents` converts an existing project
- The memory filename can also be set explicitly, which overrides detection: `git config --local dd.docfile <name>` (only `--local` is read, so every clone sets it, and global or `-c` settings do not count; a bare filename only, and not a code filename — otherwise every commit exits 1; for `AGENTS.md`, see the core-loop section of the [architecture doc](DD_PIPELINE_ARCHITECTURE.md#核心工作法8-步開發迴圈) *(Traditional Chinese)*)
- When the gate script is missing (a collaborator without claude-dd) it only warns; pre-commit framework and lefthook users paste the snippet `/dd-init` gives them; with husky v9 `/dd-init` writes `.husky/pre-commit` itself
- Why one file per directory, what it costs, and how to go without the gate: see ["為什麼要巢狀 CLAUDE.md" in the architecture doc](DD_PIPELINE_ARCHITECTURE.md#為什麼要巢狀-claudemd) *(Traditional Chinese)*

## Commands

| Command | Description |
|---------|-------------|
| `/dd-init` | Initialise a project: stamp the 8-step cycle into the project memory file (a new project gets `AGENTS.md` plus a `CLAUDE.md` containing only `@AGENTS.md`; a project with a full `CLAUDE.md` keeps it, and one whose `CLAUDE.md` is only that line is stamped in `AGENTS.md`), hook up the pre-commit gate, create `.screenshots/` (only when the project has a frontend — pure backend/CLI skips it), verify plugin dependencies |
| `/dd-stop on` / `off` / `status` | Pause or resume the 8-step loop (steps 3–8) and the pre-commit gate in this project, or show the current state. While paused only implementing, testing and committing happen; the `CLAUDE.md` updates skipped meanwhile are due on resume |
| `/dd-agents` (optionally `--exclude <path>`) | Convert this project's memory files from `CLAUDE.md` to `AGENTS.md`: the content moves to `AGENTS.md` in the same directory and a one-line `CLAUDE.md` containing `@AGENTS.md` stays in its place. It lists what it will do and asks first, then makes one commit and does not push; file contents are not rewritten; open conversations need a restart |
| `/client-quote <request text or folder> [dev price, maintenance price]` | Quote a client request and write two quotes. Send only `client.md`; `internal.md` holds your cost and margin. It asks for your rates the first time and keeps them in `~/.config/client-quote/`. To check it against a past project: `/client-quote 驗證 <folder>`. Needs Python 3.9+ |
| `/output-style ADHD` | Turn on the ADHD response style (short first — 10 lines per reply by default — then action first, numbered steps, progress every turn, short lists, no preamble or closers; written in Traditional Chinese); `/output-style default` turns it off. Claude Code reads style files at startup, so restart after installing. It applies to the current project only (saved to `.claude/settings.local.json`); for a default everywhere, set `"outputStyle": "ADHD"` in `~/.claude/settings.json` — a project's own `.claude/settings*.json` `outputStyle` still wins |

## Promoted Skills (14, deployed by default)

> "Promoted" means the component has an evidenced usage record and therefore ships by default. One exception: `gate-guard` is a safeguard for the gate, not a skill that earned its place through use.

| Skill | Description |
|-------|-------------|
| client-quote | Quote a client request: hours, schedule and price, written as an internal quote and a client-facing one (user-invoked; usage under "Commands") |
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

The installer checks MCP servers but never installs them; only user scope counts as installed. How the check works, its degraded states and limits: ["MCP 檢查" in the architecture doc](DD_PIPELINE_ARCHITECTURE.md#mcp-檢查) *(Traditional Chinese)*.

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

Leftovers that other sources wrote into `~/.claude/skills/` have to be removed by hand: see ["清理外部殘留（手動）" in the architecture doc](DD_PIPELINE_ARCHITECTURE.md#清理外部殘留手動) *(Traditional Chinese)*.

## License

MIT License

Vendored content, each shipping its own upstream licence file:

| Path | Licence | Upstream |
|------|---------|----------|
| `skills/writing-great-skills/LICENSE.txt` | MIT | [mattpocock/skills](https://github.com/mattpocock/skills) — the Fowler smell baseline section of `agents/code-reviewer.md` is adapted from the same source |
| `skills/frontend-design/LICENSE.txt` | Apache-2.0 | attribution/NOTICE terms apply |
| `skills/tech-diagram-gif/LICENSE.txt` | MIT | fireworks-tech-graph contributors (style rules only; see the file for exactly which parts) |
| `skills/self-improving-agent/LICENSE` | MIT | Reza Rezvani |
| `agents/LICENSE.txt` | Apache-2.0 | [anthropics/claude-plugins-official](https://github.com/anthropics/claude-plugins-official) — `agents/code-simplifier.md` differs from the file of the same name in the official `code-simplifier` plugin only in the frontmatter `model` and a one-line change notice; `agents/code-reviewer.md` is a modified file that shares only some lines with the files of the same name in the official `pr-review-toolkit` and `feature-dev` plugins (the file lists the comparison commands and line counts); `code-reviewer.md` and `senior-devops.md` each also carry one passage adapted from concepts in [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills) (MIT) |
| `skills/security-audit/LICENSE.txt` | MIT | [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill) (Cloudflare, Inc.) |
| `output-styles/LICENSE.txt` | MIT | [ayghri/i-have-adhd](https://github.com/ayghri/i-have-adhd) (rules only; see the file for where each section went) |
| `rules/LICENSE.txt` | MIT | [affaan-m/ECC](https://github.com/affaan-m/ECC) (concepts from `skills/api-design` only) and [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills) (concepts for idempotency and database schema changes only); see the file for where each item came from |
| `skills/client-quote/LICENSE.txt` | MIT (own work) | concepts only from [Leanware-io/software-estimation-skills](https://github.com/Leanware-io/software-estimation-skills) (MIT) and [ecappa/web-dev-estimation](https://github.com/ecappa/web-dev-estimation) (declares Apache-2.0, ships no licence text); see the file for which ones |

Intake rules: [CLAUDE.md, "第三方 Skill / Agent 收編檢查清單"](CLAUDE.md) *(Traditional Chinese)*.

## Contributing

Issues and pull requests are welcome.
