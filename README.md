# skills

Reusable skills for Claude and other coding agents, distilled from real projects.

Each skill is a folder with a `SKILL.md`: plain Markdown instructions with a short YAML header (`name`, `description`) that tells the agent when to use it.

## Skills

| Skill | What it does |
|---|---|
| [`resumable-agent-handoff`](resumable-agent-handoff/SKILL.md) | Writes a handoff prompt that lets a coding agent (e.g. Claude Code) build a multi-step project in logical commits, track progress in `PROGRESS.md`, and resume cleanly after a usage limit, crash or context reset. |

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

## Usage example

> I want Claude Code to build a static React portfolio site with Tailwind and Docker. Use the resumable handoff skill and give me the prompt.

The skill collects the missing details (stack, git rules, OS, done criteria), then returns:

1. a self-contained prompt with a phased plan, a `PROGRESS.md` protocol, resume procedure and git rules
2. a one-line resume prompt for later sessions

## Contributing

Issues and pull requests are welcome. If you propose a new skill, keep it general (no project-specific names, paths or credentials) and include a short usage example.

## License

[MIT](LICENSE)
