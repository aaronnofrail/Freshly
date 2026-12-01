---
name: dispatching-parallel-agents
description: Delegates independent, bounded tasks to specialist Gemini CLI subagents and coordinates safe integration.
---

# Dispatching Parallel Agents

Use parallel subagents only when tasks are genuinely independent.

## Before dispatch
- Confirm prerequisites and shared contracts are stable.
- Assign exclusive file/directory ownership to each agent.
- Give each agent the same relevant product constraints.
- Specify inputs, outputs, acceptance criteria, tests, and files it must not touch.
- Keep shared files (lockfiles, API specs, root configs, migration ordering) under one owner or handle them sequentially.

## During execution
- Dispatch independent tasks concurrently when the CLI supports it.
- Do not assume a subagent has completed until it returns a result.
- Do not let agents overwrite each other's work.
- If one task changes a shared contract, pause dependent tasks and communicate the change.

## Integration
- Review each agent's diff and completion report.
- Run formatters, tests, and builds at integration boundaries.
- Resolve conflicts deliberately; never discard work silently.
- Update `.agent-workflow/TASK_BOARD.md` with evidence.
- If parallel execution is unavailable, execute the same tasks sequentially and be transparent.

## Freshly example
Database migration design precedes backend persistence. Backend API contracts precede dependent mobile/web integration. Flutter and web UI work can proceed in parallel after the API contract is stable. QA should test each completed slice and the integrated system.
