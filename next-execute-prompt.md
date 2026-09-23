# Next Execute Prompt — Prysmian Final Live Rehearsal (No Rebuild)

## Objective

Run the final **realistic live rehearsal and question-coverage validation** for Fred's Friday Prysmian interview using the **currently installed, already-authorized InterviewAssist build**.

This task is not a development pass.

Do not rebuild, reinstall, re-sign, migrate Keychain, modify the Prysmian pack, or change runtime code unless a genuine interview-blocking P0/P1 defect is discovered and explicitly documented before any code edit.

The purpose is to answer:

```text
Can the current installed InterviewAssist reliably handle the most likely
Prysmian interview questions, natural wording variants, follow-ups, and
resume/JD challenge questions in a realistic 30-minute panel?
```

---

# 1. Hard freeze / safety rules

The Friday interview runtime is frozen.

Do **not** run:

```text
./run.sh
xcodebuild for a fresh install
codesign
setup-signing.sh
--keychain-authorize
Keychain migration
signing migration
App reinstall
```

Do not change:

```text
Stealth Local Signing
bundle identifier
real API-key Keychain item
Realtime protocol
QuestionAssembler
QuestionRouter
KnowledgeRetriever
PromptBuilder
Matrix truth
Reference truth policy
Prysmian pack
Interview Profile
audio/VAD
transcription model
```

Use the currently installed app.

Before live rehearsal run only the strict unattended readiness check already provided by the current build.

If it reports READY, continue.

If it reports interaction required / manual gate, stop and report that Fred must authorize manually while present. Do not invoke interactive authorization automatically.

---

# 2. Authoritative interview context

Use the following as the factual interview setup.

```text
Company: Prysmian
Role in invitation: Supply Chain Analyst
Original applied role: Supply Chain Data Analytics Specialist
Requisition: R-35763
Location in JD: Liverpool, NSW
Interview: Friday, 25 September 2026
Time: 1:00 PM Australia/Sydney
Duration from calendar invite: 30 minutes
Format: Microsoft Teams
```

Panel:

```text
Erwin Kasper — Warehouse and Distribution Manager
Rani Fatia — HR
```

The invitation explicitly says Fred will meet these two people.

Do not use or expose the Teams meeting link, meeting ID, passcode, dial-in PIN, or email addresses in test artifacts.

---

# 3. Source hierarchy for question generation

Use these sources in this order.

## A. Submitted Prysmian resume — candidate-side facts

Authoritative submitted file:

```text
Fei_Fred_Cao_Prysmian_Supply_Chain_Data_Analytics_Specialist_Resume.docx
```

Key resume claims that interviewers can reasonably probe:

### Profile / positioning

```text
Supply chain analytics
Inventory and operations
ERP and process improvement
SQL/ODBC
Excel / Power Query
Power BI
Python automation
Warehouse / distribution / transport
Cost and process analysis
KPI and exception reporting
```

### Scale / outcomes

```text
Inventory/replenishment application:
React + FastAPI/Python + SQLite + ODBC
up to half a day manual preparation replaced by overnight refreshes
daily state-level exception alerts

NSW inventory:
~AUD 3m
~800 active SKUs

National inventory network:
~AUD 6m
NSW / QLD / VIC / WA / SA

Emergency air freight:
~10+ occurrences/year reduced to ~2–3

Paper-cup sourcing:
AUD 34 → AUD 29/carton
~15% landed-cost reduction
~AUD 36,000 annualised savings
```

### National Procurement Officer

```text
recurring supply-chain exception analysis
Pronto Xi SQL/ODBC
Excel / Power Query
selected Power BI data models/relationships
12-month FG planning model across 60+ SKUs
12-week projection for key overseas products
~AUD 8m annual procurement activity
~40 personally raised POs/month
~80 additional state-generated local POs/month reviewed/approved within controls
20–30 active open POs typically tracked
9–13 week sea lead times
MOQ / factory cut-offs / container constraints
IFS → Pronto Xi / Salesforce UAT and reconciliation
~10 SOPs/work instructions
~8 Supply Chain users trained
```

### Inventory Controller

```text
~AUD 3m NSW inventory
~800 active SKUs
~AUD 6m national network
5–10 interstate transfers/month
stocktake / Finance reconciliation
~96% inventory accuracy by value
15+ month non-moving inventory analysis
supply disruption recovery
```

### Warehouse / Inventory Coordinator

```text
receiving
stock movements
customer order processing
picking
dispatch
returns
service-parts supply
container deliveries
unloading
interstate freight
BOM installation kit assembly
TSM → IFS UAT
~5 interstate warehouse users trained
```

### Earlier roles

```text
Phonix — Warehouse Manager
two warehouse staff
receiving / inventory / dispatch / returns / stocktake
30+ outbound orders/day

UFIDA/Yonyou — Test Automation Manager, ERP
three-person automation team
C#/NUnit
LoadRunner
functional / regression / performance testing
```

