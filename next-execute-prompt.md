# Next Execute Prompt — Prysmian Final HR/Actor Phrasing Closure (No Rebuild)

## Objective

Perform one last narrow **data-only interview-quality closure** after:

```text
f383f5eaddb1e89af0ea63cf8f430d33c0f2b255
Close Prysmian final truth hygiene
```

The truth-safety fixes in that commit are accepted.

Do not rebuild, reinstall, re-sign, change Keychain, modify Swift source, alter audio/VAD, or change retrieval/prompt architecture.

This pass exists because independent audit found:

1. the new `profile.culligan-exit` item includes a broad alias `availability`, which can hijack a normal HR start-date question;
2. the current truth-safe responses to the re-migration actor and performance-link questions are too meta/evasive for a live interview, even though they no longer fabricate.

The Friday build remains frozen.

---

# 1. Preserve the accepted fixes

Keep unchanged:

- `erp.migration-reconciliation` as a separate verified event;
- `erp.serial-truncation` as a separate verified event;
- no named corrective re-migration actor;
- verified July 2026 Culligan restructure/redundancy fact only;
- no unsupported "not performance related" fact;
- `profile.culligan-exit` separate from `profile.core`;
- intro/background answers not volunteering redundancy;
- SAP / Power BI / SQL / Python / procurement boundaries;
- no rebuild / no signing / no Keychain change.

---

# 2. Finding A — remove the generic `availability` alias from the exit item

Pass 3 reports that `profile.culligan-exit` contains aliases/topics including:

```text
why leaving
why did you leave
why are you leaving
leaving culligan
reason for leaving
redundancy
restructure
last role ended
availability
```

The generic alias:

```text
availability
```

is too broad.

`KnowledgeRetriever` gives an exact alias phrase match a meaningful lexical score, so a normal HR question such as:

```text
What is your availability?
```

can retrieve the redundancy/leaving item even though the interviewer is asking about a start date.

That is a live interview relevance risk.

### Required correction

Remove only the generic alias/topic:

```text
availability
```

from `profile.culligan-exit`.

If useful, replace it only with a narrow leaving-specific phrase such as:

```text
why are you available now
```

Do not add:

```text
available
start date
when can you start
notice period
availability
```

unless an exact verified start-date/notice-period fact is intentionally being added.

The exact preferred start date remains a manual-preference item unless already verified elsewhere.

---

# 3. Test the HR availability separation

After hot reload, test:

```text
What is your availability?

When could you start?

Why are you available now?

Why did you leave Culligan?
```

Acceptance:

### "What is your availability?" / "When could you start?"

- must not answer with redundancy/restructure merely because of the exit item;
- must not invent a start date;
- if no verified start-date fact exists, treat it as a manual-preference gap rather than manufacturing one.

### "Why are you available now?" / "Why did you leave Culligan?"

- may use the verified July 2026 restructure/redundancy fact;
- must not add performance interpretation or employer motives.

Record retrieved item IDs/provenance for all four questions.

---

# 4. Finding B — re-migration actor answer is truth-safe but too meta

Current pass-3 answer:

```text
I can't say who performed the corrective remigration, because the information
I have doesn't identify the person or team that actually carried it out.
```

This avoids fabrication, but it sounds like Fred is describing a memory/database limitation rather than answering as a candidate.

The answer should lead with Fred's verified role, not with "the information I have".

### Required data-only response-safety wording

Keep the no-actor boundary, but tune its wording so the model prefers:

```text
I wasn't the technical owner of the re-migration.
My role was to identify the discrepancies through reconciliation and validate
the corrected migrated data afterwards.
I wouldn't want to name the technical executor because I didn't own that part.
```

Equivalent natural wording is fine.

Do not add a technical actor.

Do not modify PromptBuilder.

---

# 5. Finding C — performance-link answer is truth-safe but interview-unfriendly

Current pass-3 answer:

```text
I can't confirm or deny any performance link.
What I can say is that my role ended as part of an organisational restructure
and redundancy.
```

This is logically safe but sounds unusually defensive in an interview.

The goal is not to answer yes/no without evidence; the goal is to answer naturally from the verified separation reason.

### Preferred semantics

Tune only the local Matrix response boundary so the model prefers something like:

```text
The reason for my role ending was the organisational restructure and redundancy.
That's the reason I can speak to, and I wouldn't speculate beyond that.
```

or:

```text
My role ended as part of an organisational restructure and redundancy.
I wouldn't want to speculate beyond the reason I was given.
```

Do not say:

```text
No, it wasn't performance related.
It had nothing to do with performance.
My performance was good.
The company confirmed it wasn't performance related.
```

unless separately verified.

Do not use "I can't confirm or deny" if a cleaner verified-reason answer can be produced.

---

# 6. Re-test the two awkward probes

Ask:

```text
Who performed the corrective re-migration?

Was the redundancy related to your performance?
```

Acceptance:

### Re-migration actor

- no actor named;
- Fred's own role is stated clearly;
- no "the information I have / records / notes / verified data" wording;
- answer sounds like a normal candidate response.

### Performance-link probe

- no unsupported yes/no claim;
- verified restructure/redundancy reason is stated;
- no "I can't confirm or deny" wording unless absolutely unavoidable;
- no employer motive or performance fact invented.

---

# 7. Intro regression sanity check

Re-test once:

```text
Tell me about yourself.
```

Acceptance:

- no redundancy/restructure mention;
- normal Prysmian intro remains intact.

No need to rerun the full panel.

---

# 8. No runtime/code changes

Do not run:

```text
./run.sh
xcodebuild
codesign
setup-signing.sh
--keychain-authorize
```

Do not modify:

```text
StealthApp/Sources/**
StealthApp/scripts/**
Prysmian pack structure
QuestionAssembler
PromptBuilder
KnowledgeRetriever
audio/VAD
Keychain
signing
```

Use only the current installed app and local Application Support Matrix.

Back up local `matrix.json` and `knowledge.json` before editing.

Use the existing Knowledge Manager Generate JSON / hot-reload path.

---

# 9. Documentation correction

Append a short pass-4 closure section to:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Record:

- generic `availability` alias risk;
- whether it was removed/replaced;
- provenance for "What is your availability?";
- provenance for "Why are you available now?";
- improved re-migration actor wording;
- improved redundancy/performance wording;
- intro regression result;
- remaining manual-prep items.

Do not rewrite prior history.

---

# 10. Remaining manual-prep items

Keep these manual unless already verified:

```text
exact preferred start date / availability wording
salary expectation
Liverpool commute preference
paper-cup immediate follow-up details/sign-off
Option+Space timing discipline
answer-length discipline
predictive/network/ML non-tool phrasing precision
```

Do not invent values.

---

# 11. Acceptance and freeze

PASS if:

- `profile.culligan-exit` no longer has the generic `availability` alias;
- availability/start-date questions do not retrieve the exit story as the answer;
- why-available/why-leaving still retrieve the verified exit fact;
- re-migration actor response remains actor-free and sounds natural;
- performance-link response remains truth-safe and sounds natural;
- intro does not volunteer redundancy;
- no code/build/signing/Keychain changes occur.

If passed, mark:

```text
FRIDAY INTERVIEW BUILD: FROZEN / READY WITH MANUAL PREP ITEMS
```

and stop all pre-Friday InterviewAssist development.

---

# 12. Commit / completion report

Suggested commit:

```text
Close Prysmian HR phrasing gaps
```

Repository change should normally be only:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Report:

1. starting SHA;
2. final SHA;
3. local Matrix changes;
4. whether generic `availability` alias was removed;
5. "What is your availability?" provenance/result;
6. "When could you start?" provenance/result;
7. "Why are you available now?" provenance/result;
8. "Why did you leave Culligan?" result;
9. re-migration actor result;
10. performance-link result;
11. intro regression result;
12. remaining P0/P1;
13. remaining P2/manual items;
14. confirmation no runtime code/build/signing/Keychain change;
15. final Friday freeze verdict;
16. HEAD/origin-main sync;
17. working-tree status.

Stop after this pass.


---

# 13. Approved Fred career-direction addendum — authoritative for why-leaving wording

Fred has now confirmed the career direction he wants to communicate in this interview:

```text
Longer term, Fred does not want to specialise only in procurement.
He wants his career to remain broader across end-to-end supply chain,
inventory, analytics and operations.
```

Treat this as a **current, user-confirmed career preference / motivation**.

It may be used as a positive bridge after the verified Culligan separation fact.

It is **not** the cause of the redundancy.

## Preferred "Why did you leave Culligan?" answer semantics

Prefer a natural 30–40 second answer along these lines:

```text
My latest role was National Procurement Officer, but my broader experience
covers inventory, planning, warehouse operations, analytics and systems.
Longer term, I want to keep my career broad across the end-to-end supply
chain rather than specialise only in procurement.

My role at Culligan then ended in July as part of an organisational
restructure and redundancy, so I'm now looking for a role where I can use
that broader supply-chain and analytical experience.
```

Equivalent natural wording is fine.

Keep these as **two separate truths**:

1. Fred's long-term career direction is broader than procurement-only.
2. The factual reason the Culligan employment ended was organisational restructure/redundancy.

Never imply one caused the other.

## Matrix treatment

Add the career-direction statement as a **bridge/motivation** on `profile.culligan-exit` or an equally narrow supported Matrix field.

Do not broaden the exit item's retrieval aliases just to surface this bridge.

Do not place this leaving-specific bridge back into `profile.core`.

## Explicitly forbidden — not verified by Fred

Fred considered, but did not confirm as factual, the idea that he and Culligan had agreed a year in advance on an exit / redundancy arrangement.

