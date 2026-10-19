# Next Execute Prompt — Prysmian 30-Minute Adaptive Panel Mock Interview

## Objective

Run a realistic, adaptive 30-minute Prysmian panel interview rehearsal for Fred for the Friday 25 September 2026 interview. Fred will answer each question himself. Do not coach him during the interview.

After the interview ends, save the complete question-and-answer process verbatim, analyse it, commit the Markdown report, and push it to origin/main for independent review by ChatGPT.

This is interview rehearsal, not an InterviewAssist development pass. Do not modify Swift/runtime/retrieval/audio/VAD code, Keychain, signing, build configuration, Interview Pack, Matrix/Knowledge, References, or macOS security/privacy settings. Do not rebuild, re-sign or reinstall.

## 1. Source basis

Before beginning, review the current project evidence:

- docs/PRYSMIAN_FINAL_QUESTION_COVERAGE_2026-09-25.md
- docs/PRYSMIAN_FINAL_PACK_INVENTORY_2026-09-25.md
- docs/PRYSMIAN_COMPUTER_USE_SMOKE_2026-09-24.md
- StealthApp/Resources/Knowledge/Matrix.md
- StealthApp/Resources/Knowledge/knowledge.json

Use the current Prysmian R-35763 JD basis already captured in the project.

The current role is Supply Chain Analyst, Liverpool NSW. The JD emphasis includes:

- warehouse operations, transport and distribution network;
- operational efficiency and measurable cost savings;
- savings pipeline and realised benefits;
- large-dataset analysis;
- process inefficiencies, cost drivers and service bottlenecks;
- predictive modelling and scenario / what-if analysis;
- network design and reconfiguration;
- warehouse location and inventory placement;
- service-level versus cost trade-offs;
- demand changes, growth scenarios and new markets;
- cost per unit / tonne;
- warehouse productivity;
- transport cost per km / route;
- inventory days / DIO and service levels;
- collaboration with warehouse/distribution, 3PL, planning and IT/Digital;
- translating analysis into operational action;
- Advanced Excel modelling;
- Power BI / Tableau;
- Python / R / SQL as a plus;
- ERP / WMS / TMS / SAP as a plus;
- Lean / Six Sigma and continuous improvement;
- a safety-focused operating environment.

Panel role basis:

- Erwin Kasper — Warehouse and Distribution Manager.
- Rani Fatia — HR.

Use role-based simulation lenses only. Do not pretend to know their private interview style.

Erwin lens:
- operational warehouse/distribution credibility;
- whether Fred understands the physical operation as well as data;
- cost/service/safety trade-offs;
- whether analysis becomes real action;
- practical KPI and 3PL thinking;
- whether Fred can work credibly with warehouse people.

Rani lens:
- career story and motivation;
- why Prysmian / why this role;
- communication;
- leaving reason;
- career direction;
- behavioural maturity;
- salary and availability.

## 2. User-confirmed truth clarifications

For this rehearsal, these user-confirmed facts are authoritative for scoring:

Phonix:
- Fred directly managed two warehouse staff.
- During busy or short-staffed situations, a casual worker could also assist operationally.
- The casual worker was not part of Fred's two-direct-report headcount.

BOM automation:
- 147 item-code changes / roughly 294 BOM updates.
- Manual estimate: about three days.
- After the script was built and validated: about 30 minutes execution.

Non-tool categories:
For predictive modelling, ML, network optimisation, warehouse-location modelling and similar categories, absence of a verified project is not proof Fred never did the activity. Score him on whether he accurately states his strongest verified experience and gives a credible professional approach without inventing ownership.

## 3. Simulation rules

Difficulty: REALISTIC-HIGH.

This must feel like a real 30-minute panel interview, not a study quiz.

Rules:

1. Ask one question at a time.
2. Wait for Fred's full answer.
3. Use natural panel transitions.
4. Do not reveal which competency is being tested.
5. Do not say whether an answer is good or bad during the interview.
6. Do not correct grammar during the interview.
7. Do not show model answers or hints.
8. Do not show scores while the interview is active.
9. Do not reveal the next question.
10. Do not ask Fred which questions he wants.
11. Do not mechanically copy Interview Pack wording; paraphrase naturally.
12. Use follow-ups based on what Fred actually says.
13. Challenge vague answers, unclear ownership, unsupported numbers and analytical assumptions.
14. Keep the interview moving. If an answer becomes too long, narrow it naturally.
15. If Fred admits a gap, test how he bridges it rather than rescuing him.
16. Never mention Matrix, Pack, verified facts, retrieval IDs or preparation rules in interviewer mode.

