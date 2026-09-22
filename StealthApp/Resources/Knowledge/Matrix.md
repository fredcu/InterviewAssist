# Fred Cao — Interview Evidence Matrix

This file is the human-editable source of truth for InterviewAssist.
All structured runtime records in `knowledge.json` derive from verified facts in this document.
Never invent experience, systems, employers, metrics, or authority.

---

## 1. Candidate Profile

- **Full Name:** Fred Cao
- **Role Profile:** Supply chain operator and business systems analyst with hands-on experience across supply planning, demand forecasting models, inventory control, operational procurement, warehouse & WMS execution, ERP migration & UAT, logistics coordination, master data management, reporting, and operational automation.
- **Language Profile:** Non-native English speaker on live calls with native Australian / US English speakers. Needs concise, natural, easy-to-say spoken English answers.

### Employment History
- **Culligan Australia** (formerly Waterlogic Australia), Sydney: July 2019 – July 2026.
  - Progression: Warehouse/inventory operations -> Inventory Control -> Supply Planning, Operational Procurement & Forecasting -> Systems, UAT & Process Improvement.
  - Organization context: Small 2-person demand planning team; coordinated planning activity.
- **Phonix Holdings**, Sydney: March 2014 – June 2019.
  - Warehouse Manager: warehouse operations, inventory control, team supervision, WMS operational use.
- **UFIDA / Yonyou**, Beijing: November 2003 – December 2012.
  - Test Automation Manager: managed 3-person test automation team, built C#/NUnit test automation framework for ERP solutions, LoadRunner performance testing.

---

## 2. Supply Planning and Demand Forecasting

### Core Evidence
- Maintained a rolling 12-month finished-goods planning and forecasting model covering 60+ finished-goods SKUs.
- Maintained the 12-week Weekly FG Projection and participated in the monthly cross-functional planning/forecast review with the Head of Sales and National Service Manager.
- Forecasting model included recurring monthly Forecast Accuracy percentage tracking, comparing actual demand against forecast.
- Translated agreed forecast position into supply and purchasing actions (PO creation, container scheduling, supplier expediting).
- Managed trade-offs between demand requirements, stock on hand, inbound purchase orders, supplier lead times, MOQ, factory cut-off dates, ordering windows, and container-loading constraints.
- Typical overseas sea-freight lead times: 9–13 weeks.
- Regularly tracked 20–30 active open POs across supplier acknowledgement, production readiness, vessel booking, and ETA updates.
- Coordinated multi-state replenishment and stock balancing across NSW, QLD, VIC, WA, and SA.
- Emergency air freight shipments reduced from 10+ per year to approximately 2–3 per year through proactive exception management and earlier PO placement.
- Supported refurbishment requirement planning when finished-goods shortages occurred.
- **Supplier-delay and shortage recovery options:**
  - Increased refurbishment output where applicable when finished-goods shortages occurred to bridge supply gaps.
  - Investigated group/global stock reallocation and coordinated interstate stock transfers where available.
  - Temporary product substitutes were used only after formal approval from Engineering/Product and Operations.
  - Selective air freight was evaluated and used only when commercially justified, keeping unplanned air shipments to 2–3 per year.
  - Material corrective actions were proposed for management approval. Fred executed approved actions within delegated authority and coordinated other teams for actions outside his authority.

### Boundaries & Constraints
- **Head of Sales confirmed revised demand and forecast quantities.** Fred owned model design and maintenance, data validation, supply analysis, purchasing recommendations, and translation into supply actions.
- **No formal S&OP or IBP ownership.** Do not claim S&OP/IBP process ownership or design.
- **Do not claim leading the forecast review meeting.**
- **No factory or production scheduling ownership.** Fred planned finished-goods replenishment and refurbishment requirements, but did not run factory production lines.
- **Forecast metric formula constraint:** Do not label the forecast accuracy metric as MAPE, WAPE, or Bias unless the specific mathematical formula is confirmed.
- **No unauthorized product substitution:** Product and engineering substitutes require formal sign-off from Engineering/Product and Operations.
- **Expenditure limits:** Material corrective actions, including selective air freight where applicable, were subject to management approval when outside Fred's delegated authority.