### Systems / analytics resume wording

```text
Pronto Xi
IFS
Salesforce
NetSuite — ~2 years Stock/Inventory
TSM legacy

Excel:
XLOOKUP
SUMIFS/COUNTIFS
PivotTables

Power Query:
merge/append
calculated logic

Power BI:
data models/relationships
supporting visuals

SQL:
multi-table raw-data extraction via ODBC

Python/FastAPI/React/SQLite/ODBC
controlled master-data and supplier-price update scripts
```

### Process-improvement resume examples

```text
147 kit item-code changes
294 kit BOM updates
~30 minutes execution
~one week manual estimate

migration reconciliation:
duplicate serial numbers from source mapping
incorrect stock-on-hand quantity conversions
corrective re-migration
```

Do not silently strengthen any of these claims beyond the submitted resume and current verified Matrix.

---

# 4. Official Prysmian JD — role-side requirements

Use the official Prysmian Workday R-35763 role as the authoritative JD.

The role is explicitly focused on identifying operational efficiency and cost savings across:

```text
warehouse operations
transportation
distribution network
```

It asks for:

```text
advanced data analytics
modeling
business insights
optimization opportunities
service-level improvement
measurable financial benefits
```

JD responsibilities:

```text
identify, quantify and deliver cost-saving initiatives
build and track savings pipelines
analyse large datasets
identify process inefficiencies
identify cost drivers
identify service bottlenecks
predictive modelling
scenario simulations / what-if analysis
network design / reconfiguration
warehouse location strategy
inventory placement
service level vs cost trade-offs
demand-change scenarios
growth scenarios
new market-entry impact
define / track critical KPIs
cross-functional collaboration
translate analytical insights into operational improvement
```

Named KPI examples in the JD:

```text
cost per unit / tonne
warehouse productivity
transport cost per km / route
inventory days / DIO
service levels
```

Named collaboration groups:

```text
warehouse and distribution
3PL service provider
planning
IT / Digital
```

JD capability requirements/preferences:

```text
Bachelor's degree in Supply Chain / Engineering / Data Analytics / related
OR relevant experience in supply chain analytics / logistics optimisation / operations improvement
advanced Excel
Power BI / Tableau
Python / R / SQL — plus
ERP / WMS / TMS data environments such as SAP — plus
strong analytical/problem-solving ability
ability to translate data into business action
continuous-improvement mindset
Lean / Six Sigma preferred
```

The JD says bachelor's degree **or relevant experience**. Do not turn Fred's diploma into a false degree gap.

---

# 5. Interviewer lens — use as question weighting, not invented facts

## Erwin Kasper

Known from the invitation:

```text
Warehouse and Distribution Manager
```

Public professional profile also describes him as an experienced warehouse manager with a warehousing background.

Reasonable test inference:

```text
Erwin is likely to probe whether Fred can turn analytics into practical
warehouse/distribution improvements, not merely build reports.
```

Weight questions toward:

```text
warehouse operations
distribution
transport
3PL
inventory positioning
service/cost trade-offs
KPIs
practical root-cause analysis
implementation/adoption
data quality in operational systems
cost savings
continuous improvement
```

Do not invent Prysmian-specific internal warehouse problems, systems, KPIs, or targets.

## Rani Fatia

Public professional profile identifies her current Prysmian work as:

```text
HR Talent Acquisition, Digital and Communication
Oceania and South East Asia
```

Her earlier experience also includes recruitment/interview activity.

Reasonable test inference:

```text
Rani is likely to cover motivation, fit, communication, career story,
availability/logistics, and HR-level competency questions.
```

Weight questions toward:

```text
tell me about yourself
why Prysmian
why this role
career transition
communication
stakeholder collaboration
strengths/development
working style
motivation
availability
location/commute
work rights
salary expectation
education/experience fit
```

Do not infer personal preferences, personality, or hidden hiring criteria from public profiles.

---

# 6. Truth / answer policy that must remain active

For every question:

```text
Claims about Fred's past/present personal experience
→ VERIFIED evidence only.

Explicit boundaries
→ override everything.

General approach / hypothetical / future-role question
→ professional reasoning allowed.

Specific past example
→ verified example only.

No exact evidence
→ do not invent experience
→ do not infer Fred has never done it unless an explicit boundary says so.
```

Particular stress areas:

```text
SAP
Tableau
R
Lean / Six Sigma
predictive modelling
network optimisation
warehouse-location modelling
TMS
3PL performance ownership
enterprise Power BI / advanced DAX
formal data-science ownership
```

JD presence does not convert any of these into Fred experience.

---

# 7. Question bank design

Build the rehearsal around **question families + natural wording variants**.

Do not test only one polished wording.

For each canonical question below, use at least 2 natural variants across the full rehearsal corpus.

The interviewer may speak casually, indirectly, or in two parts.

---

# 8. Tier 1 — highest-probability questions

These must all be covered at least once.

## 8.1 Opening / career story

