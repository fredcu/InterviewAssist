import Foundation

/// Synthetic pack in the normative two-section template (`docs/INTERVIEW_PACK_AUTHORING_TEMPLATE.md`).
/// Structurally mirrors the Sydney Trains pack — Q01–Q12 production categories, technical
/// questions as ordinary Q13–Q16 blocks, B01–B04 broad blocks, parent-scoped follow-ups,
/// STAR 1–8 + Reserve STAR as supporting evidence, boundaries and timing. All answers are
/// short fictional placeholders, not Fred's prepared answers.
enum InterviewPackRetrievalFixture {
    static let markdown = """
    # Example Rail - Warehouse Manager TFLE

    ## InterviewAssist FINAL Training Pack - 23 Sep 2026

    **Interview:** 30-minute panel.
    **Answer rule:** factual, concise, spoken English.

    ---

    ## Focus Capability Coverage

    | Capability | Primary evidence | Backup |
    |---|---|---|
    | Safety | STAR 1 | STAR 3 |

    ---

    ## Core STAR Library

    ### STAR 1 - Dock Safety Under Competing Priorities
    **Capabilities:** Safety leadership | Prioritisation

    Stopped an unsafe aisle during a container unload and re-sequenced the work.

    ### STAR 2 - Service Versus Sales Stock Allocation
    **Capabilities:** Stakeholder management | Negotiation

    Agreed allocation rules for a scarce part between Service and Sales.

    ### STAR 3 - Short-Staffed Peak Week
    **Capabilities:** Resource planning

    Re-planned shifts when two pickers were absent in a peak week.

    ### STAR 4 - Batch Picking Improvement
    **Capabilities:** Continuous improvement

    Introduced batch picking with a daily pick report.

    ### STAR 5 - Negative Stock Root Cause
    **Capabilities:** Root-cause analysis

    Traced negative stock to a posting-order defect.

    ### STAR 6 - ERP Migration UAT
    **Capabilities:** Change management | Testing

    Designed realistic test scenarios and trained warehouse users.

    ### STAR 7 - Freight Cost Review
    **Capabilities:** Financial analysis

    Reviewed carrier invoices against consignments.

    ### STAR 8 - Stocktake Integrity During a System Issue
    **Capabilities:** Audit integrity

    Recommended escalation and supported postponing the count.

    ### Reserve STAR - 147 Kit Items / 294 BOM Updates
    **Capabilities:** Automation | Controlled change

    Scripted 294 bill of materials updates through the normal screens and reconciled every change.

    ---

    ## Questions

    Specific prepared questions only.

    ### Q01. Tell us about yourself and why you are interested in this role.
    **Possible phrasings:** Walk us through your background. | Why Example Rail? | Why do you want this role?
    **Primary evidence:** Opening - no STAR required

    #### Answer

    Placeholder introduction.

    #### Follow-ups

    ##### Q01.F01. Why Example Rail?
    Placeholder motivation.

    ##### Q01.F02. You haven't worked in rail before. How would you manage that gap?
    Placeholder gap answer.

    ### Q02. Tell us about a time you managed competing priorities while maintaining safety and service delivery.
    **Possible phrasings:** Describe a high-pressure operational situation. | Tell us about putting safety first. | How did you manage several urgent demands at the dock?
    **Panel is listening for:** Safety judgement and prioritisation.
    **Primary evidence:** STAR 1
    **Backup:** STAR 3

    #### Answer

    Placeholder STAR 1 answer.

    #### Follow-ups

    ##### Q02.F01. How did you decide what to prioritise?
    Placeholder.

    ##### Q02.F02. Did anyone push back?
    Placeholder Q02 push-back answer.

    ### Q03. Tell us about a time you managed stakeholders with conflicting priorities.
    **Possible phrasings:** Describe a disagreement between Service and Sales. | Tell us about allocating scarce stock between two teams.
    **Primary evidence:** STAR 2

    #### Answer

    Placeholder STAR 2 answer.

    #### Follow-ups

    ##### Q03.F01. How did you handle the disagreement?
    Placeholder.

    ### Q04. Tell us about a time you had limited resources but still had to deliver.
    **Possible phrasings:** Describe a time you were short-staffed. | How did you deliver with fewer pickers?
    **Primary evidence:** STAR 3

    #### Answer

    Placeholder STAR 3 answer.

    ### Q05. Describe a warehouse process improvement you introduced.
    **Possible phrasings:** Tell us about improving warehouse productivity. | What continuous improvement have you led in a warehouse?
    **Primary evidence:** STAR 4

    #### Answer

    Placeholder STAR 4 answer.

    #### Follow-ups

    ##### Q05.F01. How did you measure the improvement?
    Placeholder.

    ### Q06. Tell us about a difficult operational problem you identified and solved.
    **Possible phrasings:** Describe a negative stock problem you investigated. | Tell us about finding the root cause of a stock discrepancy.
    **Primary evidence:** STAR 5

    #### Answer

    Placeholder STAR 5 answer about negative stock.

    #### Follow-ups

    ##### Q06.F01. How did you know it was not user error?
    Placeholder.

    ##### Q06.F02. Did anyone push back?
    Placeholder Q06 push-back answer.

    ### Q07. Tell us about a time you supported a major system or process change.
    **Possible phrasings:** Describe an ERP implementation you supported. | How did you help warehouse users adopt a new ERP?
    **Primary evidence:** STAR 6

    #### Answer

    Placeholder STAR 6 answer: developers coded the fixes and I retested them.

    ### Q08. Tell us about a time you used financial or performance information to take corrective action.
    **Possible phrasings:** Describe reducing freight costs. | How have you used data to control warehouse costs?
    **Primary evidence:** STAR 7

    #### Answer

    Placeholder STAR 7 answer.

    #### Follow-ups

    ##### Q08.F01. How much did you save?
    Placeholder: no validated savings figure.

    ### Q09. Tell us about a time you protected inventory accuracy or audit integrity during a difficult situation.
    **Possible phrasings:** Describe a stocktake that went wrong. | Tell me about a time you protected inventory accuracy during stocktake.
    **Primary evidence:** STAR 8

    #### Answer

    Placeholder STAR 8 answer.

    ### Q10. What KPIs would you use to manage warehouse performance?
    **Possible phrasings:** Which KPIs would you use to manage warehouse performance? | How would you measure warehouse performance? | What KPIs would you use?
    **Primary evidence:** Knowledge

    #### Answer

    Placeholder KPI answer.

    #### Follow-ups

    ##### Q10.F01. Which three KPIs would you prioritise?
    Placeholder.

    ### Q11. What would you do if a critical material was not available when production needed it?
    **Possible phrasings:** What would you do if a critical material was unavailable? | How would you handle a material shortage?
    **Primary evidence:** STAR 3

    #### Answer

    Placeholder scenario answer.

    #### Follow-ups

    ##### Q11.F01. What if there is no stock anywhere in the network?
    Placeholder.

    ### Q12. What would you do if production pressure conflicted with a safety requirement?
    **Possible phrasings:** Would you ever bypass a safety control to meet a deadline? | How do you balance safety and production pressure?
    **Primary evidence:** STAR 1

    #### Answer

    Placeholder scenario answer.

    #### Follow-ups

    ##### Q12.F01. Can you give a real example?
    Placeholder: the STAR 1 dock example, no rail experience claimed.

    ### Q13. What ERP systems have you used? What about SAP?
    **Possible phrasings:** Which ERP systems have you worked with? | Do you have SAP experience? | SAP? | What systems have you used?
    **Primary evidence:** Knowledge

    #### Answer

    Placeholder: daily ERP and WMS use, no direct SAP.

    ### Q14. How do you approach forecasting and reporting?
    **Possible phrasings:** Tell me about forecasting and reporting. | Forecasting? | What reports have you built?

    #### Answer

    Placeholder reporting answer.

    ### Q15. How do you manage inventory accuracy?
    **Possible phrasings:** Inventory accuracy? | How do you keep stock records accurate? | What is your approach to cycle counting?

    #### Answer

    Placeholder accuracy answer.

    ### Q16. What would you focus on in your first 90 days?
    **Possible phrasings:** First 90 days? | What would your first three months look like?

    #### Answer

    Placeholder onboarding plan.

    ---

    ## Broad Questions

    Generic questions only.

    ### B01. Tell me about a challenge you faced.
    **Possible phrasings:** Describe a difficult situation. | Tell me about a challenging situation at work. | Give me an example of a difficult problem you had to deal with.
    **Broad type:** Past example
    **Primary evidence:** STAR 5

    #### Answer

    Placeholder: one verified event, STAR 5.

    #### Follow-ups

    ##### B01.F01. What made that situation difficult?
    Placeholder.

    ##### B01.F02. What did you learn?
    Placeholder B01 lesson.

    ### B02. How do you manage competing priorities?
    **Possible phrasings:** How do you manage priorities? | How do you prioritise your work? | How do you work under pressure? | What is your approach when several things are urgent?
    **Broad type:** Approach

    #### Answer

    Placeholder method-first answer.

    #### Follow-ups

    ##### B02.F01. Can you give me an example?
    Placeholder: STAR 1 in brief.

    ### B03. How do you manage stakeholders with different priorities?
    **Possible phrasings:** How do you manage stakeholders? | What is your approach to stakeholder conflict? | How do you handle competing stakeholder expectations?
    **Broad type:** Approach

    #### Answer

    Placeholder stakeholder method.

    ### B04. How do you solve problems?
    **Possible phrasings:** What is your approach to problem solving? | How do you deal with problems at work?
    **Broad type:** Approach

    #### Answer

    Placeholder problem-solving method.

    ---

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
    - 3-25 min: formal questions.
    - 25-30 min: questions for the panel.
    """
}
