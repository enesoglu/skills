# skills

Reusable skills for coding agents, distilled from real projects.

Each skill is a folder with a `SKILL.md`: plain Markdown instructions with a short YAML header (`name`, `description`) that tells the agent when to use it.

## Skills

| Skill | What it does |
|---|---|
| [`resumable-agent-handoff`](resumable-agent-handoff/SKILL.md) | Writes a handoff prompt that lets a coding agent (e.g. Claude Code) build a multi-step project in logical commits, track progress in `PROGRESS.md`, and resume cleanly after a usage limit, crash or context reset. |
| [`oss-contribute`](oss-contribute/SKILL.md) | Shortlists GitHub issues for outside contributors, checks for competing work, and coordinates selected fixes in separate worktrees with independent review and optional draft PRs. |
| [`agent-orchestrator`](agent-orchestrator/README.md) | Turns a Claude Code session into the orchestrator of OpenCode coding agents, with Codex and Claude subagents for important work. Ships scripts for launching, watchdogs, a serialised verification gate, cleanup and usage checks. |
| [`turkish-locale-safety`](turkish-locale-safety/README.md) | Finds and fixes Turkish text bugs (`İ/ı` case conversion, alphabetical order, answer and search matching, slugs, regex, PostgreSQL collation) with shared helpers for JS and Python and runnable checks for Node, Python, Java and PostgreSQL. |

## Installation

### Claude Code

Copy a skill folder into your personal or project skills directory:

```bash
# personal (all projects)
cp -r resumable-agent-handoff ~/.claude/skills/

# or project-only
cp -r resumable-agent-handoff .claude/skills/
```

### Claude apps

Zip the skill folder (the folder itself, with `SKILL.md` inside) and upload it through the Skills section of Claude's settings.

### Other agents

`SKILL.md` is plain Markdown. Paste it into your agent's system prompt or rules file (`AGENTS.md`, `.cursorrules`, etc.).

Give the agent access to the whole skill folder when it contains linked references, scripts or helpers. For an [Agent Skills](https://agentskills.io/) client, install the folder in the client's personal or project skill directory.

## Usage examples

### resumable-agent-handoff

> I want Claude Code to build a static React portfolio site with Tailwind and Docker. Use the resumable handoff skill and give me the prompt.

The skill collects the missing details (stack, git rules, OS, done criteria), then returns:

1. a self-contained prompt with a phased plan, a `PROGRESS.md` protocol, resume procedure and git rules
2. a one-line resume prompt for later sessions

### oss-contribute

> Use `oss-contribute` to shortlist up to five open issues in `owner/project`. Check for competing work and wait for my selection.

> Work on issues #12, #34 and #56 in parallel. Open draft PRs if they pass independent review.

The skill uses the host's subagents when available. It can inspect issues with a GitHub connector, the `gh` CLI or the API. Git and suitable permissions are needed to implement changes and publish drafts.

### agent-orchestrator

> Orchestrate these tasks with OpenCode agents: add CSV export to the reports page, fix the timezone bug in the order list, and raise test coverage of the parser. Use free models where you can; ask me before using Codex.

The skill sets up `.orchestration/` in the repository, checks tools and usage, asks for the budget mode once, then writes a brief and a worktree per task, launches the agents in the background, has each result reviewed, and integrates it under the repository's own rules.

### turkish-locale-safety

> Players say "IŞIK" is rejected when the answer is "ışık". The check is `answer.trim().toLowerCase() === expected.toLowerCase()`. Fix it.

The skill sorts each string operation into machine text or Turkish text, audits the code, replaces both sides of the check with one shared `normalizeForMatch`, and adds the failing input to the regression fixtures.

## Contributing

Issues and pull requests are welcome. If you propose a new skill, keep it general (no project-specific names, paths or credentials) and include a short usage example.

## License

[MIT](LICENSE)