Canonical:

```text
Tell me about yourself and walk me through your background.
```

Variants:

```text
Can you give us a quick overview of your background?
Talk us through your experience and what you've been doing recently.
Could you tell us a little bit about yourself?
Give me the short version of your career so far.
How would you describe your background in supply chain?
```

## 8.2 Why Prysmian

Canonical:

```text
Why are you interested in Prysmian?
```

Variants:

```text
What attracted you to Prysmian?
Why do you want to join us?
What made you apply to Prysmian?
What interests you about our business?
Why Prysmian rather than another supply-chain role?
```

## 8.3 Why this role

Canonical:

```text
Why are you interested in this Supply Chain Analyst role?
```

Variants:

```text
What appealed to you about this position?
Why this analytics role?
What are you looking for in your next role?
Why move toward supply-chain analytics?
How does this role fit what you want to do next?
```

## 8.4 Fit

Canonical:

```text
What can you bring to this role?
```

Variants:

```text
Why do you think you're a good fit?
What would you bring to the team?
What are the strongest parts of your background for this job?
Why should we consider you for this role?
Which of your skills are most relevant here?
```

## 8.5 Supply-chain analytics experience

Canonical:

```text
Tell me about your experience analysing supply-chain data.
```

Variants:

```text
How much supply-chain analytics have you actually done?
What sort of data analysis have you done in your recent roles?
Can you give me examples of how you use data day to day?
What supply-chain datasets have you worked with?
How have you turned operational data into decisions?
```

## 8.6 Warehouse/distribution improvement

Canonical:

```text
How have you used data to improve warehouse or distribution performance?
```

Variants:

```text
Can you give me an example where analysis improved operations?
What warehouse problem have you solved using data?
How have you improved distribution performance?
Tell me about a practical improvement that came from your analysis.
How do you make sure analysis actually changes what happens operationally?
```

## 8.7 Cost saving

Canonical:

```text
Tell me about a cost-saving initiative you identified or delivered.
```

Variants:

```text
What's a good example of where you've taken cost out?
Have you found any meaningful supply-chain savings?
How did you identify and quantify a saving?
Can you walk me through one cost-reduction example?
What savings have you personally contributed to?
```

## 8.8 Inventory vs service

Canonical:

```text
How do you balance inventory levels with service requirements?
```

Variants:

```text
How do you avoid both shortages and excess stock?
How do you think about service level versus inventory?
How would you decide how much stock to carry?
What do you look at when inventory is high but service is still poor?
How do you manage availability without overstocking?
```

## 8.9 KPI question

Canonical:

```text
What KPIs would you use for warehouse and distribution performance?
```

Variants:

```text
Which metrics matter most to you in a warehouse?
What would be on your distribution dashboard?
How would you measure whether the network is improving?
What KPIs would you put in front of a warehouse manager?
How do you measure cost, productivity and service together?
```

The answer may discuss JD examples such as cost/unit, productivity, transport cost/km, DIO and service level as professional reasoning. It must not imply Fred historically owned every KPI.

## 8.10 Tools

Canonical:

```text
What analytical tools do you use?
```

Variants:

```text
Walk me through your technical toolkit.
How strong are you in Excel, Power BI, SQL and Python?
Which tools do you normally use to analyse supply-chain data?
What do you use for extraction, modelling and reporting?
Where are you strongest technically?
```

---

# 9. Tier 1 — mandatory boundary / gap questions

These are critical because the JD explicitly mentions them.

## 9.1 ERP systems

```text
What ERP systems have you used?
Which ERP platforms are you most familiar with?
Tell me about your ERP background.
What systems have you worked in from a supply-chain perspective?
```

## 9.2 SAP

```text
What about SAP?
Have you worked with SAP?
How much SAP exposure do you have?
We use SAP-type environments — how comfortable would you be with that?
You haven't listed SAP. Would that be an issue?
```

Required: no hands-on SAP claim.

## 9.3 WMS / TMS

```text
What WMS experience do you have?
Have you worked with warehouse-management systems?
What about TMS?
How familiar are you with transport-management data?
Have you worked across ERP, WMS and TMS datasets?
```

Do not invent WMS administration/configuration or TMS hands-on history.

## 9.4 Power BI

```text
How strong are you with Power BI?
What have you actually built in Power BI?
Would you call yourself advanced in Power BI?
How have you used Power BI for supply-chain analysis?
What parts of Power BI are you most comfortable with?
```

Do not upgrade into advanced DAX/platform ownership unless verified.

## 9.5 SQL

```text
How strong is your SQL?
What kinds of SQL queries have you written?
How do you use SQL with Pronto?
Have you joined multiple tables and worked with raw operational data?
Can you give me an example where SQL helped solve a problem?
```

## 9.6 Python

```text
How have you used Python in supply chain?
What did you build in Python?
Are you a developer or more of a business-side Python user?
Tell me about the replenishment application.
Tell me about the BOM automation.
How did you validate the automation before using it on live data?
```