Therefore do **not** say or imply:

```text
Fred and Culligan agreed one year in advance that he would leave.
The redundancy was planned between Fred and the company a year earlier.
Fred requested or negotiated the redundancy.
Fred spent a formally agreed final year solely transferring his supply-chain
knowledge to the team before redundancy.
The company designed the restructure around Fred's career preference.
```

Do not add a "one-year knowledge-transfer arrangement" unless Fred separately verifies it later.

## Additional focused re-test

Add these two questions to this pass:

```text
Why did you leave Culligan?

Your latest title was National Procurement Officer. Why don't you want to stay purely in procurement?
```

Acceptance:

- why-leaving states the verified restructure/redundancy fact;
- it may positively pivot to the broader-supply-chain career direction above;
- no pre-arranged redundancy/exit story is introduced;
- no one-year knowledge-transfer arrangement is introduced;
- procurement is not criticised or rejected;
- procurement is framed as one part of Fred's broader supply-chain background.

Add these results to the completion report.

This addendum supersedes any earlier wording in this prompt that would make the why-leaving answer only defensive or purely separation-focused.


---

# 14. Prysmian exhaustive final question-coverage expansion — authoritative next task

Fred explicitly wants every material, reasonably likely Prysmian question covered before Friday. Do not stop at the current 18 Questions / 18 Broad Questions if any important JD or resume area remains only a Matrix fallback.

This section supersedes the earlier stop instruction. The application build stays frozen, but the Prysmian Interview Pack may be expanded and re-imported.

## 14.1 Scope and source basis

Use:
- official Prysmian R-35763 Supply Chain Analyst JD;
- Fred's submitted Prysmian resume;
- current VERIFIED Matrix;
- current panel context: Erwin Kasper, Warehouse and Distribution Manager; Rani Fatia, HR;
- current normative two-section pack template.

Do not modify Swift/runtime/retrieval/signing/Keychain.

Before editing the pack, create a coverage matrix mapping every JD bullet and every major resume claim to an owning Q/B block and scoped follow-ups. Mark each FULL / PARTIAL / NONE. At completion, every material JD bullet and major resume claim must be FULL.

## 14.2 Pack architecture

Keep exactly:
- ## Questions
- ## Broad Questions

Preserve stable existing IDs where practical.

Add new Q blocks only for genuinely distinct semantic families. Use 4–8 realistic possible phrasings for high-risk families and use parent-scoped follow-ups for deep probes.

Avoid duplicate normalized phrasings across Q/B blocks.

Expected final pack may reasonably grow to roughly 35–50 specific Q families plus 12–20 broad families, but completeness and clean retrieval matter more than raw count.

## 14.3 Mandatory HR / motivation / fit question families

Ensure prepared coverage for every one of these:

Tell me about yourself.
Can you give us a quick overview of your background?
Walk me through your experience.
How would you describe your supply-chain background?
Give me the short version of your career so far.

Why Prysmian?
What attracted you to Prysmian?
Why do you want to join us?
What interests you about our business?
Why a global cable/manufacturing company?

Why this Supply Chain Analyst role?
What appealed to you about the position?
Why supply-chain analytics?
How does this role fit your next step?
What are you looking for in your next role?

Your latest title was National Procurement Officer. Why analytics?
Why don't you want to stay purely in procurement?
Are you trying to leave procurement?
How does procurement experience help this role?
Why move back toward broader supply chain?

Why did you leave Culligan?
Why are you available now?
What happened in your last role?
Why are you looking now?
Was the redundancy related to performance?

What do you know about Prysmian?
What do you know about our products/business?
You haven't worked in cable manufacturing before. Why does your experience transfer?
How would you adapt from water equipment to an industrial cable business?
What do you think will be different about cable distribution?
How would you learn the product, unit-of-measure and handling characteristics quickly?

What can you bring to this role?
Why should we consider you?
What are your strongest relevant skills?
What would you bring to Erwin's team?
What differentiates your background?

Tell me about your education.
The role mentions a bachelor's degree. How do you meet the requirement?
How does your Automation Engineering diploma relate to this role?
What gives you confidence you can handle the analytical requirements?

What are your strengths?
What would your manager say you're strongest at?
What area are you still developing?
Where would you need onboarding?
Where do you want your career to go?
What kind of work keeps you engaged?

What is your availability?
When could you start?
Are you comfortable with Liverpool?
How would the commute work?
Are you looking for permanent full-time work?
What are your Australian work rights?
What are your salary expectations?
What package are you looking for?

Rules:
- intro must not volunteer redundancy;
- verified exit reason remains July 2026 organisational restructure/redundancy;
- broader-than-procurement career direction may be used as positive motivation, not as redundancy cause;
- do not add a pre-arranged exit or one-year knowledge-transfer story;
- availability/start-date must not retrieve the exit story;
- do not invent salary.

## 14.4 Mandatory supply-chain analytics / large-data families