---

## 3. Operational Procurement and Supplier Management

### Core Evidence
- Managed approximately AUD 8 million in annual procurement activity.
- Monthly execution volume: ~10 overseas POs and ~30 NSW local POs raised, plus review and approval of roughly 80 state-generated local POs.
- PO approval authority up to AUD 10,000 per PO within the company approval hierarchy.
- Scope: purchase planning, PO creation, approval workflows, supplier communication, lead-time tracking, ETA updates, price-list maintenance, shipment coordination, invoice variance checking, and supplier operational resolution.
- Supplier quality coordination: gathered operational evidence from Warehouse, Field Operations, and Engineering; coordinated replacement, credit notes, or corrective actions with suppliers; arranged returns.

### Procurement Examples
- **Paper cups cost reduction:** Reduced purchase price from AUD 34 to AUD 29 per carton on ~600 cartons/month volume, achieving ~15% lower landed cost and ~AUD 36,000 annualized savings.
- **Supplier exit transition:** Managed ~AUD 120,000 committed inventory during a supplier exit, negotiated payment terms from 60 days to 90 days, staged POs and invoices over ~3 months, switched to a direct US shipping route, and achieved ~10% lower landed cost.

### Boundaries & Constraints
- **No strategic sourcing or category management ownership.**
- **No formal tender, RFT, or RFP leadership.**
- **No contract award authority.**
- **No commercial contract ownership or public-sector procurement governance depth.**
- Technical acceptance and engineering product approval remained with Engineering/Product stakeholders, not Fred.

---

## 4. Inventory, Warehouse and WMS Operations

### Core Evidence
- Primary inventory responsibility for ~AUD 3 million in NSW stock across ~800 active SKUs, within an ~AUD 6 million national inventory network across 5 states.
- Coordinated national stock transfers and replenishment; NSW was direct physical/operational responsibility, other states were planning and transfer coordination.
- Led annual NSW physical stocktakes and partnered with Finance on transaction-level variance investigation and reconciliations.
- Maintained inventory-value accuracy at approximately 96%.
- Built SQL/ODBC-fed Excel and Power Query models to identify slow-moving stock (15+ months without movement) and support provision/write-off reviews.
- Maintained item master settings, warehouse locations, product supersessions, BOM/kit structures, and serial-tracking attributes.
- Hands-on WMS operational experience in both IFS and Pronto warehouse environments.
- Both IFS and Pronto warehouse environments used dedicated handheld/scanner devices for warehouse execution.
- Operational workflows included: receiving, put-away, bin/location control, stock transfers, picking, packing, dispatch, returns, stocktakes/reconciliation, and serial/inventory traceability.

### Boundaries & Constraints
- **IFS and Pronto may be named as the confirmed WMS/warehouse platforms used. Do not invent any additional standalone WMS product name.**
- **No WMS administration ownership.**
- **No WMS system configuration ownership.**
- **No technical WMS implementation ownership.**
- **No technical ERP-to-WMS integration build ownership.**

---

## 5. ERP, Business Systems, UAT and Integrations

### Confirmed Systems
- **Pronto 720 and Pronto Xi:** extensive operational and UAT experience.
- **IFS:** operational use and UAT representation.
- **Salesforce:** integration testing and Supply Chain business process validation.
- **NetSuite:** ~2 years hands-on, limited strictly to Stock and Inventory modules.
- **Legacy systems:** TSM and other legacy operational systems.
- **Smarter Freight:** dispatch software integrated with Pronto (validated shipment data, carrier labels, dispatch outputs). OpenFreight was previously used as a manual/unintegrated dispatch tool.
- **Analytics/Tools:** Excel, Power Query, Power BI, Pronto ODBC, SQL, Python.