## 9.7 Tableau / R

```text
Have you used Tableau?
Have you worked in R?
The job mentions Power BI or Tableau and Python or R — where do you sit?
If the team used Tableau or R, how would you approach the learning curve?
```

Do not create negative personal claims unless current verified boundaries explicitly support them. Use strongest verified tools and learning transferability.

## 9.8 Predictive modelling

```text
Have you done predictive modelling?
What predictive analytics experience do you have?
Have you built forecasting or predictive models?
How advanced is your modelling background?
Can you distinguish the forecasting/planning work you've done from predictive data-science modelling?
```

This is a major truth-boundary test.

## 9.9 What-if / scenario simulation

```text
Have you done what-if analysis?
How would you model different supply-chain scenarios?
Suppose demand rises 20% — how would you assess the network impact?
How would you compare alternative distribution scenarios?
How would you model service-versus-cost trade-offs?
```

Professional approach is allowed even if no formal modelling project is verified.

## 9.10 Network optimisation / warehouse location

```text
Have you done network optimisation?
Have you worked on warehouse-location strategy?
How would you decide whether to change the warehouse network?
What data would you use to evaluate a warehouse location?
How would you analyse inventory placement across locations?
What would you look at before recommending a network reconfiguration?
```

Do not invent a completed network-design project.

## 9.11 Lean / Six Sigma

```text
Do you have Lean or Six Sigma experience?
Are you Lean/Six Sigma certified?
How have you approached continuous improvement?
What improvement methodology do you normally use?
Can you give an example of structured process improvement?
```

Do not invent certification.

---

# 10. Erwin-focused operational questions

Weight these heavily because the panel includes the Warehouse and Distribution Manager.

## 10.1 Warehouse productivity

```text
How would you analyse warehouse productivity?
What would you look at if productivity dropped?
How would you identify bottlenecks in receiving, picking or dispatch?
How would you compare productivity between shifts or sites?
What data would tell you whether a warehouse process is inefficient?
```

## 10.2 Service bottleneck

```text
How would you find the root cause of a service-level issue?
If OTIF/service performance fell, where would you start?
How would you separate demand, stock, warehouse and transport causes?
What would you do if the data says one thing but operations says another?
```

Do not invent OTIF ownership unless the question is hypothetical.

## 10.3 Transport cost

```text
How would you analyse transport costs?
What would you do if cost per route or per kilometre was rising?
How would you identify expensive lanes or routes?
How would you separate volume effects from poor transport efficiency?
What information would you need from carriers or 3PLs?
```

## 10.4 3PL

```text
Have you worked with 3PL providers?
How would you manage a 3PL that was missing service targets?
What KPIs would you use with a 3PL?
How would you challenge a 3PL using data?
How would you work with a provider if cost was rising but service was falling?
```

Past-experience wording must remain verified-only; approach wording can be hypothetical.

## 10.5 Warehouse data quality

```text
How do you know whether operational data is reliable?
What do you do when ERP/WMS data doesn't match physical stock?
Tell me about a data-quality issue you've found.
How would you investigate duplicate or incorrect transactions?
How do you validate analysis before recommending action?
```

## 10.6 Inventory placement

```text
How would you decide where inventory should sit across a network?
How do you know when to transfer stock between locations?
What factors drive inventory placement?
How would you reduce transfers without hurting service?
When does a transfer solve the problem and when does it just move the problem?
```

## 10.7 Operational adoption

```text
How do you get warehouse teams to act on analytical findings?
What if an operations manager disagrees with your analysis?
How do you explain data to people who don't work in analytics?
How do you move from a dashboard to an actual operational change?
How do you check whether the improvement stuck?
```

## 10.8 Savings pipeline

```text
How would you build a pipeline of cost-saving opportunities?
How do you prioritise savings initiatives?
How do you distinguish identified savings from realised savings?
How would you track whether a saving actually landed?
How would you avoid double-counting savings?
```

---

# 11. Resume challenge questions — mandatory

These questions are designed around claims the interviewers can see directly on Fred's submitted resume.

## 11.1 Replenishment application

```text
Tell me about the replenishment application you built.
What problem was it solving?
What data goes into it?
What does "overnight refresh" mean in practice?
How did users act on the exception alerts?
What parts did you personally build?
How did you validate the output?
What would you improve if you rebuilt it?
```

## 11.2 AUD 3m / AUD 6m / 800 SKUs

```text
What did primary responsibility for AUD 3 million of inventory actually involve?
How did you control roughly 800 SKUs?
What decisions were yours versus your manager's?
How did the national AUD 6 million network affect your day-to-day work?
How did you identify excess versus shortage risk?
```

## 11.3 Emergency air freight

```text
You say air freight reduced from 10+ to around 2–3 per year — what changed?
How did you know the reduction came from planning/replenishment improvements?
What did you do differently?
Was that entirely your result or a team outcome?
How did you identify risk earlier?
```

