# Matrix Compiler Design

## Purpose

InterviewAssist must treat `Resources/Knowledge/Matrix.md` as the single human-maintained source of truth for verified personal evidence and hard boundaries.

`knowledge.json` is a generated runtime artifact. It must never be edited manually after the compiler migration is complete.

The compiler must be deterministic, local, standard-library-only Python, and must never use an LLM, embeddings, network access, or heuristic rewriting of personal facts.

## Data Flow

```text
Matrix.md
  -> scripts/build_knowledge.py
  -> deterministic validation
  -> Resources/Knowledge/knowledge.json
  -> KnowledgeStore startup parse
  -> in-memory deterministic retrieval
```

## Source Format

Keep the existing human-readable Matrix sections and bullets.

Add machine-readable HTML comments to factual bullets. Markdown renderers hide these comments, so the Matrix remains readable.

Example:

```markdown
- Maintained a rolling 12-month finished-goods planning and forecasting model covering 60+ finished-goods SKUs.
  <!-- ia:planning.forecast-core:evidence -->

- Forecasting model included recurring monthly Forecast Accuracy percentage tracking, comparing actual demand against forecast.
  <!-- ia:planning.forecast-core:evidence -->

- **No formal S&OP or IBP ownership.** Do not claim S&OP/IBP process ownership or design.
  <!-- ia:planning.forecast-boundaries:boundaries,boundaries.planning:boundaries -->
```

A source bullet may feed more than one runtime item:

```markdown
- Hands-on WMS operational experience in both IFS and Pronto warehouse environments.
  <!-- ia:warehouse.wms:evidence,erp.systems.core:evidence -->
```

Allowed payloads are:

- `evidence`
- `outcomes`
- `boundaries`
- `bridges`

The emitted text is the human-readable Markdown bullet text with Markdown emphasis stripped and no semantic rewriting.

## Runtime Item Metadata

The non-factual retrieval metadata belongs in one machine-readable metadata block inside `Matrix.md`.

Example:

```markdown
<!-- ia-items
{
  "schemaVersion": 1,
  "items": [
    {
      "id": "planning.forecast-core",
      "title": "Demand Forecasting and Forecast Accuracy",
      "category": "planning",
      "questionTypes": ["personalExperience", "gapBridge"],
      "topics": ["forecast", "forecast accuracy", "demand planning"],
      "aliases": ["forecasting metrics", "demand forecast"],
      "priority": 100
    }
  ]
}
-->
```

This metadata contains retrieval structure only. It must not duplicate personal evidence, achievements, authority, or boundary facts.

## Compiler Contract

`scripts/build_knowledge.py` must:

1. Read `Resources/Knowledge/Matrix.md`.
2. Parse exactly one `ia-items` metadata block.
3. Parse tagged Markdown bullets and assign them to runtime items.
4. Validate every item and tag.
5. Emit stable, pretty-printed `knowledge.json` with sorted/consistent formatting.
6. Set:
   - `schemaVersion` from the Matrix metadata block.
   - `generatedFrom` to `Matrix.md`.
7. Preserve item ordering from the metadata block.
8. Preserve bullet ordering from Matrix source order.
9. Never infer or rewrite personal facts.

## Validation Rules

Compiler execution must fail non-zero when any of the following occurs:

- duplicate runtime item IDs;
- unknown tagged item ID;
- invalid payload kind;
- duplicate identical payload within one item;
- missing required metadata field;
- invalid `QuestionType`;
- priority outside 0...100;
- a runtime item has no evidence, boundary, bridge, or outcome payload at all;
- multiple `ia-items` blocks;
- malformed tag syntax;
- malformed metadata JSON.

A separate `scripts/validate_knowledge.py` must:

1. Build to memory from `Matrix.md`.
2. Load checked-in `knowledge.json`.
3. Compare them structurally.
4. Fail when the checked-in JSON is stale.
5. Print a concise actionable diff summary.

No fuzzy matching is allowed.

## Migration Requirement

The first implementation must migrate all existing runtime records without changing verified meaning.

Current high-risk boundaries must remain represented, including:

- no SAP / Oracle / Dynamics hands-on;
- no SAP IBP/APO;
- no formal S&OP/IBP ownership;
- no claim of leading the forecast review;
- no production scheduling ownership;
- no MAPE/WAPE/Bias claim without confirmed formula;
- no formal tender/RFP/RFT leadership or contract award authority;
- no WMS administration/configuration/technical implementation ownership;
- no technical ERP migration/data-load/code-fix/DBA ownership.

Current confirmed WMS facts for IFS and Pronto must remain represented.

## Developer Workflow

After the migration:

```bash
python3 scripts/build_knowledge.py
python3 scripts/validate_knowledge.py
```

Normal fact update workflow:

1. Edit only `Matrix.md`.
2. Run the compiler.
3. Review the generated `knowledge.json` diff.
4. Run validator.
5. Run Swift tests.
6. Run Debug and Release builds.
7. Commit Matrix + generated JSON together.

Do not manually edit generated evidence/boundary arrays in `knowledge.json`.

## Tests

Add Python unit tests covering:

- metadata parsing;
- one-item tag;
- multi-item tag;
- evidence / outcomes / boundaries / bridges;
- Markdown emphasis stripping;
- duplicate ID rejection;
- unknown item rejection;
- invalid payload rejection;
- malformed block rejection;
- deterministic ordering;
- stale JSON validation failure.

Add/retain Swift regression tests proving critical retrieval paths still work after migration:

- ERP/SAP gap;
- supplier-delay scenario;
- WMS gap;
- tender/RFP gap;
- S&OP/IBP gap;
- MAPE/WAPE/Bias gap;
- behavioural serial-number defect.

## Build Integration

Do not run the compiler automatically at app runtime.

The app continues to bundle only generated `knowledge.json`.

Optionally add a developer-only shell helper:

```bash
scripts/update_knowledge.sh
```

which runs build + validation.

Do not add network dependencies, package dependencies, vector databases, embeddings, or LLM generation.

## Protected Runtime Areas

This compiler work must not modify:

- AudioCaptureManager
- MicCaptureManager
- RealtimeClient audio/transcription behavior
- VAD settings
- PromptBuilder behavior
- OverlayWindow screen-capture exclusion
- signing behavior
- manual Option+Space fallback

The compiler is an offline developer workflow only.