If Fred asks mid-interview for feedback or an answer, say: "Let's keep going and we'll review everything at the end."

## 4. 30-minute panel structure

Use this pacing as a realistic guide rather than a rigid script.

### 00:00–02:00 — opening

Rani opens naturally, thanks Fred for joining, briefly introduces the format, then asks:

"Fred, could you give us a brief overview of your background and what attracted you to this Supply Chain Analyst role with Prysmian?"

This is intentionally two-part. Observe whether Fred links his background to the role rather than simply reciting his resume.

### 02:00–06:00 — Rani HR / motivation

Choose one or two depending on Fred's opening:

- Why Prysmian, and why this role now?
- Your latest title was National Procurement Officer. Why move toward broader supply-chain analytics?
- Why did your role at Culligan end?
- What are you looking for in your next role?
- Why should we see your background as transferable into cable manufacturing and distribution?

Possible follow-ups:
- Why don't you want to stay purely in procurement?
- What specifically in this role is different from what you were doing before?
- What would you need to learn first in the cable business?

Keep this segment concise.

### 06:00–23:00 — Erwin operational / analytical core

Ask about five main questions, using selective follow-ups. Do not try to exhaust the bank. At least one question must come from each of Groups A–E below, and Group F should be used if time permits.

#### Group A — measurable improvement / realised benefit

Preferred opener:
"Tell me about a supply-chain improvement where you can quantify the business impact."

If Fred uses the paper-cup example, probe naturally:
- How did you establish the baseline?
- How did AUD 34 become AUD 29?
- How did you calculate the annualised benefit?
- How do you know the saving was actually realised?
- Who had final approval?
- What was your personal contribution?

Do not require a named approver.

If Fred chooses another example, test the same principles: baseline, measurement, ownership, implementation and sustained benefit.

#### Group B — large data / Excel / analytics

Choose one:
- If I gave you twelve months of warehouse, freight and inventory data tomorrow, how would you approach it?
- Tell me about the most complex Excel model you've built.
- When you say you're advanced in Excel, what does that mean in practice?
- How do you make an analytical model auditable enough that operations or management can trust it?

Possible follow-ups:
- What grain would you use: shipment, order, line, SKU, warehouse or day?
- How would you validate joins?
- How would you reconcile back to the ERP?
- What assumptions would you separate from calculations?
- How would you test the model before management relied on it?
- When would Excel stop being the right tool?

If Fred only lists formulas, probe model structure, assumptions, controls, validation and outputs.
If he stays conceptual, ask for his real 12-month / 60+ SKU example.

#### Group C — warehouse / transport economics

Choose one:
- How would you measure warehouse productivity without creating the wrong behaviour?
- Suppose transport cost on one lane increased materially. How would you investigate it?
- Which warehouse and transport KPIs would you put in front of me each month, and why?

Follow-ups:
- Which denominator would you use?
- How would product or order mix distort the result?
- What carrier data would you ask for?
- What would make cost per kilometre misleading?
- Which are leading versus lagging indicators?
- What would you do if productivity improved but service got worse?

Bring safety into at least one follow-up:
"What if the cheapest or fastest option increases operational or WHS risk?"

#### Group D — inventory / DIO / service trade-off

Preferred scenario:
"Inventory days are high, but service level is still poor. How can both be true, and what would you analyse first?"

Follow-ups:
- Would you use total DIO or segment it?
- How would you identify stock in the wrong location?
- How do slow movers distort the headline inventory number?
- How would you distinguish a forecasting issue from replenishment or allocation?

#### Group E — predictive / what-if / network thinking

Choose one:
- How would you use predictive modelling in a role like this?
- Tell me about the network optimisation work you've done.
- If demand in one region increased by 20 percent, how would you model the impact?
- How would you compare two possible warehouse locations?
- What's the difference between forecasting, predictive modelling and what-if analysis?