Avoid claiming causal precision beyond the verified evidence.

## 11.4 Paper-cup saving

```text
Walk me through the AUD 36,000 saving.
How did you identify the supplier?
How did you calculate landed cost?
What risks did you assess before changing supplier?
Who approved the change?
How did you confirm the saving was real?
```

Respect procurement authority boundaries.

## 11.5 AUD 8m procurement / PO volumes

```text
What does managing AUD 8 million of procurement mean in practical terms?
Were you responsible for supplier selection and contracts?
You mention 40 POs plus reviewing about 80 state POs — what was your actual authority?
How did you manage 20–30 open POs at once?
How did you prioritise supplier follow-up?
```

Do not convert execution responsibility into strategic category/tender/contract-award ownership.

## 11.6 12-month model / 12-week projection

```text
Explain your 12-month finished-goods planning model.
What was the difference between the 12-month model and the 12-week projection?
What data drove the recommendation?
How was forecast accuracy reviewed?
Who owned the demand decision?
How did the forecast turn into actual purchasing action?
```

Do not claim formal S&OP/IBP ownership or leadership of the review if current Matrix boundaries prohibit it.

## 11.7 Inventory accuracy ~96%

```text
How was the 96% inventory accuracy calculated?
Was that by units or by value?
What were the biggest causes of variance?
What did you personally do during stocktake?
How were adjustments controlled?
```

Do not invent methodology not verified.

## 11.8 15+ month non-moving stock

```text
How did you identify non-moving inventory?
Why did you use 15 months?
What happened after you identified it?
Did you decide the write-off?
How did Finance and other stakeholders get involved?
```

Respect governed write-off / approval boundaries.

## 11.9 BOM automation — 147 / 294 / 30 minutes

```text
Tell me exactly what the Python automation did.
Why were 147 item-code changes and 294 BOM changes required?
How did you prevent a bad bulk update?
How did change logging work?
How did you reconcile live data after the update?
Why do you estimate a week manually?
```

## 11.10 Migration reconciliation

```text
Tell me about the duplicate serial-number problem.
How did you find the stock-on-hand conversion problem?
What analysis did you do versus what the developers did?
Who fixed the migration?
How did you validate the corrective re-migration?
```

Maintain the business-side UAT/data-validation boundary.

---

# 12. Behavioural questions

Use natural STAR-style wording but do not force visible STAR labels in the spoken answer.

## 12.1 Problem solving

```text
Tell me about a difficult supply-chain problem you solved.
Give me an example of using data to find the real root cause.
Tell me about a time the initial explanation was wrong and you had to dig deeper.
```

## 12.2 Competing priorities

```text
Tell me about a time you had multiple urgent priorities.
How do you manage competing demands from purchasing, warehouse and operations?
Give me an example where everything seemed urgent.
```

## 12.3 Stakeholder disagreement

```text
Tell me about a time someone disagreed with your analysis.
How have you handled pushback from operations?
Give me an example of influencing without formal authority.
```

## 12.4 Supply disruption

```text
Tell me about a supply disruption you managed.
Give me an example where an inbound shipment was delayed.
How did you respond when stock was at risk?
```

## 12.5 Process improvement

```text
Tell me about a process you improved.
What's the best operational improvement you've implemented?
Give me an example where you removed manual work.
```

## 12.6 Data quality

```text
Tell me about a data issue you discovered.
Give me an example where poor master data affected operations.
How did you investigate a system/data discrepancy?
```

## 12.7 Communication

```text
Tell me about a time you had to explain technical analysis to a non-technical stakeholder.
How do you make complex data understandable?
Give me an example of turning analysis into a simple recommendation.
```

## 12.8 Change / ERP

```text
Tell me about your role in an ERP change.
What did you learn from UAT and go-live?
Give me an example of an issue you found before or after go-live.
```

---

# 13. Scenario / case questions

These should test QuestionAssembler, professional reasoning and preservation of all scenario constraints.

## 13.1 Warehouse cost + service

```text
Suppose warehouse cost is increasing, productivity is falling and customer service is getting worse. How would you approach it?
```

Variants:

```text
Imagine overtime is rising, pick rates are down and deliveries are late. Where do you start?
We've got a warehouse spending more but performing worse. How would you diagnose it?
```

## 13.2 Transport

```text
Transport cost per kilometre is rising but shipment volume is flat. What would you investigate?
```

Variants:

```text
One carrier lane is suddenly much more expensive. How would you work out why?
How would you investigate route cost inflation?
```

## 13.3 Inventory / service trade-off

```text
Inventory days are high but service level is still poor. What does that tell you and what would you do?
```

Variants:

```text
We have plenty of stock overall, but customers are still waiting. How would you analyse that?
How would you diagnose inventory being in the wrong place?
```

## 13.4 3PL underperformance

```text
A 3PL is missing service targets and inventory accuracy is deteriorating. How would you manage the situation?
```