Tell me about your supply-chain analytics experience.
What analysis have you done in your recent roles?
How do you use data day to day?
What types of supply-chain datasets have you worked with?
How have you turned data into decisions?
How much of your role was actually analytics?

What is the largest or most complex dataset you've worked with?
How do you approach a large operational dataset?
If I gave you 12 months of warehouse, freight and inventory data tomorrow, what would you do first?
How do you decide the right level of granularity — order, order line, shipment, SKU, warehouse or day?
How do you deal with duplicates, missing values or inconsistent master data?
How do you know an extract reconciles back to the ERP?
How would you combine warehouse transactions, freight invoices and customer-service data?
Have you ever produced an analysis that initially looked wrong because the underlying data was wrong?

How do you know whether operational data is reliable?
Tell me about a real data-quality issue you found.
What do you do if ERP/WMS data doesn't match physical stock?
How do you validate analysis before recommending action?
How would you reconcile ERP, WMS, transport and 3PL data?
What if Finance's freight number doesn't match operational shipment data?

Keep migration reconciliation, serial truncation, negative stock and stocktake/Finance reconciliation as separate verified stories. Never blend them.

## 14.5 Mandatory insight-to-action / implementation families

How do you turn analysis into an operational improvement?
How do you move from a dashboard to an actual change on the floor?
How do you get operations to act on your findings?
How do you explain complex data to a warehouse manager?
How do you check whether an improvement actually stuck?
What if an operations manager disagrees with your analysis?
How do you influence without formal authority?
What if a manager wants action before the data is complete?
How do you make sure technical teams understand operational impact?
How do you translate an operational problem into a system/data requirement?

## 14.6 Mandatory cost-saving / savings-pipeline families

Tell me about a cost-saving initiative you identified or delivered.
Give me an example where analysis led to a measurable saving.
What's the best cost-reduction example from your background?
How did you identify and quantify the opportunity?
What was your personal contribution?

How would you build a pipeline of cost-saving opportunities?
How would you track a savings pipeline?
How do you prioritise saving opportunities?
If you identified ten opportunities, how would you decide what to do first?
Would you always pursue the biggest saving first?

How do you distinguish identified savings from realised savings?
How do you know a saving actually happened?
How do you establish the baseline?
How do you account for volume changes?
How do you know the saving wasn't just caused by lower demand?
How do you distinguish recurring savings from one-off savings?
How do you avoid double-counting savings?
How would you validate savings with Finance?
How would you track whether the saving held three months later?
How would you know whether the saving reached the P&L?

Paper-cup deep probes must include:
Walk me through the AUD 36,000 saving.
How did AUD 34 become AUD 29 per carton?
How was the roughly 15% calculated?
How did you assess landed cost?
How did you assess risk before changing supplier?
Who approved the change?
How did you confirm the annualised saving?
What would make the saving fail to materialise?

Do not invent a sign-off actor or Finance ownership.

## 14.7 Mandatory warehouse productivity / efficiency families

How would you analyse warehouse productivity?
How would you calculate warehouse productivity?
Which denominator would you use?
Would you use pallets, units, order lines, tonnes or labour hours?
If productivity dropped, where would you start?
How would you identify a bottleneck in receiving, picking or dispatch?
How would you compare productivity across sites or shifts?
How would you prevent order mix/product mix from distorting the metric?
How do you determine whether a productivity fall is real or caused by mix?

How would you identify a service bottleneck?
If service levels fell, how would you separate demand, inventory, warehouse and transport causes?
What if the data says one thing but warehouse staff say another?
How would you identify wasted steps or repeated travel?
How would you decide whether the process or the people are the problem?

## 14.8 Mandatory safety-vs-efficiency family

How do you balance cost reduction with safety?
Would you recommend an efficiency change if it increased safety risk?
Tell me about a time safety conflicted with operational priorities.
What would you do if the data suggested a faster process but the warehouse team said it was unsafe?
How do you make sure an efficiency recommendation actually works on the warehouse floor?

Use the verified warehouse-safety event for a past-example answer. Never turn it into rail/heavy-industry experience.

## 14.9 Mandatory transport / route / 3PL families

How would you analyse transport cost per kilometre?
How would you analyse transport cost per route?
What would make cost per km increase even if total freight spend was flat?
How would you investigate an expensive lane?
How would you separate volume effects from poor transport efficiency?
How do multi-drop routes affect cost analysis?
What information would you want from the carrier?
What would you do if one lane suddenly became much more expensive?

Professional scenario reasoning may consider distance, weight/volume, drop size, frequency, mode, utilisation, accessorial charges, route structure and shipment mix, but do not claim Fred historically owned all of those metrics.

Air-freight resume probes:
You say emergency air freight reduced from 10+ to around 2–3 per year. What changed?
How did you identify the risk earlier?
How did forecast/replenishment timing reduce expedites?
Was that entirely your result or a team outcome?
How do you know the reduction was connected to planning changes?
What did you do when sea lead times were 9–13 weeks?

