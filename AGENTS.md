# InterviewAssist Agent Rules

## Start and scope

- Before project work, read this file and the root `next-execute-prompt.md`; verify the branch, `HEAD`, remote state, and worktree.
- Preserve unrelated user changes. Follow the handoff's role, allowed files, evidence gates, and stop conditions.
- Implementation and independent review must be separate tasks. Do not self-certify a review.

## Durable handoff

- Keep the root `next-execute-prompt.md` as the single entry point for the current task. Replace it when the next task changes; do not append old handoffs.
- After every implementation or review, write the next authorized work into the handoff before reporting completion. Derive it from the findings, plan, and remaining gates.
- Keep stable workflow rules here and task-specific scope, findings, evidence, tests, and acceptance criteria in the handoff. Keep historical detail in Git rather than copying it forward.
- Keep the handoff proportionate. State the role and status, target branch and commit, scope and exclusions, verified and pending evidence, completion criteria, stop condition, and next route.
- End each handoff with one routing sentence that states the next role, the condition for starting, and whether to use a fresh or existing session.
- Use model-neutral wording for reviewers. Require a fresh independent review after implementation; do not name a specific review model.

## Commit and push

- Commit each completed handoff update on `main` and push it to `origin/main` after verifying the live remote is still a fast-forward ancestor.
- Never force-push or rewrite shared history. If the remote advanced, stop and report the mismatch.
