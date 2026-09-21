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
2. **Negative-stock defect:** A repeatable sequence where a field technician installed different product models on the same day caused negative inventory in the system. Fred reproduced the defect, documented the inventory impact, and validated the development fix.
3. **Stocktake P0 incident:** Before an annual stocktake, an ERP transaction lock prevented users from issuing and closing inventory transactions. Fred did not resolve the backend lock code or perform the technical fix. He recommended immediate P0 escalation, supported management's decision to postpone the stocktake, and instituted paper tracking for urgent dispatches. After the technical fix, he worked with Supply Chain, Finance, and C&I to validate affected transactions and inventory state. This supported delaying the stocktake by about two days so it could proceed on reliable, auditable data.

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
- **Controlled kit change project:** Handled 147 item-code changes and 294 BOM updates. Developed a Python automation script: built and validated in ~1 day, executed in ~30 minutes vs ~1 week manual estimate, followed by data extraction and reconciliation.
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
- Conducted freight variance analysis across multiple months of invoices, identifying courier service-level discrepancies and shipment fragmentation drivers, resulting in operational recommendations.
- Worked with national 3PL providers and domestic carriers.

### Boundaries & Constraints
- Do not claim technical EDI or API integration build ownership for 3PL/freight systems.

---

## 8. Earlier Career and Leadership

### Core Evidence
- **UFIDA / Yonyou (Beijing):** Managed a 3-person test automation team. Developed C#/NUnit automated test suites for commercial ERP modules and conducted LoadRunner performance tests. Demonstrates strong foundational systems testing discipline.
- **Phonix Holdings (Sydney):** Warehouse Manager leading warehouse staff, physical inventory, and day-to-day warehouse operations.
- **Culligan:** Coordinated planning and inventory activity within a small team.

### Boundaries & Constraints
- At Culligan, Fred coordinated planning activity but did **not** have formal line management / HR reporting authority over the demand planning team.
- UFIDA experience is valid historical software test automation, not recent commercial software engineering ownership.