### ERP Chronology
1. **2019/2020:** TSM to IFS migration. Fred was the sole Supply Chain UAT representative and later trained warehouse users in 2020.
2. **2022 to September 2024:** IFS to Pronto 720 plus Salesforce integration. Go-live September 2024. Six-person UAT team; Fred was the sole Supply Chain representative.
3. **2025:** Pronto 720 upgraded to Pronto Xi; Fred supported operational and UAT validation.
*(Important: Never describe the program as "IFS to Pronto Xi" — it was IFS to Pronto 720, then later an upgrade to Pronto Xi).*

### ERP Transformation & Supply Chain UAT Evidence
- Sole Supply Chain UAT representative for the TSM-to-IFS migration, with subsequent warehouse user training.
- Sole Supply Chain representative in a six-person UAT team for the 2022 to September 2024 IFS-to-Pronto 720 plus Salesforce transformation leading to September 2024 go-live.
- Supported operational and UAT validation for the 2025 Pronto 720 to Pronto Xi upgrade.
- Designed and planned Supply Chain-side UAT coverage across purchasing, inventory, warehouse, and relevant BOM/manufacturing workflows.
- Validated end-to-end Supply Chain business processes and integrations from the business side.
- Tracked, clarified, retested, and validated 50+ implementation and hypercare issues, assessing operational impact.
- Partnered with Project Manager, IT leads, and external software vendor developers in cross-functional UAT triage.
- Prepared and performed business-side validation of migrated Supply Chain master data (item master, suppliers, BOMs, kits, on-hand inventory, open POs, pricing tiers, warehouse locations).
- Supported SOP preparation and user training.
- Supported approximately 2–3 weeks of post-go-live hypercare.

### Deep-Dive Incident / Defect Examples
1. **Serial-number truncation defect:** Salesforce target field length truncated serial numbers passed from Pronto, causing field-swap and warranty registration failures. Fred traced the mismatch using JSON transaction payload logs, diagnosed the field-length limit, prepared a repair list of affected records, and validated the fix after developers expanded the field.
2. **Negative-stock defect:** A few weeks after the Pronto/Salesforce go-live, some technician stock locations showed unexpected negative balances for machine items. Fred analysed Pronto transaction history by technician, item, date, and transaction type rather than simply adjusting inventory. Normal single-machine installations processed correctly, but when the same technician installed two different machine models on the same day, the wrong stock-issue transactions were generated. Fred documented the repeatable pattern and business risk to IT. IT corrected the Salesforce-side logic; Fred reran the scenarios, checked transactions and stock balances, and only then were affected balances corrected through the proper approval process.
3. **Stocktake P0 incident:** During a stocktake period, a critical ERP issue affected inventory transactions and created a risk that the system position would not be reliable for the count. Fred assessed the operational/inventory impact and recommended immediate P0 escalation rather than allowing informal workarounds to undermine stock integrity. He supported management's decision to postpone the stocktake, tightly controlled critical movements, and used temporary paper tracking for urgent dispatches while the system was unresolved. After the technical fix, he worked with Supply Chain, Finance, and C&I to validate affected transactions and balances before the stocktake position was accepted. The stocktake was delayed by about two days so it could proceed on reliable, auditable data.

### Boundaries & Constraints
- **Not overall ERP project lead:** Fred was the business-side Supply Chain UAT owner and sole Supply Chain representative for his workstream, not the overall ERP project lead or overall UAT program lead.
- **No hands-on SAP experience.** (State gap clearly: "I haven't used SAP directly", bridge to Pronto/IFS/UAT).
- **No Oracle ERP experience.**
- **No Microsoft Dynamics experience.**
- **No SAP IBP/APO experience.**
- **Developers and technical teams owned technical extraction/load execution, backend/schema changes, and software fix coding.** Fred owned business-side test design, operational process validation, business data validation, issue clarification, operational impact assessment, and retesting within Supply Chain scope.
- **No database administration or enterprise backend development ownership.**

---

## 6. Master Data, BOM and Automation