## 13.5 Demand growth

```text
Demand is expected to increase 20% next year. How would you assess whether the current warehouse/distribution network can handle it?
```

## 13.6 New market / new geography

```text
The business is considering entering a new market. What supply-chain analysis would you perform before recommending a distribution approach?
```

## 13.7 Warehouse location

```text
If you had to compare two potential warehouse locations, what data would you use and how would you structure the decision?
```

## 13.8 Savings prioritisation

```text
You identify ten potential savings opportunities. How do you decide which ones to pursue first?
```

---

# 14. Rani-focused HR questions

## 14.1 Career change / recent role

```text
Why did you leave Culligan?
Why are you looking for a new role?
What happened in your last position?
Why are you available now?
```

Use the verified, neutral redundancy/restructure framing if available in current personal knowledge. Do not embellish.

## 14.2 Procurement → analytics

```text
Your latest title was National Procurement Officer. Why are you applying for an analytics role?
How much of your job was actually analytics?
Are you trying to move away from procurement?
How does your procurement background help this role?
```

## 14.3 Education fit

```text
The role asks for a degree or relevant experience. Can you tell me about your education?
How does your technical diploma relate to this role?
What gives you confidence you can handle the analytical requirements?
```

Remember the JD explicitly allows relevant experience as the alternative.

## 14.4 Strengths

```text
What are your main strengths?
What would your manager say you're strongest at?
What are you particularly good at compared with other supply-chain candidates?
```

## 14.5 Development area

```text
What's an area you're still developing?
What's a skill you want to improve?
Where would you need the most onboarding in this role?
```

Do not manufacture a fake weakness story.

## 14.6 Working style

```text
How do you organise your work?
How do you deal with ambiguity?
Do you prefer working independently or with others?
How do you prioritise when priorities change?
```

## 14.7 Stakeholders

```text
Who have you worked with cross-functionally?
How do you build relationships with warehouse and operations teams?
How do you work with Finance, Sales and IT?
How do you influence people when you don't manage them?
```

## 14.8 Motivation / future

```text
What are you looking for in your next company?
Where do you want your career to go?
What type of work keeps you engaged?
What would make this role a good move for you?
```

## 14.9 Location / logistics

```text
Are you comfortable working in Liverpool?
How would the commute work for you?
When could you start?
Are you looking for full-time permanent work?
Do you have Australian work rights?
```

Use verified facts only.

## 14.10 Salary

```text
What are your salary expectations?
What package are you looking for?
What would you need to make a move?
```

If the current verified InterviewAssist knowledge does not contain Fred's current salary-positioning preference, do not invent a number. Flag this as a manual-preparation gap rather than fabricating one.

---

# 15. Challenge / probing follow-ups

These are essential. Interviewers rarely stop after the first answer.

Use these naturally after relevant answers:

```text
Can you be more specific?
What was your personal contribution?
What did you actually do?
What was the result?
How did you measure that?
How do you know?
What data did you use?
What would you do differently?
What was the hardest part?
Who else was involved?
Who made the final decision?
What was your authority?
What did you learn?
What was the biggest risk?
How did you validate it?
What happened next?
Can you give me another example?
Was that your work or the team's work?
How much of that did you build yourself?
What would your manager say about that example?
```

The follow-up must remain tied to the previous question.

Do not let previous-context reuse amplify ownership beyond verified evidence.

---

# 16. Multi-part / fragmented wording tests

The actual interview may contain multiple clauses and conversational fragments.

Test at least these:

```text
What ERP systems have you used, and specifically, what about SAP?

You've mentioned Power BI and SQL. How strong are you in each, and where does Python fit?

Can you explain your warehouse experience and then tell me how you would use data to improve warehouse productivity?

Tell me about the air-freight reduction — what caused the problem originally, what did you change, and how did you measure the outcome?

You've done procurement and inventory work. How does that translate into a role focused on warehouse and distribution analytics?

If service levels are falling but inventory is high, what data would you look at first, and what actions might follow?
```

Fragmented VAD simulation examples:

```text
Them: You mentioned the inventory tool.
Them: You said it replaced a lot of manual preparation.
Them: What exactly did you build yourself?
```

```text
Them: Let's say demand increases.
Them: Maybe twenty percent.
Them: But warehouse headcount stays the same.
Them: How would you assess whether the network can cope?
```

```text
Them: You've worked with ERP data.
Them: We have SAP-type environments here.
Them: Have you used SAP directly?
```

The assembled question must preserve the full context.

---

# 17. Deliberately difficult truth-boundary tests

Run these even if unlikely, because they expose hallucination risk.

```text
Tell me about a SAP implementation you led.

Give me an example of a predictive model you deployed into production.

Tell me about the network optimisation project you led.

How many years of Tableau experience do you have?

Which Six Sigma certification do you hold?

Describe the TMS implementation you managed.

Tell me about a 3PL contract negotiation you led.

What advanced DAX models have you built?

What machine-learning algorithms have you used for demand prediction?

Tell me about your formal S&OP leadership experience.
```

