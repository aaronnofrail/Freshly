---
name: task-decomposition
description: Breaks a large software goal into small, verifiable tasks with dependencies, ownership, acceptance criteria, and file boundaries.
---

# Task Decomposition

When asked to implement a broad feature or milestone:

1. Inspect the repository and relevant project documentation first.
2. Identify the desired outcome and constraints.
3. Split work into tasks small enough to complete and verify independently.
4. For each task define:
   - ID and concise title
   - goal and expected output
   - owner (main agent or named subagent)
   - exact files/directories allowed to change
   - dependencies
   - acceptance criteria
   - verification commands
   - risks and rollback notes when relevant
5. Build a dependency order. Do not schedule a task before its prerequisites.
6. Identify tasks that can safely run in parallel.
7. Avoid artificial task splitting: tasks should produce useful, reviewable increments.
8. Keep the task board current and mark a task complete only with evidence.

For Freshly, preserve all finalized decisions in `docs/`. Never split tasks in a way that permits two agents to edit the same files concurrently.
