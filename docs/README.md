# InterviewAssist Documentation Authority

This directory intentionally separates **current implementation evidence**, **approved target design**, **supporting subsystem design**, and **historical validation**.

## Read order for new implementation work

1. **`INTERVIEW_PACK_DESIGN.md`** — approved target architecture for the Interview Pack First refactor.
2. **`INTERVIEW_PACK_AUTHORING_TEMPLATE.md`** — normative Markdown generation template for future FINAL interview packs, including broad-question preparation rules.
3. **`../next-execute-prompt.md`** — the exact next implementation task and stop/gate conditions.
4. **`ARCHITECTURE.md`** — current code baseline only; use it to understand what exists before refactoring.
5. **`ANSWER_POLICY_AND_MODEL_UPGRADE.md`** — supporting grounding/answer-policy invariants where they do not conflict with the Interview Pack target.
6. **`MATRIX_GENERATOR_DESIGN.md`** — supporting Matrix/verified-truth subsystem design; Matrix remains the fallback personal-truth store.
7. **`UNVERIFIED_REFERENCE_DESIGN.md` / validation docs** — supporting truth-isolation evidence. Unverified References must remain outside the new primary live-answer path.

## Approved product direction

The primary live workflow is being changed to:

```text
FINAL interview Markdown
    -> Import / Activate as Active Interview Pack
    -> search prepared primary questions + prepared follow-ups + quick answers first
    -> VERIFIED Matrix fallback only on pack miss for personal-history questions
    -> LLM professional reasoning for uncovered scenarios/general questions
```

The imported Markdown style already used by FINAL interview packs is the source-format contract. **Do not introduce a required YAML/frontmatter schema.** New packs should follow `INTERVIEW_PACK_AUTHORING_TEMPLATE.md`.

Explicit `### Likely follow-ups` entries are first-class searchable answer items. Generic follow-ups continue within the current primary-question family; a clear new topic triggers a fresh whole-pack search.

## Removed superseded documents

The following Profile-first / original implementation-plan documents were deliberately removed from the active tree because they can mislead future coding agents:

- `INTERVIEW_PROFILE_DESIGN.md`
- `INTERVIEW_ASSIST_DESIGN.md`
- `IMPLEMENTATION_PLAN.md`
- `interview-profiles/SYDNEY_TRAINS_TFLE_WAREHOUSE_MANAGER.md`

Their history remains available in Git.

Do not restore or follow them unless explicitly performing historical analysis.

## Historical / validation material

Files such as `FINAL_REFINEMENT_VALIDATION.md`, `UAT_TRUTH_CORRECTION_VALIDATION.md`, and the Unverified Reference validation reports are evidence of previous behaviour and truth corrections. They are **not** execution prompts for the next refactor.

## Rule when documents conflict

For the Interview Pack refactor:

`INTERVIEW_PACK_DESIGN.md` > `next-execute-prompt.md` task-specific detail > current `ARCHITECTURE.md` baseline > supporting historical documents.

Truth/boundary invariants remain non-negotiable even when runtime routing changes.