### Core Evidence
- Owned item-master creation and maintenance within Supply Chain scope.
- Maintained ~150 active manufactured item BOMs and ~2,000 kit configurations with Salesforce synchronization.
- **Controlled kit change project:** A component SKU used across kit items had to be replaced by a new factory-produced SKU. Because Pronto and Salesforce BOMs were not synchronised, the controlled removal/addition had to be repeated in both systems. Around 147 kit items meant roughly 294 BOM updates. Fred built a Python browser-automation script for the controlled user-interface steps, then independently extracted BOM data from both systems and reconciled the result. Work estimated at about three days manually was completed in about 30 minutes after the script was built and validated.
- **Replenishment decision-support application:** Built an operational decision-support tool using React, FastAPI (Python), SQLite, and Pronto ODBC. Provided overnight database refresh, daily state-level inventory exception alerts, and calculated net supply exposure and projected shortages, saving up to half a day of manual preparation weekly.
- **Analytics:** Constructed multi-table SQL queries connecting directly to Pronto ERP via ODBC for raw-data extraction; downstream analysis was mainly performed in Excel and Power Query.
- **Power BI:** Built Power BI data models and relationships using ODBC and Excel/CSV and created supporting visuals and report pages; Power BI was used mainly for one-off and ad-hoc analysis, and selected models were retained/refreshed where useful for downstream analysis.

### Boundaries & Constraints
- **Replenishment application boundaries:** Did NOT forecast the exact date stock would fall below safety stock; did NOT automatically recommend transfer quantities or order quantities. Final replenishment decisions remained planner judgement.
- **Power BI & SQL boundaries:** No DAX expertise claim. No enterprise dashboard ownership. No scheduled Power BI refresh administration. No advanced BI-development ownership. SQL was primarily multi-table raw-data extraction via ODBC; downstream analysis was mainly Excel/Power Query. Do not claim advanced SQL or database engineering.
- **No database administration (DBA) or enterprise data warehouse architecture ownership.**
- **No commercial enterprise software development ownership.**

---

## 7. Freight and Logistics

### Core Evidence
- Coordinated international sea-freight and domestic freight movements.
- Integrated pallet dimensions, container cube utilization, supplier cut-off dates, and transit times into PO planning.
- **Freight budget variance / corrective action:** When FP&A raised that about six months into the year freight spend was already close to the full-year budget, Fred matched freight/forwarder invoices to shipments and customer orders and analysed carrier, service type, and dispatch pattern. Two main drivers were identified: inappropriate courier/freight-service selection in NSW during the first part of the period, and fragmented WA shipments being sent too frequently rather than consolidated. Fred explained the operational causes to Finance, documented an SOP for courier/service selection, moved WA toward consolidated dispatch cycles, and created a monthly freight-analysis file so unusual movements could be identified earlier.
- Worked with national 3PL providers and domestic carriers.

### Boundaries & Constraints
- Do not claim technical EDI or API integration build ownership for 3PL/freight systems.
- **Freight variance savings boundary:** Do not quote or invent a savings amount for the freight-budget variance review because no formally validated saving was calculated for that review.

---

## 8. Earlier Career and Leadership

### Core Evidence
- **UFIDA / Yonyou (Beijing):** Managed a 3-person test automation team. Developed C#/NUnit automated test suites for commercial ERP modules and conducted LoadRunner performance tests. Demonstrates strong foundational systems testing discipline.
- **Phonix Holdings (Sydney):** Warehouse Manager leading warehouse staff, physical inventory, and day-to-day warehouse operations.
- **Culligan:** Coordinated planning and inventory activity within a small team.

### Boundaries & Constraints
- At Culligan, Fred coordinated planning activity but did **not** have formal line management / HR reporting authority over the demand planning team.
- UFIDA experience is valid historical software test automation, not recent commercial software engineering ownership.


---

## 9. Verified Behavioural Story Library — Warehouse / Operations

All stories in this section were explicitly confirmed by Fred as real events. They are **VERIFIED personal evidence**, not Unverified Reference content. Use one story at a time for specific past-example questions; do not merge separate events into a synthetic STAR.

### Story 1 — Safety + Competing Operational Priorities
**Capabilities:** Display Resilience and Courage | Deliver Results | Safety | Plan and Prioritise