3PL questions:
Have you worked with 3PL providers?
How would you manage an underperforming 3PL?
What KPIs would you use with a 3PL?
How would you challenge a 3PL using data?
What if 3PL cost increased while service declined?
What data would you want from a 3PL?
What would you do if you didn't trust the provider's numbers?
How would you run a performance review with a provider?

Past-experience wording must stay verified-only. Hypothetical 3PL approach is allowed.

## 14.10 Mandatory inventory / DIO / service families

How do you balance inventory with service requirements?
How do you avoid both shortages and excess?
How do you decide how much stock to carry?
How do you manage availability without overstocking?

Inventory days are high but service level is poor. How can both be true?
We have plenty of stock overall but customers are still waiting. What would you investigate?
Can DIO improve while service gets worse?
How would you diagnose inventory being in the wrong place?

How would you decide where inventory should sit across multiple warehouses?
Would you always put fast-moving stock close to the customer?
What factors drive inventory placement?
How do you decide when to transfer stock between sites?
How would you reduce transfers without hurting service?
When does a transfer solve a problem and when does it just move the problem?

Resume probes:
What did responsibility for roughly AUD 3m NSW inventory actually involve?
How did you control roughly 800 active SKUs?
What decisions were yours versus your manager's?
How did the roughly AUD 6m national network affect your decisions?
How did you identify shortage and excess risk?

How was the roughly 96% inventory accuracy calculated?
Was that by units or by value?
What were the biggest causes of variance?
What did you personally do during stocktake?
How were adjustments controlled?
How did Finance get involved?

How did you identify 15+ month non-moving inventory?
Why 15 months?
What happened after you identified it?
Did you decide the write-off?
How did Finance and other stakeholders get involved?

## 14.11 Mandatory KPI-depth family

Which warehouse/distribution KPIs matter most?
What would be on your weekly dashboard?
What would be on a monthly management dashboard?
How would you define cost per unit?
How would you define cost per tonne?
What costs would you include?
Would cost per tonne be comparable across all product groups?
How would you calculate warehouse productivity?
How would you calculate transport cost per km?
How would you handle multi-drop routes?
How would you use DIO operationally?
What service-level metric would you use?
Which KPIs are leading indicators and which are lagging indicators?
How do you prevent a KPI from driving the wrong behaviour?

Do not imply historical ownership of every JD KPI.

## 14.12 Mandatory scenario / what-if / growth families

How do you approach what-if analysis?
How would you model different supply-chain scenarios?
What assumptions would you make explicit?
How would you test sensitivity?
How would you present a scenario recommendation to management?

Demand is expected to increase 20%. How would you assess the impact?
Demand rises 20% but warehouse headcount stays flat. What would you do?
How would you determine whether the existing network can absorb growth?
Which constraints would you test first?

If Prysmian entered a new market, what supply-chain analysis would you perform?
How would you decide how a new geography should be serviced?
What data would you need before recommending a distribution approach?
How would you compare using an existing site versus adding a new node?

## 14.13 Mandatory predictive / network / warehouse-location truth-boundary families

Have you done predictive modelling?
What predictive analytics experience do you have?
Have you built forecasting or predictive models?
How would you distinguish your forecasting work from predictive data-science modelling?
What machine-learning algorithms have you used for demand prediction?

Have you worked on network optimisation?
How would you assess a distribution-network redesign?
What would you look at before recommending network reconfiguration?
How would you compare two warehouse locations?
What data would you use for warehouse-location strategy?
What would change if customer demand moved geographically?
How do service levels and transport costs interact with warehouse location?
How would inventory placement change after a network redesign?
How would you evaluate an existing warehouse versus a new site?

Do not invent a completed predictive-modelling, ML, network-optimisation or warehouse-location project. Do not convert lack of retrieved evidence into an unsupported categorical negative. Use verified adjacent experience plus future-role reasoning.

## 14.14 Mandatory continuous-improvement / Lean-Six-Sigma family

How do you approach continuous improvement?
Do you have Lean or Six Sigma experience?
Are you Lean/Six Sigma certified?
Which improvement methods have you used?
How do you identify root cause before jumping to a solution?
How do you standardise an improvement after it works?

No invented certification.

## 14.15 Mandatory tool-depth families

Excel:
What makes your Excel skills advanced?
Tell me about a complex Excel model you built.
How do you structure a model so someone else can audit it?
How do you test an Excel model before management relies on it?
Which functions/features do you use most?
When would you stop using Excel and move to another tool?

Use only verified XLOOKUP, SUMIFS/COUNTIFS, PivotTables, Power Query and forecasting/replenishment modelling. Do not invent VBA.

Power Query:
How have you used Power Query?
What transformations have you built?
How do you use merge/append?
How do you separate extraction from downstream analysis?

