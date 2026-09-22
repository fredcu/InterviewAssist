import Foundation

/// Synthetic retrieval acceptance pack. Mirrors the structure of the real Sydney Trains FINAL
/// pack (Q01–Q12 categories, Likely variants, prepared follow-ups, STAR 1–8 plus the Reserve
/// automation STAR with sibling follow-ups, Technical Quick Answers, boundaries, timing).
/// All answers are short fictional placeholders, not Fred's prepared answers.
enum InterviewPackRetrievalFixture {
    static let markdown = """
    # Example Rail - Warehouse Manager TFLE

    ## InterviewAssist FINAL Training Pack - 23 Sep 2026

    - Interview: 30-minute panel.
    - Answer rule: one verified STAR per behavioural answer.

    ## Focus Capability Coverage

    | Capability | Evidence |
    |---|---|
    | Safety | STAR 1 |

    ## Core STAR Library

    ### STAR 1 - Dock Safety Under Competing Priorities
    **Capabilities:** Safety leadership, prioritisation, service delivery
    **Situation:** A container unload clashed with dispatch and technicians at the dock.
    **Action:** Stopped the unsafe aisle and re-sequenced the work.
    **Result:** Unloaded safely and dispatched on time.

    ### STAR 2 - Service Versus Sales Stock Allocation
    **Capabilities:** Stakeholder management, negotiation, influence
    **Situation:** Service and Sales both wanted the last units of a scarce part.
    **Action:** Brought both managers together and agreed allocation rules.
    **Result:** Both teams accepted the allocation.

    ### STAR 3 - Short-Staffed Peak Week
    **Capabilities:** Resource planning, staffing, delivery under constraints
    **Situation:** Two pickers were absent during a peak week.
    **Action:** Re-planned shifts and cross-trained a receiver.
    **Result:** Every order shipped that week.

    ### STAR 4 - Batch Picking Improvement
    **Capabilities:** Continuous improvement, productivity, warehouse flow
    **Situation:** Single-order picking created long walking routes.
    **Action:** Introduced batch picking with a daily pick report.
    **Result:** Orders picked per hour rose noticeably.

    ### STAR 5 - Negative Stock Root Cause
    **Capabilities:** Root-cause analysis, data integrity, inventory control
    **Situation:** Fast movers kept showing negative stock.
    **Action:** Traced the receiving transactions and found a posting-order defect.
    **Result:** Negative stock stopped once the defect was fixed.

    ### STAR 6 - ERP Migration UAT
    **Capabilities:** Change management, user acceptance testing, training
    **Situation:** The business moved to a new ERP.
    **Action:** Designed realistic test scenarios and trained warehouse users.
    **Result:** Go-live issues were tracked and closed.

    ### STAR 7 - Freight Cost Review
    **Capabilities:** Financial analysis, corrective action, carrier management
    **Situation:** Freight spend was rising month on month.
    **Action:** Reviewed carrier invoices against consignments.
    **Result:** Billing errors were corrected with the carrier.

    ### STAR 8 - Stocktake Integrity During a System Issue
    **Capabilities:** Audit integrity, escalation, inventory accuracy
    **Situation:** A system issue affected transactions just before a stocktake.
    **Action:** Recommended escalation and supported postponing the count.
    **Result:** The stocktake ran against reliable data.

    ### Reserve STAR - 147 Kit Items / 294 BOM Updates
    **Capabilities:** Automation, controlled change, data reconciliation
    **Situation:** 147 kit items needed 294 bill of materials updates, normally about three days of repetitive manual entry.
    **Action:** Wrote a script that drove the normal application screens.
    **Result:** Finished in hours and every change was reconciled.

    ### Likely follow-ups for the Reserve Automation STAR

    **Did it change the database directly?**
    No. It used the normal screens, so validation still applied.

    **How did you manage the risk of the automation making hundreds of wrong changes?**
    A small test batch first, then full reconciliation.

    **Why did you automate it instead of asking staff to do it manually?**
    Manual entry was slow and error-prone.

    **What was the result?**
    All updates were done and reconciled the same day.

    ## High-Probability Panel Questions

    ## Q01. Tell us about yourself and why you are interested in this role.
    **Likely variants:** Walk us through your background. | Why Example Rail? | Why do you want this role?
    **Panel is listening for:** Motivation and fit.
    **Primary evidence:** Opening - no STAR required

    ### Spoken answer

    Placeholder introduction.

    ### Likely follow-ups

    **Why Example Rail?**
    Placeholder motivation.

    **You haven't worked in rail before. How would you manage that gap?**
    Placeholder gap answer.

    ## Q02. Tell us about a time you managed competing priorities while maintaining safety and service delivery.
    **Likely variants:** Describe a high-pressure operational situation. | Tell us about putting safety first. | How do you prioritise multiple urgent demands?
    **Panel is listening for:** Safety judgement and prioritisation.
    **Primary evidence:** STAR 1
    **Backup:** STAR 3

    ### Spoken answer

    Placeholder STAR 1 answer.

    ### Likely follow-ups

    **How did you decide what to prioritise?**
    Placeholder.

    **Did anyone push back?**
    Placeholder.

    ## Q03. Tell us about a time you managed stakeholders with conflicting priorities.
    **Likely variants:** Describe a disagreement between two teams. | How did you handle a difficult stakeholder?
    **Panel is listening for:** Influence and fairness.
    **Primary evidence:** STAR 2

    ### Spoken answer

    Placeholder STAR 2 answer.

    ### Likely follow-ups

    **How did you handle the disagreement?**
    Placeholder.

    ## Q04. Tell us about a time you had limited resources but still had to deliver.
    **Likely variants:** Describe a time you faced a staff shortage. | How did you deliver when short-staffed?
    **Panel is listening for:** Planning under constraints.
    **Primary evidence:** STAR 3

    ### Spoken answer

    Placeholder STAR 3 answer.

    ### Likely follow-ups

    **What would you do differently next time?**
    Placeholder.

    ## Q05. Describe a warehouse process improvement you introduced.
    **Likely variants:** Tell us about improving warehouse productivity. | What continuous improvement have you led?
    **Panel is listening for:** Improvement mindset.
    **Primary evidence:** STAR 4

    ### Spoken answer

    Placeholder STAR 4 answer.

    ### Likely follow-ups

    **How did you measure the improvement?**
    Placeholder.

    ## Q06. Tell us about a difficult operational problem you identified and solved.
    **Likely variants:** Describe a challenging stock problem you investigated. | Tell us about finding a root cause.
    **Panel is listening for:** Analysis and persistence.
    **Primary evidence:** STAR 5

    ### Spoken answer

    Placeholder STAR 5 answer.

    ### Likely follow-ups

    **How did you know it was not user error?**
    Placeholder.

    ## Q07. Tell us about a time you supported a major system or process change.
    **Likely variants:** Describe an ERP implementation you supported. | How did you help users adopt a new system?
    **Panel is listening for:** Change support.
    **Primary evidence:** STAR 6

    ### Spoken answer

    Placeholder STAR 6 answer.

    ### Likely follow-ups

    **How did users react to the change?**
    Placeholder.

    ## Q08. Tell us about a time you used financial or performance information to take corrective action.
    **Likely variants:** Describe reducing freight costs. | How have you used data to control costs?
    **Panel is listening for:** Commercial awareness.
    **Primary evidence:** STAR 7

    ### Spoken answer

    Placeholder STAR 7 answer.

    ### Likely follow-ups

    **How much did you save?**
    Placeholder: no validated savings figure.

    ## Q09. Tell us about a time you protected inventory accuracy or audit integrity during a difficult situation.
    **Likely variants:** Describe a stocktake that went wrong. | How have you protected stock integrity?
    **Panel is listening for:** Integrity under pressure.
    **Primary evidence:** STAR 8

    ### Spoken answer

    Placeholder STAR 8 answer.

    ### Likely follow-ups

    **Who else was involved?**
    Placeholder.

    ## Q10. What KPIs would you use to manage warehouse performance?
    **Likely variants:** How would you measure warehouse performance? | Which warehouse metrics matter most?
    **Panel is listening for:** Measurement discipline.
    **Primary evidence:** Knowledge - no STAR required

    ### Spoken answer

    Placeholder KPI answer.

    ### Likely follow-ups

    **Which three KPIs would you prioritise?**
    Placeholder.

    ## Q11. What would you do if a critical material was not available when production needed it?
    **Likely variants:** How would you handle a material shortage? | What if a part production needs is out of stock?
    **Panel is listening for:** Escalation and options.
    **Primary evidence:** STAR 3

    ### Spoken answer

    Placeholder scenario answer.

    ### Likely follow-ups

    **What if there is no stock anywhere in the network?**
    Placeholder.

    **What if Production says the deadline cannot move?**
    Placeholder.

    ## Q12. What would you do if production pressure conflicted with a safety requirement?
    **Likely variants:** Would you ever bypass a safety control to meet a deadline? | How do you balance safety and delivery pressure?
    **Panel is listening for:** Safety courage.
    **Primary evidence:** STAR 1

    ### Spoken answer

    Placeholder scenario answer.

    ### Likely follow-ups

    **Can you give a real example?**
    Placeholder: the STAR 1 dock example, no rail experience claimed.

    ## Technical Quick Answers

    ### ERP / WMS / SAP
    Placeholder: daily ERP and WMS use, no direct SAP.

    ### Forecasting / Reporting
    Placeholder reporting answer.

    ### Inventory Accuracy
    Placeholder accuracy answer.

    ### First 90 Days
    Placeholder onboarding plan.

    ### Excel / Power Query / SQL
    Placeholder data tools answer.

    ### Freight and Carriers
    Placeholder freight answer.

    ## Panel Lens
    - Placeholder panel note.

    ## Questions to Ask the Panel
    - Placeholder question?

    ## Do Not Overclaim
    - Do not claim direct SAP experience.
    - Do not claim rail industry experience.
    - Do not quote unvalidated freight savings.
    - Do not claim technical ownership of ERP fixes.
    - Do not claim to have led the whole ERP program.
    - Do not invent team sizes.

    ## 30-Minute Interview Timing
    - 0-3 min: introductions.
    - 3-25 min: behavioural questions.
    - 25-30 min: questions for the panel.
    """
}
