# Next Execute Prompt — Interview Pack Phase 6A.1: Documentation Authority Cleanup

Baseline: latest clean `origin/main`.

Phase 6A implementation commit:

```text
2bdd7280a218719ade59117705d8fe0223c9ceba
Retire legacy Interview Profile runtime
```

Independent audit result:

- production Interview Profile / JD-analyzer subsystem removal: PASS;
- AppCoordinator no-Profile runtime: PASS;
- KnowledgeRetriever Profile Focus/Support removal: PASS;
- PromptBuilder Profile/JD role-context removal: PASS;
- Active Interview Pack behavior preserved: PASS;
- Reference backward-compatibility fields preserved: PASS;
- History compatibility preserved: PASS;
- legacy Markdown-pack compatibility untouched: PASS;
- **final Phase 6A acceptance is HOLD only because `docs/README.md` still describes the superseded migration-era workflow.**

This is a **documentation-only correction**.

Work directly on `main`.
Do not create a branch.
Do not modify production Swift, tests, Pack parser, retrieval tuning, or runtime behavior.

---

## 1. Fix `docs/README.md` authority text

The current `docs/README.md` still says:

```text
The primary live workflow is being changed to:
...
search prepared primary questions + prepared follow-ups + quick answers first
...
```

That is no longer true and conflicts with the accepted two-section Pack design.

Replace the migration-era wording with the current production model:

```text
FINAL interview Markdown
    -> Import / Activate as Active Interview Pack
    -> current-parent follow-up
    -> Questions
    -> Broad Questions
    -> PACK_MISS
         -> global VERIFIED Matrix / boundary-safe bridge
         -> AI REFERENCE — UNVERIFIED when policy allows

No Active Interview Pack
    -> global VERIFIED Matrix + professional/general reasoning
```

State explicitly:

- the Active Interview Markdown Pack is the only interview-specific setup;
- Interview Profile / JD Analyzer has been retired from production;
- STAR Library is supporting evidence only, not a direct search domain;
- there is no separate Technical Quick Answers search domain;
- normative new packs use exactly `## Questions` and `## Broad Questions`;
- explicit follow-ups remain parent-scoped;
- History provenance is archival only and never becomes evidence;
- old Markdown legacy-format compatibility still exists temporarily and is deferred to Phase 6B.

Remove wording that says the product direction "is being changed".

Remove wording that implies:

```text
primary questions + follow-ups + quick answers
```

is the current search architecture.

---

## 2. Keep document authority ordering accurate

Preserve the intended read order, but make the descriptions reflect current reality:

1. `INTERVIEW_PACK_DESIGN.md` — approved architecture.
2. `INTERVIEW_PACK_AUTHORING_TEMPLATE.md` — normative authoring format.
3. `../next-execute-prompt.md` — next execution task.
4. `ARCHITECTURE.md` — current implementation baseline.

Do not restore deleted Profile-first design documents.

Do not rewrite historical validation documents.

---

## 3. No code/test changes

This pass must not modify:

- `StealthApp/Sources/**`;
- `StealthApp/Tests/**`;
- `README.md`;
- parser/retriever/store behavior;
- Reference schema;
- History schema.

If a code change appears necessary, stop and report rather than expanding scope.

---

## 4. Verification

Run:

```sh
git checkout main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
```

Then after editing:

```sh
git diff --check
git diff -- docs/README.md
git status --short
```

Also verify:

```sh
grep -n "quick answers\|Quick Answers\|being changed\|Interview Profile" docs/README.md
```

Expected:

- no migration-era "being changed";
- no current-workflow "quick answers";
- Interview Profile may be mentioned only as **retired** / removed historical context.

No Xcode build is required because this task is documentation-only.

---

## 5. Commit / push

Work directly on `main`.

Suggested commit:

```text
Align documentation authority with Pack-first runtime
```

Push `origin/main`.

Stop after this documentation fix.

Do not start Phase 6B automatically.

---

## 6. Final report

Report:

1. starting/final SHA;
2. changed files;
3. exact obsolete workflow wording removed;
4. exact current workflow wording added;
5. confirmation no production/test files changed;
6. `git diff --check` result;
7. grep result;
8. confirmation no branch;
9. confirmation Phase 6B not started.

Stop after the report.
