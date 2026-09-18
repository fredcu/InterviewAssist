# InterviewAssist Knowledge Base

This directory contains the interview knowledge assets for InterviewAssist:

- `Matrix.md`: The human-editable, authoritative Markdown source of truth containing verified personal facts, projects, systems, metrics, and hard boundary constraints for Fred Cao.
- `knowledge.json`: The compiled structured JSON representation loaded at application startup by `KnowledgeStore`. It is strictly derived from `Matrix.md`.

## Maintenance Rules
1. Never invent personal facts or strengthen ownership claims in `knowledge.json`.
2. Any new evidence or boundary must first be added to `Matrix.md` and then reflected in `knowledge.json`.
3. Keep IDs stable as diagnostics and unit tests depend on them.