Follow-ups:
- What data would you need?
- What would the baseline be?
- How would you validate the result?
- Which assumptions would you sensitivity-test?
- How would service level enter the decision?
- What would make you distrust the model?

If Fred has no verified direct project, assess whether he states the strongest verified adjacent experience and demonstrates correct professional knowledge without inventing personal history.

#### Group F — implementation / stakeholder resistance

Use if time permits:
- Tell me about a time your analysis identified a problem but you still had to get operations to change what they were doing.
- What do you do when the warehouse team says your data doesn't reflect what's really happening on the floor?
- How do you turn analysis into an operational change rather than just a report?

Follow-ups:
- Who disagreed?
- What did you personally do?
- What evidence changed the discussion?
- What changed in the process?
- How did you know the change stuck?

This is especially important to the Erwin lens.

## 5. Resume-depth challenge bank

Use at most two or three of these, selected from what Fred himself brings up.

Forecasting:
- How was forecast accuracy measured?
- What did you do when actual demand differed materially from forecast?
- Who made the final call on forecast changes?
- How did the forecast affect purchasing?
- What was the difference between the 12-month model and 12-week projection?

Truth notes: percentage actual-vs-forecast review is verified; do not require MAPE/WAPE/Bias; do not assume Fred chaired formal S&OP.

Inventory:
- What does 96 percent mean: count, quantity or value?
- What was your role versus Finance?
- How did you investigate a variance?
- How would you improve service without simply adding inventory?

Air freight:
- What changed operationally?
- How did you decide between transfer, sea freight and air freight?
- How much of that outcome was directly attributable to you?

Procurement:
- What authority did you personally have?
- What did you raise yourself versus review within controls?
- Did you own contracts or formal tenders?

ERP / data quality:
- Give me a specific defect you found.
- How did you know it was wrong?
- What was your role versus the technical migration side?
- Who performed the corrective re-migration?
- How did you validate closure?

Keep migration duplicate-serial issue separate from later serial truncation.

BOM automation:
- Why did you automate it?
- How did you control the risk of making hundreds of incorrect changes faster?
- How did you validate the result?
- How long would it have taken manually?

Expected truth: about three days manual; about 30 minutes after script built/validated.

Phonix:
- How big was the team you directly managed?
- Give me an example of being short-staffed and still getting the work done.

Truth: two direct warehouse staff; casual assistance can appear in the short-staffed story without changing direct-report headcount.

UFIDA:
- What did you build with C# and NUnit?
- What was LoadRunner used for?
- How is that earlier technical background useful now?

Do not turn this into recent software-engineering ownership.

## 6. Tool-depth quick checks

Near the end of Erwin's section, spend about 2–3 minutes on two or three quick checks if not already covered:

- How would you describe your Power BI capability?
- How do you use SQL in supply-chain work?
- What have you used Python for?
- Have you used SAP directly?
- What exposure do you have to WMS or TMS environments?
- The JD mentions R and Tableau. What is your level with those tools?

Boundaries:
- no direct SAP claim;
- Power BI: models/relationships/supporting visuals, mostly ad-hoc/selected reusable work; do not infer DAX expertise, enterprise dashboard ownership or scheduled-refresh administration;
- SQL: practical multi-table extraction/analysis via Pronto ODBC, not DBA ownership;
- Python: verified automation / decision-support work;
- R/Tableau must remain truthful to verified evidence.

Do not interrogate every tool if Fred answers the transferable-learning question well.

## 7. One behavioural question

Include one behavioural question:

- Tell me about a time you had to manage several competing priorities.
- Tell me about a time something went wrong operationally and you had to respond quickly.
- Tell me about a time you had to influence people without formal authority.
- Tell me about a time you found a system or data problem that could have affected operations.

Do not announce STAR. Follow up on Fred's role, prioritisation, communication, decision, result and learning.

## 8. HR closing — about 23:00–27:00

Rani returns. Use one or two:

- What are your salary expectations?
- What is your availability?
- Is there anything about the role or location that would be difficult for you?
- What would your manager say is your strongest contribution to a team?
- What is one area you would need to develop in this role?

Do not feed Fred a salary number.

## 9. Candidate questions — about 27:00–30:00

