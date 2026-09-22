import Foundation
@testable import Stealth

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

    /// Mirrors the section order and shapes of the real FINAL pack (fictional content):
    /// `# Company - Role` H1 with no metadata lines, auxiliary sections, STAR library before
    /// the questions, and Reserve STAR follow-ups under a sibling `###` heading.
    static let productionShape = """
    # Example Rail - Warehouse Manager TFLE

    ## InterviewAssist FINAL Training Pack - 23 Sep 2026

    - Interview: 30-minute panel, three interviewers.
    - Answer rule: one verified STAR per behavioural answer, 60-90 seconds first.
    - Official emphasis: safe, reliable material supply for production.
    - Core strategy: lead with safety, then service, then accuracy.

    ## Focus Capability Coverage

    | Capability | Evidence |
    |---|---|
    | Safety leadership | STAR 1 |
    | Automation | Reserve STAR |

    ---

    ## Core STAR Library

    ### STAR 1 - Safety First Under Competing Priorities
    **Capabilities:** Safety leadership, prioritisation, service delivery

    **Situation:** A busy dock with an unsafe unloading activity.

    **Action:** Stopped the activity and re-sequenced the work.

    **Result:** Work finished safely and on time.

    ### Reserve STAR - 147 Kit Items / 294 BOM Updates
    **Capabilities:** Automation, controlled change, data reconciliation

    **Situation:** 147 kit items needed 294 BOM updates across two systems.

    **Action:** Wrote a script that used the normal application screens.

    **Result:** Done in hours instead of about three days, with every change reconciled.

    ### Likely follow-ups for the Reserve Automation STAR

    **Did it change the database directly?**
    No. It worked through the normal screens, so the usual validation still applied.

    **How did you manage the risk of the automation making hundreds of wrong changes?**
    I ran a small test batch first and reconciled every change afterwards.

    **Why did you automate it instead of asking staff to do it manually?**
    Manual entry would have taken about three days and risked typing errors.

    **What was the result?**
    All updates were completed and reconciled the same day.

    ---

    ## High-Probability Panel Questions

    ## Q01. Tell us about yourself and why you are interested in this role.
    **Likely variants:** Walk us through your background. | Why Example Rail? | Why this role?
    **Panel is listening for:** Motivation, relevant warehouse experience, fit.
    **Primary evidence:** Opening - no STAR required

    ### Spoken answer

    I am a warehouse and supply chain professional.

    This role fits what I do best.

    ### Likely follow-ups

    **Why Example Rail?**
    Because reliable materials keep the network running.

    **You haven't worked in rail before. How would you manage that gap?**
    I would learn the safety rules first and lean on the team's experience.

    ---

    ## Q02. Tell us about a time you managed competing priorities while maintaining safety and service delivery.
    **Likely variants:** Describe a high-pressure operational situation. | Tell us about putting safety first. | How do you prioritise multiple urgent demands?
    **Panel is listening for:** Safety judgement, prioritisation, clear communication.
    **Primary evidence:** STAR 1
    **Backup:** Reserve STAR

    ### Spoken answer

    On a busy dock I saw an unsafe unloading activity.

    I stopped it, re-sequenced the work, and we still delivered on time.

    ### Likely follow-ups

    **How did you decide what to prioritise?**
    Safety first, then the most time-critical orders.

    **Did anyone push back?**
    Yes, briefly, until I explained the plan.

    ---

    ## Technical Quick Answers

    ### ERP / WMS / SAP
    I have used IFS and Pronto daily. I have not used SAP directly.

    ### Warehouse KPIs
    Safety, service, accuracy, productivity, then cost.

    ## Panel Lens
    - The panel wants safe, reliable material supply.
    - Keep answers to about 90 seconds.

    ## Questions to Ask the Panel
    - What does success look like in the first 90 days?
    - What are the biggest material availability challenges?

    ## Do Not Overclaim
    - Do not claim direct SAP experience.
    - Do not claim rail industry experience.

    ## 30-Minute Interview Timing
    - 0-3 min: introductions.
    - 3-25 min: behavioural questions.
    - 25-30 min: questions for the panel.
    """
}

extension InterviewPackStore {
    /// A store over a directory that never exists: no active pack, and nothing on disk is read
    /// or written — so coordinator tests never see Fred's real Application Support packs.
    @MainActor
    static func isolatedEmpty() -> InterviewPackStore {
        InterviewPackStore(persistence: InterviewPackPersistence(
            baseDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("no-packs-\(UUID().uuidString)")
        ))
    }
}