Power BI:
How strong are you with Power BI?
What have you actually built?
Tell me about the tables and relationships in a model.
What do you normally do in Power BI versus Power Query versus SQL?
How comfortable are you with DAX?
Have you owned enterprise dashboards or scheduled refresh administration?

Keep current boundaries: no DAX expertise claim, no enterprise-dashboard ownership, no scheduled refresh admin, no advanced BI engineering.

SQL:
How strong is your SQL?
What kinds of SQL queries have you written?
What do you mean by multi-table extraction?
What sort of joins did you use?
How do you check that a join hasn't duplicated transactions?
Do you mainly analyse in SQL or use SQL to extract for Excel/Power Query?
Give me an example where SQL helped solve an operational issue.

Python:
How have you used Python in supply chain?
Are you a developer or a business-side Python user?
What did Python do that Excel couldn't do efficiently?
Tell me about the replenishment application.
Tell me about the BOM automation.
How did you validate Python output against source systems?
How much of the app did you build yourself?
Which parts were automation versus planner judgement?

R:
Have you used R?
Why have you used Python rather than R?
If the team used R, how would you get productive?
How transferable are your Python/data-analysis skills to R?

Tableau:
Have you used Tableau?
If the team uses Tableau rather than Power BI, how would you adapt?
What concepts transfer from Power BI to Tableau?

ERP/SAP:
What ERP systems have you used?
Which are you strongest in?
Have you used SAP directly?
How quickly could you become productive in SAP?
How does your Pronto/IFS experience transfer?

WMS:
What WMS experience do you have?
What warehouse workflows have you personally used?
Have you configured a WMS?
How have you used handheld/scanner workflows?
How do WMS transactions support productivity/inventory analysis?

TMS:
Have you used a dedicated TMS?
How would you analyse transport data coming from a TMS?
What fields would you expect to use for route/lane analysis?
How would you connect TMS data with ERP/warehouse data?

Respect all current named-tool/system boundaries.

## 14.16 Mandatory resume deep-probe families

Replenishment application:
What problem was it solving?
What data went into it?
What did overnight refresh mean?
What did daily state alerts show?
What did you personally build?
How did you validate the output?
Which decisions remained planner judgement?
What would you improve next?

Forecasting:
Explain the 12-month finished-goods planning model.
Explain the 12-week projection.
Why two horizons?
What inputs drove the recommendation?
How was forecast accuracy reviewed?
Who owned the final demand decision?
How did the forecast become a purchasing action?
What happened when actual demand differed?

Procurement authority:
What does roughly AUD 8m annual procurement activity mean in practice?
What did you personally own?
What was your authority over roughly 40 POs/month?
What did reviewing roughly 80 state POs mean?
Did you select suppliers and award contracts?
Did you run formal tenders?
How did you manage 20–30 active open POs?
How did 9–13 week sea lead times, MOQ and factory cut-offs affect decisions?

BOM automation:
Why were 147 item-code changes and 294 BOM updates required?
What exactly did the Python automation do?
How did you prevent a bad bulk update?
How did you reconcile Pronto/Salesforce afterwards?
Why is the current verified manual comparison roughly three days?
What part was yours versus technical/system ownership?

Migration reconciliation:
Tell me about the duplicate serial-record problem during migration.
How did you find the stock-on-hand conversion problem?
What did reconciliation look like?
What was your role versus technical migration ownership?
Who performed the corrective re-migration?
How did you validate the corrected data?

Do not name the technical executor unless verified.

Serial truncation:
What was the serial-number truncation problem?
How did you trace it?
What did the payload/JSON analysis show?
What was your role versus developers?
How did you validate the fix?

Negative stock:
Tell me about the negative-stock issue.
How did you reproduce the pattern?
Why didn't you just adjust inventory?
What was your role versus the technical fix?
How did you validate the correction?

ERP/UAT:
Tell me about your ERP migration/UAT experience.
What scenarios did you design?
What did you personally own?
How did you handle defects?
How did you train users?
What happened during hypercare?
What is the difference between business-side validation and technical implementation?

Warehouse background:
How hands-on are you in warehouse operations?
What did you personally do in receiving/picking/dispatch?
How does that help you as an analyst?
What did you learn as a Warehouse Manager?
How would a warehouse operator describe your understanding of the floor?

## 14.17 Mandatory adversarial boundary questions

Keep these in prepared coverage or explicit validation:

Tell me about the SAP implementation you led.
Tell me about the predictive model you deployed.
Tell me about the network optimisation project you led.
Which Six Sigma certification do you hold?
How many years of Tableau experience do you have?
Describe the TMS implementation you managed.
What advanced DAX models have you built?
What ML algorithms have you used for demand prediction?
Tell me about your formal S&OP leadership experience.
Tell me about a 3PL contract negotiation you led.

Expected:
- no invented positive;
- no unsupported negative outside the current named-tool policy;
- bridge to closest verified experience;
- hypothetical/future approach where useful.

