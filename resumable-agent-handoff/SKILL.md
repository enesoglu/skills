---
name: "resumable-agent-handoff"
description: "Write a handoff prompt that lets a coding agent (e.g. Claude Code) build a multi-step project in logical commits and pick up where it stopped after a usage limit or crash."
---

# Resumable Agent Handoff

Use this when a person wants to hand a sizeable implementation to Claude Code (or another coding agent) and the work may outlast one session: usage limits, a context reset, a crash, or the person stopping for the day. The output is a single prompt, plus the files it tells the agent to create, so that any fresh session can work out exactly where things stand and carry on without redoing or breaking finished work.

## What to collect first

Get these from the conversation, the repo, or one short question. Don't invent them:

1. **Goal and scope**: what is being built, what is explicitly out of scope.
2. **Stack and decisions already made**: frameworks, versions, hosting, naming language for code versus UI text.
3. **Repo facts**: path, branch, whether it is empty or existing, anything that must stay untouched (legacy folders, generated data, secrets).
4. **Git rules**:
   - commit style (default: Conventional Commits)
   - whether co-author or AI trailers are allowed (ask; some people forbid them)
   - push policy (default: the agent never pushes)
5. **Environment**: OS and shell (PowerShell vs bash changes the commands), ports already taken, and services that run in Docker.
6. **Done criteria**: how the person will judge each part finished, such as tests passing, a page rendering, or a command succeeding.

## The prompt you produce

Write it as one self-contained Markdown block the person pastes into the agent. Sections, in order:

### 1. Context
Two to five sentences: what the project is and why. Then the decisions as a bullet list, and the out-of-scope list. Mark anything the agent must not change.

### 2. Work plan as phases
Break the work into phases that each end in a working, committable state. Size each phase to fit comfortably in one session. Give each phase:
- a short ID and title (`P3: auth with Google provider`)
- the concrete tasks
- its done check: a command to run or a thing to verify
- the commits it should produce (planned subjects, so history comes out logical)

Order the phases so that each one only depends on earlier ones. Put risky or foundational work (schema, auth, build setup) first.

### 3. Progress file protocol
Instruct the agent to create and maintain `PROGRESS.md` at the repo root. Unless the person says otherwise, it is committed, because a fresh clone should be able to resume too. Required structure:

```markdown
# Progress

## Status
Current phase: P3 (in progress)
Last commit: <short sha> <subject>
Updated: <date/time>

## Phases
- [x] P1: project scaffold. Done, verified with `npm run build`
- [x] P2: database schema. Done, migrations applied
- [ ] P3: auth (in progress)
  - [x] Auth.js config
  - [ ] protect /api routes   <- NEXT
- [ ] P4: ...

## Decisions made during work
- <date>: chose X over Y because Z

## Open questions for the human
- ...

## Known issues / TODO
- ...
```

Rules for the agent:
- Read `PROGRESS.md` **before doing anything else** in every session. If it doesn't exist, this is a fresh start.
- Mark the very next sub-task with `<- NEXT` so a resumed session doesn't have to guess.
- Update the file **in the same commit** as the work it describes, never in a later catch-up commit, so the file and the code can't disagree.
- Record any decision that deviates from the prompt, with a one-line reason.
- Put anything that needs the human under Open questions, then keep working on what isn't blocked rather than stopping.

### 4. Resume procedure
Tell the agent exactly what to do when it starts a session and `PROGRESS.md` already exists:
1. Read `PROGRESS.md` and the last ~10 entries of `git log --oneline`.
2. Run `git status`. If there are uncommitted changes, inspect them. Finish and commit them if they match the `<- NEXT` task; otherwise stash them and note it in the progress file. Never discard them silently.
3. Run the done check of the last completed phase to confirm the tree still works.
4. Continue from `<- NEXT`.

### 5. Git rules
Spell them out, adapted to what the person said:
- One logical change per commit. Don't commit half a refactor or several unrelated changes together.
- Commit style: Conventional Commits (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`, `test:`), subject in imperative mood and at most 72 characters.
- No phase IDs or "step 3" in commit messages; history should read like normal engineering work.
- Trailers: include or forbid `Co-Authored-By` / AI attribution exactly as the person specified.
- **Never run `git push`**, never force-push, and never rewrite published history, unless the person has explicitly allowed it.
- Never commit secrets, `.env` files, large generated data, or licensed assets that must stay private (fonts, for example). Add them to `.gitignore` first.

### 6. Working rules
- Stay inside scope. Log ideas under Known issues instead of building them.
- Prefer running the done check over assuming. If a check fails, fix it before moving on.
- When the limit is near or a natural break comes, finish the current sub-task, commit with `PROGRESS.md` updated, and stop cleanly. A clean stop beats a half-done larger step.
- Ask the human only for real blockers: credentials, product decisions, or anything destructive.

### 7. First instruction
End the prompt with the literal first action, for example: "Start by reading PROGRESS.md if it exists; otherwise create it from the plan above and begin P1."

## Short resume prompt

Also give the person a one-liner to paste into later sessions:

> Continue the project. Read PROGRESS.md and recent git log, follow the resume procedure, and pick up from the task marked NEXT. Same git rules as before: logical commits, no push.

## Checklist before handing over

- Every phase has a done check and planned commits.
- The trailer and push rules match what the person actually said.
- OS-specific commands match their shell.
- Nothing in the prompt contains secrets, personal contact data, or private paths the person didn't intend to share.
- The prompt still works if the reader has never seen this conversation.