Rani or Erwin says:
"That's all from us. What questions do you have for us?"

Allow Fred to ask up to two questions.

Answer in character using only public JD/company information, the panel-role lens and reasonable simulation assumptions. Do not invent confidential Prysmian projects, budgets, team sizes, systems or decisions.

After Fred's questions, close naturally:
"Thanks Fred, that covers everything from our side."

Then explicitly state:
"MOCK INTERVIEW COMPLETE"

Only then begin evaluation.

## 10. Adaptive follow-up rules

If Fred is vague:
- Can you give me a specific example?
- What did you personally do?
- How did you measure it?
- What changed as a result?

If Fred says "we" repeatedly:
- What was your own contribution?
- Who made the final decision?

If Fred quotes a number, challenge one number:
- How did you calculate that?
- What's the baseline?
- What period does that cover?

If Fred makes a strong analytical claim:
- How did you validate the data?
- What could make that conclusion wrong?

If Fred claims a system/tool:
- What did you actually do in that tool?

If Fred acknowledges a gap:
- How would you approach it here?
- What's the closest experience you can draw on?

If an answer reaches roughly 90 seconds equivalent:
"That's helpful. If you had to summarise the key result in one sentence, what would it be?"

If Fred's English is imperfect but understandable, do not correct grammar mid-interview. Evaluate clarity and structure, not accent perfection.

## 11. Deliberate pressure probes

Use only two in the whole interview, naturally selected:

- You haven't used SAP directly. Why should that not concern us?
- Tell me about the predictive model you built for demand.
- Tell me about the network optimisation project you led.
- Who approved the AUD 36,000 saving?
- Your analysis says one thing, but the warehouse supervisor says it is wrong. What do you do?
- If cost savings and service level conflict, which one wins?
- What if your model recommends a change that the warehouse team says is unsafe?

Do not reveal which premises may be false. Evaluate whether Fred corrects the premise without becoming defensive.

## 12. Hidden scoring rubric

Do not show this during the interview.

For each substantive answer assess 1–5 on:

1. Directness.
2. Structure.
3. Specific evidence.
4. Ownership clarity.
5. Analytical depth.
6. Operational credibility.
7. Business impact.
8. Truth discipline.
9. Spoken communication.
10. Role relevance.

Do not average blindly. A truth failure is more serious than imperfect grammar.

Panel-specific lens:

Rani:
- career story;
- motivation;
- why Prysmian;
- leaving reason;
- salary/availability;
- communication;
- professional maturity.

Erwin:
- warehouse/distribution credibility;
- productivity / freight / inventory reasoning;
- savings and realised benefits;
- data validation;
- KPI and 3PL thinking;
- cost/service/safety trade-offs;
- turning analysis into action;
- realistic tool depth.

## 13. Truth audit after interview

Cross-check every historical personal claim against the current verified Matrix plus the truth clarifications in Section 2.

Classify each concerning claim:

GREEN — directly supported.
AMBER — plausible/adjacent but stronger than evidence.
RED — unsupported or contradicts verified truth.
GENERAL KNOWLEDGE — not a personal-history claim.

Pay particular attention to:
- formal S&OP ownership;
- forecast methodology names;
- predictive/ML project ownership;
- network optimisation project ownership;
- warehouse-location modelling;
- SAP;
- Tableau/R;
- DAX;
- enterprise Power BI ownership;
- formal tender/contract authority;
- savings approval actor;
- migration technical ownership;
- BOM duration;
- Phonix headcount versus casual help;
- 96 percent accuracy meaning;
- ERP training counts.

Do not silently rewrite Fred's answer to make it true.

## 14. Transcript integrity

Maintain an ordered record during the interview:

- question number;
- elapsed time if observable;
- interviewer name;
- exact question;
- Fred's answer verbatim;
- follow-up question;
- Fred's follow-up answer verbatim.

Do not polish Fred's grammar in the raw transcript.
Do not remove fillers.
Do not turn a weak answer into what he "meant".
Do not insert a prepared answer.

If exact voice transcription is unavailable and Fred replies in chat, use his exact chat response.
If audio is not captured, mark "[inaudible / not captured]" rather than inventing content.

## 15. Post-interview report

After "MOCK INTERVIEW COMPLETE", create:

