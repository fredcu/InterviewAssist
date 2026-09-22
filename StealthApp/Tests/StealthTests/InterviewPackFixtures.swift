import Foundation

/// Compact representative pack in the FINAL interview Markdown style: an opening Q, a
/// behavioural Q with Primary + Backup evidence, multi-paragraph answers, 3 explicit
/// follow-ups, STAR library (numbered + Reserve, with STAR-specific follow-ups), Technical
/// Quick Answers, Do Not Overclaim and 30-Minute Interview Timing. Content is fictional;
/// it is not the real Sydney Trains pack.
enum InterviewPackFixtures {
    static let final = """
    # Example Transport - Warehouse Manager - FINAL Interview Pack

    **Company:** Example Transport
    **Role:** Warehouse Manager

    ---

    ## Q01. Tell us about yourself and why you want this role.
    **Likely variants:** Walk us through your background. | Why this company? | What attracted you to this role?
    **Panel is listening for:** Clear career story, motivation, fit with the role.
    **Primary evidence:** Opening - no STAR required

    ### Spoken answer

    I have spent the last ten years in warehouse and inventory operations.

    Most recently I led a team of twelve across receiving and dispatch.

    ### Likely follow-ups

    **Why this company?**
    Because the network is large and the standards are high.

    ---

    ## Q02. Tell us about a time you managed competing priorities while maintaining safety and service delivery.
    **Likely variants:** Describe a high-pressure operational situation. | Tell us about putting safety first. | How do you prioritise multiple urgent demands?
    **Panel is listening for:** Resilience, courage, safety judgement, prioritisation, clear communication.
    **Primary evidence:** STAR 1
    **Backup:** STAR 2

    ### Spoken answer

    During peak dispatch a forklift near miss happened in aisle four.

    I stopped the aisle, even though three urgent orders were waiting.

    We re-routed picking and still shipped every order that day.

    ### Likely follow-ups

    **How did you decide what to prioritise?**
    Safety came first, because nothing else is recoverable.

    Then I ranked the orders by customer impact.

    **Did anyone push back on your decision?**
    The dispatch lead did at first, until we agreed a re-route.

    **What changed after that incident?**
    We added a pedestrian exclusion zone for that aisle.

    ---

    ## Core STAR Library

    ### STAR 1 - Forklift near miss during peak dispatch
    **Capabilities:** Safety leadership, prioritisation, stakeholder communication
    **Situation:** Peak dispatch, forklift near miss in aisle four.
    **Action:** Stopped the aisle and re-routed picking.

    **Result:** All orders shipped; exclusion zone added.

    #### Likely follow-ups

    **Was anyone hurt?**
    No. It was a near miss and it was reported the same shift.

    ### STAR 2 - Stock discrepancy root cause
    **Capabilities:** Root-cause analysis | Data integrity (cycle counts, audits)
    **Situation:** Recurring negative stock on fast movers.
    **Result:** Discrepancies fell after the receiving fix.

    ### Reserve STAR - Supplier shortage recovery
    **Capabilities:** Supplier management; problem solving
    **Situation:** A key supplier missed two deliveries.
    **Result:** Stock was sourced from another site.

    ## Technical Quick Answers

    ### ERP / WMS / SAP
    I have used a tier-two ERP and a standalone WMS daily.

    I have not used SAP directly, but the processes are the same.

    ### Forecasting / Reporting
    I built weekly demand and KPI reports in Excel.

    ## Do Not Overclaim
    - Do not claim direct SAP experience.
    - Do not claim rail industry experience.
    - Do not quote savings figures that are not in the STAR library.

    ## 30-Minute Interview Timing
    - 0-3 min: introductions and Q01.
    - 3-25 min: behavioural questions, about 2 minutes each.
    - 25-30 min: questions for the panel.
    """

    static var finalData: Data { Data(final.utf8) }
}
