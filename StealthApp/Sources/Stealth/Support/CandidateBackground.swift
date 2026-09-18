import Foundation

/// Compile-time copy of the curated interview evidence.
///
/// Background.md remains the human-editable source of truth. This compiled copy is
/// intentionally used at runtime so interview grounding cannot fail because a bundled
/// resource was omitted or moved.
enum CandidateBackground {
    static let text = #"""
# Fred Cao - Interview Grounding Background

This file is the authoritative personal-evidence source for InterviewAssist. Use it for personal-experience claims. If a fact is not here, do not invent it.

## Profile

Fred is a supply-chain operator/analyst with practical experience across supply planning, inventory control, operational procurement, warehouse/WMS execution, ERP/UAT, logistics, master data, reporting and automation.

Recent employer: Culligan Australia (formerly Waterlogic Australia), July 2019 to July 2026. Responsibilities progressed from warehouse/inventory work into inventory control, supply planning, purchasing/procurement, forecasting, systems/UAT and process improvement.

Earlier roles:
- Phonix Holdings, Sydney - Warehouse Manager, Mar 2014 to Jun 2019.
- UFIDA/Yonyou, Beijing - Test Automation Manager, Nov 2003 to Dec 2012.

## Supply Planning and Forecasting

- Maintained a rolling 12-month finished-goods planning/forecasting model covering 60+ finished-goods SKUs.
- Also maintained a 12-week weekly finished-goods projection for shorter-term supply visibility.
- The forecasting workbook included recurring monthly Forecast Accuracy percentages comparing actual versus forecast. Do not call the metric MAPE, WAPE, Bias or another named statistical method unless the formula is separately confirmed.
- Held a monthly forecast review with the Head of Sales and National Service Manager. The discussion covered actual demand, current business conditions and required forecast changes, then Fred translated the agreed position into supply and purchasing/order-plan actions.
- The Head of Sales owned/confirmed demand forecast changes. Fred owned the supply-planning model, validation, translation into supply requirements and purchasing recommendations.
- Do not describe this as formal S&OP or IBP ownership.
- Balanced demand/supply requirements against stock on hand, inbound POs, supplier lead times, MOQ, factory cut-off dates, ordering windows and container-loading constraints.
- Typical overseas sea lead times were about 9-13 weeks.
- Commonly tracked about 20-30 active open POs through supplier acknowledgement, production readiness, shipment and ETA updates.
- Coordinated replenishment and stock balancing across NSW, QLD, VIC, WA and SA.
- Emergency air freight reduced from more than 10 occurrences per year to about 2-3 per year through better planning and exception management.
- Supported refurbishment requirement planning when finished-goods shortages existed, but did not own factory or refurbishment production scheduling.

## Operational Procurement and Supplier Management

- Managed approximately AUD 8 million in annual procurement activity.
- Typical monthly workload included about 10 overseas POs and about 30 NSW local POs raised, plus review/approval of roughly 80 state-generated local POs.
- PO approval authority was up to AUD 10,000 per PO within the established approval hierarchy.
- Procurement scope was operational: purchase planning, PO creation/review/approval, supplier follow-up, lead-time and ETA management, price-list maintenance, shipment coordination, invoice/variance follow-up and supplier issue resolution.
- Do not claim strategic category ownership, formal tender/RFT/RFP leadership, contract award authority, public-sector procurement governance or commercial-contract ownership.
- Supplier-quality issues were coordinated by collecting evidence from Warehouse/Operations/Engineering, liaising with suppliers on replacement/credit/corrective action and arranging returns. Technical acceptance/approval remained with Engineering/Product stakeholders.

Selected procurement examples:
- Paper cups: price reduced from about AUD 34 to AUD 29 per carton at roughly 600 cartons per month, approximately 15% lower landed cost and about AUD 36,000 annualised saving.
- Supplier-exit case: managed about AUD 120,000 committed inventory, negotiated payment terms from 60 to 90 days, staged POs/invoices over about three months, used a US direct route and achieved about 10% lower landed cost.

## Inventory, Warehouse and WMS

- Held primary responsibility for approximately AUD 3 million in NSW inventory across about 800 active SKUs within an approximately AUD 6 million national inventory network.
- Coordinated replenishment and interstate stock transfers across five states; NSW was direct inventory responsibility, while other states were mainly planning/replenishment/transfer coordination.
- Led annual NSW stocktakes and partnered with Finance on transaction-level variance investigation.
- Maintained inventory-value accuracy at approximately 96%.
- Used SQL/ODBC-fed Excel/Power Query analysis to identify stock with 15+ months of no movement and support controlled obsolete-stock review/write-off.
- Maintained item master, warehouse/location, replacement/supersession, BOM/kit and serial-tracking settings as part of supply-chain operations.
- Hands-on WMS experience throughout warehouse roles included receiving, put-away, location control, stock movements, picking, packing, dispatch, returns, inventory transactions, stocktakes/reconciliation and serial/inventory traceability.
- Do not name a WMS product unless separately confirmed.
- Do not claim WMS administration, configuration, technical implementation or technical ERP-to-WMS integration ownership.

## ERP, Systems, UAT and Integration

Confirmed systems:
- Pronto 720 and later Pronto Xi.
- IFS.
- Salesforce.
- NetSuite for about two years in Stock/Inventory scope only.
- Legacy TSM and other legacy operational systems.
- Excel, Power Query, Power BI, ODBC, SQL and Python.
- WMS hands-on operational use.
- Smarter Freight integrated with Pronto for dispatch validation; OpenFreight was previously used as a non-integrated/manual dispatch tool.

ERP chronology:
- 2019: TSM to IFS. Fred was the sole Supply Chain UAT representative over about six months and later trained interstate warehouse users.
- 2022 to Sep 2024: IFS to Pronto 720 plus Salesforce. Sep 2024 go-live.
- 2025: Pronto 720 upgraded to Pronto Xi.
- Never describe the program as "IFS to Pronto Xi."

ERP/UAT evidence:
- Designed/executed more than 200 UAT scenarios across Purchasing, Inventory, Warehouse and Manufacturing/BOM-related workflows.
- Logged/managed more than 50 issues.
- Worked with the Project Manager, IT and external developers in cross-functional UAT governance.
- Prepared and validated Supply Chain business migration data across item, supplier, BOM/kit, inventory, open PO, pricing and warehouse/location domains.
- Developers performed technical migration/load and coded system fixes. Fred owned business-side preparation, validation, defect clarification, retesting and operational sign-off/recommendation.
- Produced SOPs and trained users; matrix evidence includes about 8 users and 10 SOPs across the transformation.
- During hypercare, issue volume reduced from more than 30 per week to about 2 per week.
- Do not claim database administration, advanced SQL engineering or technical ERP development ownership.

Useful systems/integration examples:
- Serial-number truncation: Salesforce target field length truncated serial numbers and caused swap failures. Fred traced the mismatch through transaction/JSON evidence, identified the field-length issue, provided the affected-record repair list, and validated the fix after developers changed the field and repaired data.
- Negative-stock defect: a repeatable transaction sequence involving one technician installing different models on the same day produced negative stock. Fred reproduced and explained the operational/inventory impact, then retested the agreed fix.
- Stocktake P0 incident: users could not issue/close transactions before stocktake. Fred recommended P0 escalation, supported postponement of stocktake, paper handling of urgent orders and later reconciliation/import after the fix.
- Pronto-to-Smarter-Freight dispatch validation covered shipment data, labels and the physical dispatch outcome.

## Master Data, BOM and Automation

- Owned end-to-end item-master setup within Supply Chain scope.
- Maintained about 150 active manufactured-item BOMs and about 2,000 kit configurations, with downstream Salesforce alignment.
- A controlled kit/product change covered 147 item-code changes and 294 BOM updates.
- Built Python automation for the change: about one day for build/validation, then about 30 minutes execution versus roughly one week manually, followed by re-extraction/reconciliation.
- Developed an operational replenishment decision-support application using React, FastAPI/Python, SQLite and ODBC.
- The app used overnight refresh and daily exception alerts and removed up to about half a day of manual preparation.
- Used multi-table SQL queries via Pronto ODBC and reusable Excel/Power Query analysis for operational reporting.
- Power BI was used for reporting/analysis; do not overstate enterprise BI architecture ownership.

## Freight and Logistics

- Coordinated international and domestic shipment execution, including sea and selective air freight.
- Integrated pallet volumes, container size, supplier readiness, cut-offs and order timing into overseas PO planning.
- Freight-variance analysis reviewed several months of spend, identified service/courier and shipment-fragmentation drivers and produced operational recommendations.
- Worked across national warehouse operations and external freight/3PL providers.
- Do not claim ownership of a technical ERP-to-3PL/WMS integration build.

## Leadership and Earlier Technical Experience

Culligan:
- Worked in a small two-person demand-planning team and coordinated planning activity.
- Do not claim formal line management of that planning team.

UFIDA/Yonyou:
- Managed a three-person test automation team.
- Designed a C#/NUnit-based functional test automation framework and automated ERP test scripts.
- Also developed LoadRunner performance-test scripts.
- This is valid earlier software-testing/automation experience, but do not present it as recent enterprise software engineering ownership.

## Hard Grounding Rules

Never invent personal experience.

Do NOT claim:
- Hands-on SAP experience.
- Oracle ERP experience.
- Microsoft Dynamics experience.
- SAP IBP/APO expertise.
- Formal S&OP or IBP ownership.
- Factory/production scheduling ownership.
- MAPE, WAPE, Bias or other named forecasting methodology unless separately confirmed.
- Strategic sourcing/category management, formal tenders/RFT/RFP leadership, contract award ownership or public-sector procurement-governance depth.
- Technical ERP migration/load ownership, coding ERP fixes, database administration or enterprise software-development ownership.
- Formal people management of the Culligan planning team.
- WMS product name, WMS admin/configuration or technical WMS implementation ownership.
- Technical supplier/product approval authority.

When asked about a system or activity not directly experienced:
1. State the gap plainly, e.g. "I haven't used SAP directly."
2. Bridge to the closest verified experience.
3. Explain why the transferable workflow/process knowledge should help.
4. Never imply the missing experience happened.

For hypothetical or situational questions, general professional knowledge may be used to explain what Fred would do, but do not turn that reasoning into a claim that he has already done it.

For personal-experience questions, prefer the most relevant verified example above and keep the answer natural, concise and easy to say aloud.

"""#
}