- In the NSW warehouse, a container was being unloaded while customer orders still had to dispatch and technicians were waiting at the dock for parts for next-day installation and maintenance work.
- Some technicians entered without high-vis and moved into an active forklift aisle. Fred stopped the conflicting aisle, moved the technicians back behind the yellow line to the designated dock waiting area, and enforced high-vis / warehouse-control requirements.
- He separated the work: one forklift and one aisle stayed dedicated to unloading; the warehouse team picked critical technician stock for dock handover; two non-urgent customer orders moved to the next wave.
- Fred told Service exactly what would still leave on time and what would be about 30 minutes later.
- **Result:** The container was unloaded safely, critical technician stock left, and customer orders were completed that afternoon. Peak-period rules were formalised afterwards and the NSW Service Manager reinforced them at a toolbox meeting.
- **Boundary:** This was a warehouse-safety example, not rail-site or heavy-industry experience.

### Story 2 — Resource Allocation + Team Development
**Capabilities:** Optimise Business Outcomes | Deliver Results | Manage and Develop People

- At Phonix Holdings, the warehouse team had two permanent staff plus one casual. On a day when one permanent employee was absent, a container still had to be unloaded and normal customer dispatch still had to continue.
- Fred allocated work by capability, operational risk, and where each person added the most value: the casual unloaded cartons and built pallets; the remaining permanent employee handled picking, packing, and dispatch; Fred operated the forklift and moved inbound pallets into the receiving area.
- Once the urgent physical work was under control, Fred trained the permanent employee to complete system receiving correctly, including checking the delivery, receiving the stock, and putting it away.
- **Result:** The unload, dispatch, and receiving were all completed the same day. The employee could later handle receiving with Fred's review, improving future short-staffed coverage.

### Story 3 — Stakeholder Conflict + Limited Inventory
**Capabilities:** Commit to Customer Service | Influence and Negotiate | Work Collaboratively

- In the NSW warehouse, Service technicians and Sales both needed the same limited SKUs on the same afternoon, so both sides could not be satisfied in full.
- Fred stopped ad-hoc queue-jumping and put the requirements onto one list: confirmed next-day service jobs, already-promised customer dispatches, and work that could reasonably move.
- He prioritised by customer impact rather than department. Service received what was actually needed for confirmed jobs rather than excess technician stock; Sales shipped what could be fulfilled with a clear balance date.
- Fred communicated the allocation directly to the Service Coordinator and Sales so the warehouse team was not caught between conflicting instructions.
- **Result:** Critical service jobs were covered and committed customer orders also went out.
- Afterwards, the affected SKUs were reviewed with the Head of Sales, National Service Manager, and Supply Chain Manager; selected PO quantities were increased by about 5% for spare coverage, with Finance advised of the expected inventory-value impact and reason.

### Story 4 — Warehouse Continuous Improvement + Technology
**Capabilities:** Technology | Continuous Improvement | Deliver Results | Customer Service

- In the NSW warehouse, a customer-order backlog was building. Fred observed that the ERP workload view was mainly by customer order, so staff effectively picked one order at a time and repeatedly walked back to the same stock locations.
- Fred used ODBC to extract open customer orders into Excel and reorganised the view by SKU while retaining customer-order references, creating a simple batch-picking view.
- On one paper-cups peak, open orders together required about two pallets of the same SKU, so the pallets were moved directly to the packing area and quantities were allocated there.
- **Result:** Daily order throughput increased from about 50 to about 80 orders and the backlog was worked through much faster with less repeated warehouse travel.
- **Boundary:** This was a practical ODBC/Excel workflow improvement, not ERP/WMS configuration or a coded WMS implementation.

### Story 5 — Negative Stock Defect + Root Cause
**Capabilities:** Think and Solve Problems | Demonstrate Accountability | Technology