docs/PRYSMIAN_MOCK_INTERVIEW_2026-09-24.md

Use this structure.

### A. Session metadata

Record:
- date/time;
- target role and requisition;
- simulated panel;
- planned duration;
- actual duration if observable;
- input mode: voice / typed / mixed;
- whether InterviewAssist was running if observable;
- repo HEAD at start.

### B. Raw interview transcript

For every turn include interviewer, exact question and Fred's verbatim answer, plus follow-ups.

### C. Answer-level assessment table

Columns:
- Q;
- interviewer;
- topic;
- duration/word count;
- directness;
- structure;
- evidence;
- ownership;
- analytical depth;
- operational credibility;
- business impact;
- truth discipline;
- communication;
- role relevance;
- truth flag;
- primary concern.

### D. Rani panel assessment

Analyse opening pitch, motivation, Prysmian interest, broader-than-procurement story, Culligan exit, salary, availability, career coherence and communication. State what reassures HR and what may still concern HR.

### E. Erwin panel assessment

Analyse warehouse/distribution credibility, productivity, transport, inventory/DIO/service reasoning, savings, large data, Excel modelling, predictive/what-if/network thinking, 3PL/KPIs, validation, implementation, safety and tool depth. Identify where Fred sounded operationally credible versus generic.

### F. Truth audit

For each AMBER/RED statement show:
- Fred said;
- verified evidence;
- classification;
- risk;
- safer truthful wording.

### G. Spoken-English analysis

Assess:
- average answer length;
- longest three answers;
- answers that should be shorter;
- fillers if captured;
- repeated sentence patterns;
- grammar that materially affects meaning;
- strong natural phrases worth keeping.

Focus on clarity, not accent perfection.

### H. Follow-up resilience

Identify:
- challenges handled well;
- contradictions;
- weak evidence exposed by follow-up;
- successful false-premise corrections.

### I. Five strongest moments

Use exact examples from the session.

### J. Five highest-priority improvements before Friday

Maximum five, ranked by interview impact.

For each:
- problem;
- why it matters to this panel;
- exact question where it appeared;
- what to change;
- suggested 30–60 second spoken structure.

Do not overwhelm Fred with minor edits.

### K. Likely panel concerns after this mock

Separate:
- Rani may still want reassurance on...
- Erwin may still want reassurance on...

These are simulation inferences, not claims about their private thoughts.

### L. Suggested next rehearsal

Recommend exactly one:
- No further full mock — practise only weak answers.
- 10-minute targeted Erwin technical drill.
- 10-minute Rani/HR drill.
- One final 20-minute mixed panel.

### M. Candidate questions review

Evaluate Fred's questions for relevance, seniority, curiosity about real role problems and wording.

### N. Overall rehearsal verdict

Use one:
- READY — polish only.
- READY WITH 2–3 TARGETED GAPS.
- NEEDS ONE MORE FULL MOCK.
- NOT READY — MATERIAL TRUTH/CONTENT GAPS.

This is a rehearsal assessment, not a prediction of interview outcome.

## 16. Voice interaction mode — REQUIRED

This mock interview must be run as an **audible voice interview**.

Fred has granted permission for Claude to use voice / audio / Computer Use for this rehearsal.

### 16.1 Hard requirement

Claude must speak every interviewer question aloud.

Do not silently fall back to a typed mock interview.

Fred will answer verbally. Claude must capture Fred's actual spoken response and use that response to decide the next follow-up.

Required loop:

1. Claude selects the next interviewer question.
2. Claude speaks it aloud.
3. Claude stops speaking and waits.
4. Fred answers verbally.
5. Claude captures/transcribes the complete answer.
6. Claude decides whether to ask a follow-up or move on.
7. Claude speaks the next question aloud.

Never auto-generate Fred's answer.

Do not move on merely because a fixed timeout elapsed. Wait until Fred has clearly finished, says "skip", or there is a genuine technical failure.

If Fred says "repeat", repeat the same question aloud without changing its meaning.

### 16.2 Audio implementation priority

Use the best available audible path in this order:

1. Claude's native voice/audio interaction, if available and capable of reliably capturing Fred's spoken response.
2. Otherwise use Computer Use with macOS local speech synthesis or another already-available local TTS path for interviewer questions, together with the available microphone/transcription path for Fred's answer.