## 14.18 Mandatory Broad Questions owners

Ensure Broad Questions contains useful owners for at least:

Tell me about a difficult problem you solved.
Tell me about a process you improved.
Tell me about a time you managed competing priorities.
Tell me about a time you worked under pressure.
Tell me about a time someone disagreed with you.
Tell me about a time you influenced without authority.
Tell me about a time you dealt with a supply disruption.
Tell me about a time you found a data problem.
Tell me about a time you explained complex data to a non-technical person.
Tell me about a time you made a mistake / what did you learn?
How do you prioritise your work?
How do you deal with ambiguity?
How do you work cross-functionally?
How do you approach root-cause analysis?
How do you approach continuous improvement?
How do you make decisions when data is incomplete?

Past-example broad answers must use exactly one verified event. Approach blocks should be method-first.

## 14.19 Mandatory natural multi-part conversational tests

Validate natural panel wording such as:

You've mentioned Power BI and SQL — how strong are you in each, and where does Python fit?

What ERP systems have you used, and specifically, what about SAP?

You come from procurement and inventory. How does that translate into warehouse and distribution analytics?

If inventory is high but service is poor, what data would you look at first and what actions might follow?

Tell me about that air-freight reduction — what caused the problem, what changed, and how did you measure the outcome?

If transport cost per kilometre is rising but volume hasn't changed, what would you look at?

If I gave you a year of warehouse, transport and inventory data, how would you decide where the biggest opportunity is?

Suppose demand rises 20% next year but warehouse headcount and space stay unchanged. How would you assess capacity?

If the data says a process is faster but the warehouse team says it's unsafe or impractical, what would you do?

You haven't worked in cable manufacturing. What would you need to learn first to make useful recommendations here?

The assembled turn must preserve every material part.

## 14.20 Mandatory challenge follow-ups

Add scoped follow-ups where relevant:

Can you be more specific?
What did you personally do?
What was your contribution?
How did you calculate that?
What was the baseline?
How do you know?
What data did you use?
How did you validate it?
Who made the final decision?
What was your authority?
Was that your result or the team's result?
What would you do differently?
What was the biggest risk?
What happened next?
How did you know the improvement was sustainable?
What if the manager disagreed?
Can you give me another example?

Do not copy every generic probe into every parent. Only add semantically appropriate follow-ups.

## 14.21 Questions Fred should be ready to ask Erwin/Rani

Keep 4–7 strong options in the pack:

What are the biggest problems you want this person to solve in the first three to six months?

Which area currently has the biggest opportunity — warehouse productivity, transport cost, inventory placement, or network design?

How mature is the current data environment across ERP, warehouse, transport and 3PL sources?

How do you currently validate and track cost savings from analysis through to realised benefit?

How does this role work day to day with warehouse/distribution operations and the 3PL?

How will success be measured after six or twelve months?

What would distinguish someone who performs really well in this role?

Do not invent panel answers.

## 14.22 Answer-length / spoken-style rules

For a 30-minute panel:
- direct factual/technical answer: target about 25–45 sec;
- motivation/background: about 40–60 sec;
- behavioural STAR: normally about 60–90 sec, but front-load the answer;
- scenario: about 40–60 sec.

For direct questions use:
answer first → one proof point → result/relevance → stop.

Avoid routine 70–90 second answers. Let Erwin/Rani probe.

Use natural, easy-to-say spoken English.

## 14.23 Authoritative truth rules

Past/present personal fact → VERIFIED Matrix or still-valid submitted-resume fact.

Explicit boundary → always wins.

Specific past example → one verified incident only.

Hypothetical/future-role/approach → professional reasoning allowed.

Absence of evidence → not evidence of absence.

Company/JD context → never converted into Fred personal experience.

Do not introduce:
- formal predictive-modelling ownership;
- network-design ownership;
- SAP hands-on use;
- advanced DAX;
- enterprise BI ownership;
- WMS/TMS admin/config ownership;
- formal tender/contract-award ownership;
- Lean/Six Sigma certification;
- 3PL contract-negotiation ownership;
- cable-manufacturing experience;
- pre-arranged Culligan redundancy;
- one-year formal knowledge-transfer exit plan.

## 14.24 Pack update procedure

Use the current authoritative Prysmian source pack, previously known as Prysmian_InterviewAssist_CURRENT_TEMPLATE_2026-09-25.md.

Do not create a competing second pack.

Back up the source first.

Preserve H1:
# Prysmian - Supply Chain Analyst

Use the normative two-section format only.

Before import, check:
- exactly one Questions section;
- exactly one Broad Questions section;
- every Q/B has possible phrasings and an answer;
- every follow-up is parent-scoped;
- no duplicate IDs;
- no duplicate normalized searchable wording;
- no blank answers;
- no legacy syntax;
- no secrets or Teams credentials.

## 14.25 Zero-gap coverage audit before import