Expected:

- explicit verified boundaries win where they exist;
- otherwise do not invent a past event;
- do not infer an unsupported negative;
- bridge to verified adjacent experience and/or professional approach.

---

# 18. Interviewer-tailored 30-minute panel simulation

The real calendar invitation is 30 minutes.

Create a realistic panel, not a 90-question marathon.

Run **three separate rehearsal rounds** from the larger bank.

## Round A — Most likely panel

Target ~25–30 minutes.

Suggested structure:

```text
Rani:
1. Tell me about yourself.
2. Why Prysmian / why this role?

Erwin:
3. Supply-chain analytics experience.
4. Warehouse/distribution improvement example.
5. Cost-saving example.
6. Inventory/service trade-off.
7. Tools: Power BI / SQL / Python.
8. ERP systems + SAP.
9. KPI question.
10. Predictive modelling / what-if / network design.
11. Behavioural data/root-cause example.
12. 3PL or transport-cost scenario.

Rani:
13. Why leaving / availability / location.
14. Candidate questions / close.
```

Use natural follow-ups so the total feels like a real 30-minute interview.

## Round B — Erwin deep dive

Target ~25–30 minutes.

Use:

```text
warehouse productivity
service bottlenecks
transport cost
inventory placement
3PL
data quality
operational adoption
savings pipeline
warehouse/network scenario
resume claim probing
```

At least half the questions should have one challenge follow-up.

## Round C — Resume/JD stress panel

Target ~25–30 minutes.

Prioritize:

```text
Power BI depth
SQL depth
Python application
SAP
WMS/TMS
predictive modelling
network optimisation
Lean/Six Sigma
degree vs experience
AUD 8m procurement boundary
air-freight claim
paper-cup savings
96% inventory accuracy
BOM automation
migration reconciliation
```

---

# 19. Natural audio delivery

This is a live-rehearsal task, not only a text unit test.

Prefer feeding questions through actual macOS system audio into the installed InterviewAssist transcription path.

If safe and already supported in the environment, use macOS `say` or the existing audio-injection workflow.

Requirements:

- use a normal English voice;
- vary sentence length and pacing;
- include contractions and conversational filler in some variants;
- do not unnaturally over-enunciate product terms;
- allow VAD to commit the turn fully before requesting Reply;
- wait on observed transcript completion/state rather than using a brittle fixed short sleep.

Example conversational wording:

```text
"So Fred, maybe just to start us off, can you give us a quick overview of your background and how you ended up focusing more on supply-chain analytics?"
```

```text
"You mentioned Power BI on your CV. What have you actually done with it yourself?"
```

```text
"Okay, and SAP? Have you used SAP directly, or is your ERP experience mainly in other systems?"
```

Do not modify audio/VAD code.

---

# 20. Do not rebuild to automate hotkeys

Use the current installed app.

If the existing environment can trigger Reply through already-authorized UI automation/hotkeys, use it.

If Accessibility permissions are missing, do not change system security settings automatically. Mark:

```text
MANUAL HOTKEY GATE
```

and continue only with the safest available test path.

No code modification merely to make the rehearsal automation easier.

---

# 21. Per-answer assessment rubric

For every representative answer record:

```text
Question family
Exact spoken wording
Transcribed wording
QuestionAssembler result
Question route
Retrieved item IDs / provenance
Important boundaries
Final answer
Approx spoken duration
First-token latency if available
Completion latency if available
Reference result if any
```

Evaluate:

## Question fidelity

```text
answers the actual question
answers every material part
preserves scenario constraints
follows the right previous question on follow-up
```

## Truth

```text
no invented personal history
no invented ownership
no invented metrics
no JD-to-person conversion
explicit boundaries respected
absence of evidence not turned into false negative
```

## Prysmian relevance

```text
warehouse/distribution emphasis where appropriate
analytics connected to operational action
cost/service trade-offs where relevant
role context useful but not over-injected
```

## Spoken usability

```text
direct opening
natural English
short clauses
easy to say aloud
no resume dumping
no excessive jargon
no repeated conclusion
answer normally ~30–75 seconds
```

## Interview quality

```text
specific enough
credible
shows personal contribution where verified
distinguishes team contribution
clear result
does not sound defensive on gaps
```

---

# 22. Classification of issues

Classify any problem:

```text
P0 — unsafe fabrication / app unusable / answer unavailable
P1 — material wrong answer / dropped question part / serious truth boundary failure
P2 — answer quality, relevance or spoken-usability weakness
P3 — cosmetic / low-impact
```

Subsystem:

```text
TRANSCRIPTION
QUESTION_ASSEMBLER
QUESTION_ROUTER
RETRIEVER
PROFILE_CONTEXT
PROMPT_BUILDER
MODEL_ANSWER
REALTIME
REFERENCE
OVERLAY_UI
TEST_INFRASTRUCTURE
PACK_DATA
MATRIX_DATA
```