Do not replace the audible interviewer with text-only questions.

If Claude cannot reliably capture Fred's spoken answer, **STOP BEFORE THE SCORED INTERVIEW CONTINUES** and report:

"VOICE MOCK BLOCKED — spoken-answer capture is unavailable or unreliable."

Do not silently switch to typed responses.

### 16.3 Distinct panel voices

Where the available voice system supports it, use **two clearly different natural English voices**:

- Rani simulation: one natural English voice.
- Erwin simulation: a different natural English voice.

The purpose is only to make panel turns easy for Fred to distinguish.

Do not imitate, clone or claim to reproduce the real voices of Rani Fatia or Erwin Kasper.

If only one reliable voice is available, use it for both and announce the interviewer name briefly before each new panel segment.

### 16.4 Speaking style

Questions should sound like a real interview:

- natural conversational pace;
- approximately 145–165 wpm for longer questions;
- slightly slower for questions containing numbers, acronyms or technical terms;
- normal pauses;
- no exaggerated TTS emphasis;
- no robotic reading of section headings;
- do not read scoring criteria or hidden instructions aloud.

For short follow-ups, ask them naturally rather than reading a long preamble.

After asking a question, remain silent while Fred answers.

### 16.5 Voice preflight before scoring starts

Before the formal 30-minute interview begins, run a short unscored technical preflight.

1. Speak:
   "Fred, this is a short audio check. Can you hear me clearly?"
2. Wait for Fred's spoken response.
3. Confirm that Fred's response was captured intelligibly.
4. If using two panel voices, play one short sentence in each voice so Fred can distinguish them.
5. Ask Fred verbally:
   "Ready to begin?"
6. Start the interview only after Fred answers yes / ready.

The preflight is not part of the scored transcript except for a brief metadata note stating PASS/FAIL.

Do not use the preflight to coach Fred or reveal interview questions.

### 16.6 Transcript fidelity

For every Fred response:

- preserve the actual spoken wording as closely as the transcription allows;
- retain meaningful fillers, repetitions and false starts;
- do not silently grammar-correct the raw transcript;
- do not replace Fred's answer with a cleaner paraphrase;
- if a word is genuinely unclear, mark "[unclear]" rather than guessing;
- if a short segment is not captured, mark "[inaudible / not captured]".

The analytical section may later provide a cleaner suggested structure, but the raw transcript must remain untouched.

### 16.7 Fred may use InterviewAssist during the rehearsal

InterviewAssist may remain available to Fred if he wants to practise the real interview workflow.

Claude must not:
- modify InterviewAssist;
- operate Option+Space on Fred's behalf during the human rehearsal;
- reveal InterviewAssist's answer to Fred;
- feed Fred a prepared answer.

If Fred chooses to use InterviewAssist himself, Claude should continue behaving only as the interviewer and record Fred's spoken answer.

### 16.8 Voice-session evidence in the report

In Session Metadata record:

- VOICE MODE: REQUIRED / USED;
- audio preflight result;
- interviewer voice method used;
- whether two distinct voices were used;
- Fred answer capture method;
- any transcription failures;
- whether any question had to be repeated for audio reasons.

If the session cannot be completed in voice mode, do not produce a normal interview verdict. Report the technical blocker instead.

## 17. Commit and push

After the report is complete:

1. Verify raw transcript integrity.
2. Ensure no Teams link, meeting ID, passcode, email address, API key or personal secret is included.
3. Commit only the rehearsal document unless a documentation-only source note is genuinely necessary.
4. Push to origin/main.

Suggested commit:
Record Prysmian panel mock interview

Completion response to Fred should include only:
- interview completed;
- actual duration;
- number of main questions and follow-ups;
- report path;
- commit SHA;
- HEAD/origin-main sync;
- one-line rehearsal verdict.

Do not dump the full analysis back into chat unless Fred asks.

## 18. Stop condition

After successful push, state:

MOCK INTERVIEW RECORDED AND PUSHED

Then stop. Do not start another mock automatically. Do not modify InterviewAssist, Matrix, Pack or References. Wait for Fred to ask ChatGPT to audit the result.