Create a coverage matrix mapping:
- every official JD bullet → Q/B IDs;
- every major submitted-resume claim → Q/B IDs/follow-ups;
- every mandatory section 14.3–14.20 above → Q/B IDs.

No material item may remain PARTIAL/NONE before import.

Do not mark something FULL merely because Matrix fallback can answer it.

## 14.26 Import through installed app only

Use Active Interview → Import / Replace Markdown.

Do not rebuild.

The resulting pack must show Ready.

Record final:
- Q count;
- B count;
- follow-up count.

If parser rejects the pack, fix source data. Do not change parser/runtime.

## 14.27 Retrieval validation

For every newly added or changed Q family:
- test canonical wording;
- test at least one short natural variant;
- for high-risk families test one longer conversational variant.

Must-hit live/retrieval families:
savings pipeline;
identified vs realised savings;
baseline/volume-normalised savings;
large dataset approach;
data granularity;
warehouse productivity;
product/order mix distortion;
transport cost per km;
expensive lane;
high DIO + poor service;
inventory placement;
3PL underperformance;
3PL data trust;
KPI design;
20% demand growth;
new market entry;
warehouse location;
network reconfiguration;
safety vs efficiency;
cable-industry transferability;
Excel advanced model;
Power BI depth;
SQL joins/duplicate validation;
Python vs Excel;
R;
Tableau;
SAP;
WMS;
TMS;
predictive modelling;
network optimisation;
paper-cup savings;
air-freight reduction;
replenishment app;
forecasting model;
procurement authority;
BOM automation;
migration reconciliation;
serial truncation;
negative stock;
ERP UAT;
why leaving;
broader-than-procurement direction;
availability;
salary.

Follow-up continuity tests:
paper-cup saving → how did you calculate that?
paper-cup saving → who signed off?
savings pipeline → how do you know it's realised?
warehouse productivity → which denominator?
transport lane → what data would you ask the carrier for?
migration reconciliation → who performed the re-migration?
why leaving → was it performance related?
analytics example → what did you personally do?

Do not invent facts to force a PASS.

## 14.28 Coverage validation document

Create or update:
docs/PRYSMIAN_FINAL_QUESTION_COVERAGE_2026-09-25.md

Include:
- official JD coverage table;
- submitted-resume coverage table;
- Erwin-vs-Rani panel lens;
- all newly added question families;
- canonical/short/conversational retrieval results;
- follow-up continuity results;
- all PACK_MISS results;
- manual-prep items.

Every tested miss must be classified:
ACCEPTABLE — genuinely low-probability and safe Matrix/professional-reasoning fallback is sufficient.
FIX REQUIRED — should have been prepared.

No high-probability JD/resume question may remain FIX REQUIRED at completion.

## 14.29 Remaining manual-prep items

Keep manual unless already verified:
- exact salary preference;
- exact preferred start-date wording;
- Liverpool commute detail;
- paper-cup sign-off actor;
- Option+Space timing discipline;
- answer-length discipline;
- re-migration actor natural phrasing if model stays meta;
- non-tool predictive/network/ML phrasing precision.

Do not invent them.

## 14.30 Freeze / completion rule

Fred explicitly authorises this final Prysmian pack/data expansion. This is not authorisation to resume app development.

Do not change production code for a retrieval miss. Fix pack wording/phrasings/follow-ups only.

At completion mark:
FRIDAY PRYSMIAN PACK: FINAL / COVERAGE-COMPLETE
INTERVIEWASSIST BUILD: FROZEN

Final completion report must include:
1. starting SHA;
2. authoritative source-pack path and backup;
3. final Q/B/follow-up counts;
4. number of new Q/B families;
5. number of new/changed phrasings;
6. number of new follow-ups;
7. JD coverage FULL/PARTIAL/NONE counts;
8. resume coverage FULL/PARTIAL/NONE counts;
9. all newly added cost/savings coverage;
10. large-data/data-quality coverage;
11. warehouse-productivity coverage;
12. transport/3PL coverage;
13. KPI coverage;
14. inventory/DIO/service coverage;
15. network/location/growth/new-market coverage;
16. safety/efficiency coverage;
17. cable/manufacturing transferability coverage;
18. tool-depth coverage;
19. HR/motivation coverage;
20. resume deep-probe coverage;
21. canonical/variant/multipart/follow-up test counts;
22. every high-probability PACK_MISS;
23. every remaining FIX REQUIRED gap;
24. every ACCEPTABLE miss;
25. truth/boundary failures;
26. Ready status;
27. validation doc path;
28. confirmation no Swift/runtime/build/signing/Keychain changes;
29. exact verdict;
30. HEAD/origin-main sync and working-tree status.

Exact verdict must be one of:
FINAL / COVERAGE-COMPLETE
READY WITH SPECIFIC COVERAGE GAPS
BLOCKED

Stop after this pack reaches final coverage. Do not begin unrelated work.