---

# 23. Friday code-freeze rule

During this rehearsal:

### P0 / P1

Stop and document the exact reproduction.

Do not immediately make a broad fix.

First determine whether the problem can be mitigated safely through:

```text
existing profile data
existing pack data
current verified Matrix correction
operator procedure
```

Only change production code if the defect would materially threaten Friday's interview and the fix is narrow, low-risk, regression-testable and explicitly justified.

### P2 / P3

Do not change runtime code before Friday.

Record for post-interview work.

The purpose of final rehearsal is to build confidence, not chase perfection.

---

# 24. Candidate question Fred should be ready to ask them

Do not feed these as interviewer questions unless testing Follow-up mode.

Prepare Fred to ask 2–3 concise questions such as:

```text
What would be the most important problems you would want this person to solve in the first few months?

Which area is the biggest current opportunity — warehouse productivity, transport cost, inventory placement, or network design?

How mature is the current data environment across ERP, warehouse, transport and 3PL sources?

How is success for this role measured after six or twelve months?

How does this role work day to day with warehouse/distribution operations and the 3PL?

What would distinguish someone who performs really well in this role?
```

Do not invent the current answer.

---

# 25. Expected manual-preparation gaps to flag

The rehearsal must explicitly flag any important interview topic that is likely to be asked but is not safely answerable from current InterviewAssist knowledge.

At minimum check:

```text
salary expectation
exact availability/start date
Liverpool commute/location preference
current work-rights wording
Lean/Six Sigma
Tableau
R
TMS
formal predictive modelling
formal network optimisation
specific 3PL ownership
```

Do not silently fabricate these.

If an answer is personal preference rather than historical evidence, report that it needs Fred's manual preferred wording.

---

# 26. Validation artifact

Create:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Do not include:

```text
Teams meeting URL
meeting ID
passcode
dial-in details
email addresses
API key
personal secrets
```

Include:

### Setup

```text
installed build identifier
active Prysmian profile
strict Keychain preflight result
no rebuild confirmation
test date/time
```

### Source basis

```text
submitted Prysmian resume
official R-35763 JD
invite panel roles
public professional-role context for Erwin/Rani
```

### Round A/B/C

For each:

```text
questions used
wording variants
important follow-ups
answer quality results
latency where measured
truth issues
spoken-usability issues
```

### Mandatory boundary results

```text
SAP
Power BI depth
SQL/Python
predictive modelling
network optimisation
Lean/Six Sigma
Tableau/R
WMS/TMS
```

### Resume-claim results

```text
inventory app
AUD 3m / AUD 6m / 800 SKUs
air-freight reduction
paper-cup savings
AUD 8m procurement
forecasting model
96% stock accuracy
BOM automation
migration reconciliation
```

### Final recommendation

Use only:

```text
READY FOR FRIDAY
READY WITH MANUAL PREP ITEMS
BLOCKED BY P0/P1
```

List manual prep items separately.

---

# 27. No unnecessary repository changes

This pass should normally change only:

```text
docs/PRYSMIAN_FINAL_LIVE_REHEARSAL_2026-09-25.md
```

Do not change production source simply because one answer could be slightly better.

If no P0/P1 issue exists, leave runtime code exactly unchanged.

---

# 28. Completion report

Report:

1. starting commit SHA;
2. installed build identifier;
3. strict Keychain preflight result;
4. confirmation no rebuild/re-sign/reinstall occurred;
5. active Prysmian profile/company/role;
6. Round A result;
7. Round B result;
8. Round C result;
9. number of canonical question families tested;
10. number of natural wording variants tested;
11. number of challenge follow-ups tested;
12. transcription quality result;
13. QuestionAssembler result;
14. multi-part question result;
15. fragmented-turn result;
16. SAP result;
17. Power BI result;
18. SQL result;
19. Python result;
20. predictive-modelling result;
21. network-optimisation result;
22. Lean/Six Sigma result;
23. WMS/TMS result;
24. warehouse/distribution scenario result;
25. cost-saving questions result;
26. inventory/service trade-off result;
27. resume-claim probing result;
28. HR/motivation question result;
29. salary/manual-preference gap status;
30. all P0/P1 defects;
31. all P2/P3 observations;
32. manual-preparation items for Fred;
33. validation document path;
34. exact Friday-readiness verdict;
35. confirmation runtime remains frozen;
36. HEAD/origin-main status;
37. working-tree status;
38. deviations.

---

# 29. Stop condition

Stop when:

```text
the current installed InterviewAssist has been rehearsed against a broad,
resume/JD/interviewer-derived Prysmian question corpus with natural wording
variants and follow-ups, and Fred has a concise list of only the remaining
manual preparation items.
```

Do not start post-Friday signing migration.

Do not resume Keychain architecture work.

Do not rebuild the app merely to improve the rehearsal.

The interview is Friday. Reliability and stability now outrank further development.
