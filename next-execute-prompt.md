# Next Execute Prompt — Interview Pack Phase 6B.1: Strict Two-Section Contract Closure

Baseline: latest clean origin/main.

Phase 6B implementation is at 47194d27c8b1811607bf86d21994c398183dab9b.

Independent audit result:
- retired legacy FINAL imports rejected clearly: PASS
- Technical Quick Answers migration removed: PASS
- persisted legacy packs skipped non-destructively: PASS
- missing-sourceFormat normative Pack recovery: PASS
- Ready — Legacy Format removed: PASS
- Active Pack preservation on failed legacy import: PASS
- legacy-success test suite removed: PASS
- live Pack retrieval/runtime behavior unchanged: PASS
- final Phase 6B acceptance is HOLD for two small contract/documentation gaps.

Work directly on main. Do not create a branch.

## 1. Enforce the normative two-section structure

The normative authoring authority says searchable prepared answers live inside exactly two answer sections:
  ## Questions
  ## Broad Questions

Current parser only errors when both parsed arrays are empty. Therefore a structurally valid Pack containing only Questions, or only Broad Questions, can still import successfully.

Required behavior:
- Track presence of the two required level-2 section headings separately from whether they contain blocks.
- A successful import must contain both ## Questions and ## Broad Questions headings.
- If either heading is missing, fail import with a clear fatal diagnostic.
- Suggested diagnostic name: missingRequiredSection.
- Suggested messages:
  Interview pack is missing the required ## Questions section.
  Interview pack is missing the required ## Broad Questions section.
- Do not require either section to contain at least one block solely because the heading exists.
- Preserve the existing rule that a Pack with no Q/B blocks at all is invalid.
- Do not change Q/B IDs, wording ownership, follow-up validation, STAR behavior, thresholds, or runtime retrieval.

Required tests:
1. normative Pack with both required headings parses;
2. valid Q-only Pack with no Broad Questions fails;
3. valid B-only Pack with no Questions fails;
4. both headings present but no Q/B blocks still fails under the existing no-content rule;
5. failed missing-section import persists nothing;
6. failed missing-section replacement leaves the existing Pack unchanged.

Keep diagnostics deterministic and avoid unnecessary cascades.

## 2. Remove the remaining contradictory design-authority sentence

Current docs/INTERVIEW_PACK_DESIGN.md still says under Parser requirements:
  Parser may keep compatibility with the old FINAL format during migration, but all newly generated packs must use the new template.

That contradicts the completed Phase 6B runtime and the same document's Phase-6 statement.

Replace it with current authority, for example:
  The pre-two-section FINAL format is retired. Recognisable legacy syntax is rejected with a fatal unsupportedLegacyFormat diagnostic; it is never imported or migrated at runtime.

Also make the parser requirements explicitly state that both required section headings must be present.
Do not rewrite historical validation documents.

## 3. Close the UI test-coverage gap

Production UI text is already correct:
  Replies will use global verified Matrix fallback.

The Phase 6B prompt asked for regression coverage of that no-Pack helper wording, but there is no direct test locking it.

Add a lightweight non-brittle test. Preferred approach:
- expose the exact helper string as a small static semantic constant/property on ActiveInterviewSummary or the ViewModel;
- render/use that same constant in ActiveInterviewView;
- assert it contains global verified Matrix and does not contain legacy runtime.

Do not add SwiftUI snapshot/pixel tests.

## 4. Preserve accepted Phase 6B behavior

Do not change:
- unsupportedLegacyFormat behavior;
- decode-only InterviewPackSourceFormat.legacy tombstone;
- persisted legacy skip-on-load;
- non-destructive legacy directory retention;
- missing-sourceFormat recovery for valid two-section packs;
- Active Pack preservation on failed import;
- Questions -> Broad Questions -> PACK_MISS;
- follow-up ownership;
- Pack retriever scores/thresholds;
- Primary-evidence STAR exact linking;
- Matrix fallback;
- AI Reference;
- PromptBuilder;
- History;
- Reference subsystem;
- Phone mode;
- audio/VAD/Realtime.

Do not start unrelated work.

## 5. Tests and gates

Before editing:
  git checkout main
  git pull --ff-only origin main
  git status --short
  git rev-parse HEAD

Run focused suites:
- InterviewPackParserTests
- InterviewPackStoreTests
- ActiveInterviewViewModelTests
- InterviewPackRetrieverTests
- InterviewPackAnswerPathTests
- InterviewPackCoordinatorTests

Required: 0 failures.

Then full Debug from StealthApp:
  xcodegen generate
  rm -rf /tmp/InterviewAssist-phase6b1-tests /tmp/InterviewAssist-phase6b1-tests.xcresult
  xcodebuild -project Stealth.xcodeproj -scheme Stealth -destination 'platform=macOS' -configuration Debug -derivedDataPath /tmp/InterviewAssist-phase6b1-tests -resultBundlePath /tmp/InterviewAssist-phase6b1-tests.xcresult CODE_SIGNING_ALLOWED=NO test

Required: exit 0, 0 failures.

Release:
  rm -rf /tmp/InterviewAssist-phase6b1-release
  xcodebuild -project Stealth.xcodeproj -scheme Stealth -configuration Release -derivedDataPath /tmp/InterviewAssist-phase6b1-release CODE_SIGNING_ALLOWED=NO build

Required: exit 0.

Then:
  git diff --check
  git status --short

Do not stage build artifacts, xcresult files, personal interview Markdown, user InterviewPacks, History, or unrelated files.

## 6. Residue verification

Run:
  grep -n "may keep compatibility with the old FINAL format" docs/INTERVIEW_PACK_DESIGN.md
  grep -R "Ready — Legacy Format" README.md docs/README.md docs/ARCHITECTURE.md docs/INTERVIEW_PACK_DESIGN.md StealthApp/Sources StealthApp/Tests

Expected: no current-authority/live occurrence.
A decode-only .legacy enum tombstone remains allowed.

## 7. Commit and push

Work directly on main. Do not create a branch.
Suggested commit: Close strict two-section Pack contract
Push origin/main.
Stop after Phase 6B.1.

## 8. Final report

Report:
1. starting/final SHA;
2. changed files;
3. missing-section diagnostic design;
4. Q-only rejection result;
5. B-only rejection result;
6. both-headings/no-content result;
7. failed import/replace persistence results;
8. design-authority sentence correction;
9. no-Pack helper-text regression result;
10. focused test count/result;
11. full Debug total/failures;
12. Release result;
13. git diff --check;
14. confirmation decode-only legacy tombstone remains unchanged;
15. confirmation no live runtime/retrieval behavior changed;
16. confirmation no branch;
17. confirmation no personal interview Markdown committed.

Stop after the report.