- A few weeks after the Pronto/Salesforce go-live, some technician stock locations showed unexpected negative balances for machine items.
- Fred analysed Pronto transaction history by technician, item, date, and transaction type rather than simply adjusting inventory.
- Single-machine installations processed correctly, but when the same technician installed two different machine models on the same day, the wrong stock-issue transactions were generated.
- Fred documented the repeatable pattern and business risk to IT. IT corrected the Salesforce-side logic.
- Fred reran the scenarios, checked transaction history and stock balances, and only after the root cause was fixed were affected balances corrected through the proper approval process.
- **Boundary:** Fred did not code the software fix; he owned business-side analysis, reproduction, impact documentation, retesting, and inventory validation.

### Story 6 — ERP Change + Training + Hypercare
**Capabilities:** Technology | Manage Reform and Change | Communicate Effectively | Deliver Results

- During the IFS-to-Pronto 720 plus Salesforce migration, Fred was the Supply Chain business representative in the UAT team.
- He designed and ran end-to-end operational scenarios covering customer orders, stock transfers, warehouse movements, serial-controlled items, service transactions, purchasing, inventory, and relevant BOM/manufacturing workflows.
- He checked migrated Supply Chain master data, raised defects with operational impact, supported SOPs, and provided practical warehouse-user training.
- After the September 2024 go-live, Fred remained closely involved for about 2–3 weeks of hypercare, helping assess operational impact, prioritise issues, retest fixes, and confirm closure.
- More than 50 implementation/hypercare issues were tracked, clarified, retested, and validated.
- **Boundary:** Fred was the business-side Supply Chain UAT owner/representative, not the overall ERP project lead and not the technical owner of migration loads or coded fixes.

### Story 7 — Freight Variance + Financial Control
**Capabilities:** Finance | Optimise Business Outcomes | Continuous Improvement | Problem Solving

- FP&A raised that about six months into the year, freight spend was already close to the full-year budget.
- Fred matched freight/forwarder invoices back to shipments and customer orders and analysed carrier, service type, and dispatch pattern.
- Two main drivers emerged: inappropriate courier/freight-service selection in NSW during the first part of the period, and fragmented WA shipments being sent too frequently rather than consolidated.
- Fred explained the operational causes to Finance, documented an SOP for courier/service selection, moved WA toward consolidated dispatch cycles, and created a monthly freight-analysis file.
- **Boundary:** Do not quote a savings figure for this variance review because no formally validated saving was calculated.

### Story 8 — Stocktake Integrity + P0 Escalation
**Capabilities:** Inventory Accuracy | Audit Control | Resilience | Accountability

- During a stocktake period, a critical ERP issue affected inventory transactions and created a risk that the system position would not be reliable for the count.
- Fred assessed the operational/inventory impact and recommended immediate P0 escalation rather than allowing informal workarounds to undermine stock integrity.
- He supported postponing the stocktake, tightly controlled critical movements, and used temporary paper tracking for urgent dispatches while the system was unresolved.
- After the technical fix, Fred worked with Supply Chain, Finance, and C&I to validate affected transactions and balances before the stocktake position was accepted.
- **Result:** The stocktake was delayed by about two days and then proceeded on reliable, auditable data.
- **Boundary:** Fred did not resolve the backend lock code or perform the technical fix.

### Reserve Story — 147 Kit Items / 294 BOM Updates
**Capabilities:** Technology | Automation | Continuous Improvement | Data Validation

- A component SKU used across kit items had to be replaced by a new factory-produced SKU.
- Pronto and Salesforce BOMs were not synchronised, so the same controlled removal/addition had to be repeated in both systems.
- Fred built a Python browser-automation script to perform the controlled user-interface steps, then independently extracted BOM data from both systems and compared the results.
- Around 147 kit items meant roughly 294 BOM updates.
- **Result:** Work estimated at about three days manually was completed in about 30 minutes after the script was built and validated, with reconciliation confirming consistency.
- **Boundary:** This was operational automation and validation, not backend ERP development, database administration, or commercial software engineering.

### Role-Transfer Boundary — Rail / Heavy Industry
- Fred has **no direct rail or heavy-industry experience** and must not claim previous work in rail, rolling stock, or fleet maintenance.
- Transferable framing may use verified warehouse leadership, material availability, inventory accuracy, traceability, stakeholder coordination, systems/UAT, and safety discipline.
