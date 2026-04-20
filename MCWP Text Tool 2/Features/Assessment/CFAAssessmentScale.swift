// CFAAssessmentScale.swift — Wizard Edition v3
// Full CFA assessment wizard with branching logic, objective presentation,
// narrative justification, scale integration, and clinician validation.
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Objective Presentation Model
// ─────────────────────────────────────────────────────────────────────────────

struct CFAObjectivePresentationV3: Codable {
    var contactType: String = "Telephonic"
    var date: String = ""
    var appearanceNeat: Bool? = nil
    var odorPresent: Bool = false
    var clothingAppropriate: Bool? = nil
    var visibleSkinIssues: Bool = false
    var skinIssueDetail: String = ""
    var affectCalm: Bool? = nil
    var affectAnxious: Bool = false
    var affectDepressed: Bool = false
    var affectFlat: Bool = false
    var affectLabile: Bool = false
    var speechClear: Bool? = nil
    var speechSlurred: Bool = false
    var speechDisorganized: Bool = false
    var orientedX3: Bool? = nil
    var confusedAppears: Bool = false
    var memoryIssuesObserved: Bool = false
    var followsConversation: Bool? = nil
    var ambulates: Bool? = nil
    var usesAssistiveDevice: Bool = false
    var assistiveDeviceDetail: String = ""
    var distressObserved: Bool = false
    var distressDetail: String = ""
    var weightChangeObserved: Bool = false
    var weightChangeTrend: String = ""
    var breathingLabored: Bool = false
    var edemaObserved: Bool = false
    var edemaDetail: String = ""
    var overallImpressionLevel: String = ""
    var presentationNotes: String = ""

    var hasContent: Bool {
        appearanceNeat != nil || affectCalm != nil || orientedX3 != nil || !presentationNotes.isEmpty
    }

    var narrativeSummary: String {
        var parts = [String]()
        if let neat = appearanceNeat {
            parts.append(neat ? "Participant appeared neat and groomed." : "Participant appeared unkempt or disheveled.")
        }
        if odorPresent { parts.append("Noticeable body odor present.") }
        if visibleSkinIssues && !skinIssueDetail.isEmpty { parts.append("Skin concern noted: \(skinIssueDetail).") }
        if let calm = affectCalm {
            if calm { parts.append("Affect was calm and appropriate.") } else {
                let flags = [affectAnxious ? "anxious" : nil, affectDepressed ? "depressed" : nil,
                             affectFlat ? "flat" : nil, affectLabile ? "labile" : nil].compactMap { $0 }
                parts.append("Affect appeared \(flags.isEmpty ? "not calm" : flags.joined(separator: ", ")).")
            }
        }
        if let clear = speechClear {
            parts.append(clear ? "Speech was clear and coherent." :
                speechSlurred ? "Speech was slurred." : speechDisorganized ? "Speech was disorganized." : "Speech was unclear.")
        }
        if let oriented = orientedX3 {
            parts.append(oriented ? "Appeared oriented to person, place, and time." : "Appeared disoriented or confused.")
        }
        if memoryIssuesObserved { parts.append("Memory difficulties noted during contact.") }
        if contactType == "In Person" {
            if let amb = ambulates {
                parts.append(amb ? "Ambulatory without apparent difficulty." : "Ambulation impaired or requiring assistance.")
            }
            if usesAssistiveDevice && !assistiveDeviceDetail.isEmpty { parts.append("Uses \(assistiveDeviceDetail).") }
            if distressObserved && !distressDetail.isEmpty { parts.append("Signs of distress observed: \(distressDetail).") }
            if weightChangeObserved { parts.append("Apparent \(weightChangeTrend.lowercased()) in weight noted.") }
            if breathingLabored { parts.append("Labored breathing observed.") }
            if edemaObserved && !edemaDetail.isEmpty { parts.append("Edema noted: \(edemaDetail).") }
        }
        if !overallImpressionLevel.isEmpty { parts.append("Overall clinical impression: \(overallImpressionLevel).") }
        if !presentationNotes.isEmpty { parts.append(presentationNotes) }
        return parts.isEmpty ? "No objective findings documented." : parts.joined(separator: " ")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Wizard Question Models
// ─────────────────────────────────────────────────────────────────────────────

enum CFAAnswerType: String, Codable {
    case yesNo, scale010, scale15, frequency, multiSelect, freeText, count
}

struct CFAWizardAnswer: Codable {
    var yesNo: Bool? = nil
    var numericValue: Double? = nil
    var selectedOptions: [String] = []
    var text: String = ""
    var isAnswered: Bool {
        yesNo != nil || numericValue != nil || !selectedOptions.isEmpty || !text.isEmpty
    }
}

struct CFAWizardQuestion: Codable, Identifiable {
    var id: String
    var domain: String
    var category: String
    var text: String
    var subText: String = ""
    var answerType: CFAAnswerType
    var options: [String] = []
    var scaleMin: Double = 0
    var scaleMax: Double = 10
    var scaleStep: Double = 1
    var minLabel: String = ""
    var maxLabel: String = ""
    var isHighBad: Bool = true
    var weight: Double = 1.0
    var followUpThreshold: Double? = nil
    var followUpIfYes: [String] = []
    var followUpIfNo: [String] = []
    var answer: CFAWizardAnswer = CFAWizardAnswer()

    var impairmentScore: Double? {
        guard answer.isAnswered else { return nil }
        switch answerType {
        case .yesNo:
            guard let v = answer.yesNo else { return nil }
            return isHighBad ? (v ? 1.0 : 0.0) : (v ? 0.0 : 1.0)
        case .scale010, .count:
            guard let v = answer.numericValue else { return nil }
            let pct = (v - scaleMin) / max(1, scaleMax - scaleMin)
            return isHighBad ? pct : (1 - pct)
        case .scale15:
            guard let v = answer.numericValue else { return nil }
            let pct = (v - 1) / 4.0
            return isHighBad ? pct : (1 - pct)
        case .frequency:
            guard let sel = answer.selectedOptions.first else { return nil }
            let fm = ["Never": 0.0, "Rarely (1–2 times)": 0.2, "Rarely": 0.2,
                      "Sometimes (weekly)": 0.5, "Sometimes": 0.5,
                      "Often (several times/week)": 0.75, "Often (daily)": 0.85,
                      "Often": 0.75, "Almost daily": 0.9,
                      "Constant / requires full pad/diaper use": 1.0, "Always": 1.0]
            let val = fm[sel] ?? 0.5
            return isHighBad ? val : (1 - val)
        case .multiSelect, .freeText:
            return nil
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Domain Result with Narrative
// ─────────────────────────────────────────────────────────────────────────────

struct CFADomainResultV3: Codable, Identifiable {
    var id: String
    var displayName: String
    var icon: String
    var recommendedScore: Int = 11
    var clinicianScore: Int = 11
    var clinicianAgreed: Bool = true
    var narrativeJustification: String = ""
    var clinicianNarrative: String = ""
    var objectiveFindings: String = ""
    var reasoningBullets: [String] = []
    var wizardComplete: Bool = false

    var finalScore: Int { clinicianScore }

    var scoreColor: Color {
        switch finalScore {
        case 10...11: return .green
        case 7...9:   return Color(red: 0.5, green: 0.78, blue: 0.1)
        case 5...6:   return .orange
        case 3...4:   return Color(red: 0.9, green: 0.45, blue: 0.1)
        default:      return .red
        }
    }

    var interpretation: String {
        switch finalScore {
        case 10...11: return "Independent"
        case 7...9:   return "Minimal Assistance"
        case 5...6:   return "Moderate Assistance"
        case 3...4:   return "Considerable Assistance"
        default:      return "Totally Dependent"
        }
    }

    var displayNarrative: String {
        clinicianNarrative.isEmpty ? narrativeJustification : clinicianNarrative
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – CFA Assessment V3 Model
// ─────────────────────────────────────────────────────────────────────────────

struct CFAAssessmentV3: Codable, Identifiable {
    var id = UUID()
    var assessmentID = UUID()
    var completedAt = Date()
    var completedBy = ""
    var objectivePresentation = CFAObjectivePresentationV3()
    var questions: [CFAWizardQuestion] = CFAAssessmentV3.makeQuestions()
    var domainResults: [CFADomainResultV3] = CFAAssessmentV3.makeDefaultDomains()
    var validationComplete: Bool = false
    var currentWizardStep: String = "presentation"

    var totalScore: Int { domainResults.reduce(0) { $0 + $1.finalScore } }
    var overallComplete: Bool { domainResults.allSatisfy { $0.wizardComplete } && validationComplete }

    static func makeDefaultDomains() -> [CFADomainResultV3] {
        [
            CFADomainResultV3(id: "NUTRITION",  displayName: "Nutrition",               icon: "fork.knife"),
            CFADomainResultV3(id: "HYGIENE",    displayName: "Hygiene & Personal Care", icon: "shower.fill"),
            CFADomainResultV3(id: "EXCRETION",  displayName: "Excretion",               icon: "figure.walk.motion"),
            CFADomainResultV3(id: "ACTIVITY",   displayName: "Activity & Mobility",     icon: "figure.walk"),
            CFADomainResultV3(id: "TREATMENT",  displayName: "Treatment & Medication",  icon: "pills.fill"),
        ]
    }

    static func makeQuestions() -> [CFAWizardQuestion] {
        var qs = [CFAWizardQuestion]()

        func q(_ id: String, _ d: String, _ cat: String, _ text: String, sub: String = "",
               type: CFAAnswerType, min: Double = 0, max: Double = 10, step: Double = 1,
               minL: String = "", maxL: String = "", isHighBad: Bool = true, weight: Double = 1.0,
               options: [String] = [],
               thresh: Double? = nil, ifYes: [String] = [], ifNo: [String] = [],
               belowThresh: [String] = []) -> CFAWizardQuestion {
            var q = CFAWizardQuestion(id: id, domain: d, category: cat, text: text, subText: sub,
                                      answerType: type, options: options,
                                      scaleMin: min, scaleMax: max, scaleStep: step,
                                      minLabel: minL, maxLabel: maxL,
                                      isHighBad: isHighBad, weight: weight)
            q.followUpThreshold = thresh
            q.followUpIfYes = ifYes
            q.followUpIfNo = belowThresh.isEmpty ? ifNo : belowThresh
            return q
        }

        // NUTRITION
        qs.append(q("N_MEALS","NUTRITION","clinical",
            "How many nutritionally complete meals does the participant eat per day?",
            sub: "A complete meal includes protein, vegetables, and carbohydrates.",
            type:.scale010, min:0, max:3, step:0.5, minL:"No meals", maxL:"3+ meals/day",
            isHighBad:false, weight:2.0, thresh:1.5, belowThresh:["N_APPETITE","N_SKIP","N_FOODACCESS"]))
        qs.append(q("N_APPETITE","NUTRITION","clinical",
            "In the past four weeks, has the participant had reduced appetite or low interest in eating?",
            type:.yesNo, weight:1.5, ifYes:["N_APPETITE_IMPACT"]))
        qs.append(q("N_APPETITE_IMPACT","NUTRITION","clinical",
            "On a scale of 0–10, how much has reduced appetite limited the participant's food intake?",
            sub:"0 = no limitation, 10 = unable to eat due to poor appetite",
            type:.scale010, minL:"No limitation", maxL:"Unable to eat", isHighBad:true, weight:1.5))
        qs.append(q("N_PREP","NUTRITION","clinical",
            "How independently can the participant plan, shop for, and prepare meals?",
            type:.scale010, minL:"Fully dependent", maxL:"Fully independent",
            isHighBad:false, weight:1.5, thresh:6, belowThresh:["N_PREP_HELP"]))
        qs.append(q("N_PREP_HELP","NUTRITION","clinical",
            "What help is needed with meal preparation? (Select all that apply)",
            type:.multiSelect, weight:1.0,
            options:["Meal planning","Grocery shopping","Cooking / preparing food",
                     "Portioning / serving","Someone must deliver meals","Cannot manage at all"]))
        qs.append(q("N_WEIGHT","NUTRITION","clinical",
            "Has the participant had unintentional weight loss in the past 3 months?",
            type:.yesNo, weight:1.5, ifYes:["N_WEIGHT_AMT"]))
        qs.append(q("N_WEIGHT_AMT","NUTRITION","clinical",
            "How significant is the weight loss?",
            type:.multiSelect, weight:1.5,
            options:["< 5 lbs (minimal)","5–10 lbs (moderate)","> 10 lbs (significant)","Cachexia / wasting"]))
        qs.append(q("N_SKIP","NUTRITION","sdoh",
            "In the past month, has the participant skipped meals because food could not be afforded?",
            type:.yesNo, weight:1.5, ifYes:["N_SKIP_FREQ"]))
        qs.append(q("N_SKIP_FREQ","NUTRITION","sdoh",
            "How often did that happen?",
            type:.frequency, weight:1.5,
            options:["Rarely (1–2 times)","Sometimes (weekly)","Often (several times/week)","Almost daily"]))
        qs.append(q("N_FOODACCESS","NUTRITION","sdoh",
            "Do transportation, mobility, or physical limitations prevent access to food?",
            type:.yesNo, weight:1.0, ifYes:["N_FOODACCESS_IMPACT"]))
        qs.append(q("N_FOODACCESS_IMPACT","NUTRITION","sdoh",
            "On a scale of 0–10, how severely do those barriers limit food access?",
            type:.scale010, minL:"Minimal impact", maxL:"Cannot get food", isHighBad:true, weight:1.0))
        qs.append(q("N_MH_APPETITE","NUTRITION","mh",
            "Has depression, anxiety, or low mood affected appetite or willingness to eat in the past two weeks?",
            type:.yesNo, weight:1.0, ifYes:["N_MH_APPETITE_IMPACT"]))
        qs.append(q("N_MH_APPETITE_IMPACT","NUTRITION","mh",
            "On a scale of 0–10, how much has this affected eating?",
            sub:"0 = not at all, 10 = barely eats due to mood",
            type:.scale010, minL:"Not at all", maxL:"Barely eats due to mood", isHighBad:true, weight:1.0))
        qs.append(q("N_COGNITIVE_PREP","NUTRITION","mh",
            "Do cognitive difficulties affect the ability to plan or prepare meals?",
            type:.yesNo, weight:1.0, ifYes:["N_COGNITIVE_IMPACT"]))
        qs.append(q("N_COGNITIVE_IMPACT","NUTRITION","mh",
            "On a scale of 0–10, how severely do cognitive issues affect meal planning/preparation?",
            type:.scale010, minL:"Minimal effect", maxL:"Cannot plan or prepare", isHighBad:true, weight:1.0))
        qs.append(q("N_FOOD_QUALITY","NUTRITION","sdoh",
            "How easily accessible are healthy food options near where the participant lives?",
            sub:"Consider distance to grocery stores, cost of healthy foods, and neighborhood availability.",
            type:.scale010, min:0, max:10, step:1, minL:"No access at all", maxL:"Very easily accessible",
            isHighBad:false, weight:1.5))
        qs.append(q("N_BUDGET_AVOID","NUTRITION","sdoh",
            "How often in the past month has the participant avoided buying healthier foods because of cost?",
            type:.frequency, weight:1.5,
            options:["Never","Rarely (1–2 times)","Sometimes (weekly)","Often (several times/week)","Almost every time the participant shops"]))
        qs.append(q("N_PHYSIO_SYMPTOMS","NUTRITION","clinical",
            "How much do physical symptoms interfere with chewing, swallowing, or tolerating food?",
            sub:"Examples: dentures or dental pain, nausea/vomiting, abdominal pain, GERD/reflux, difficulty swallowing, dry mouth, or loss of taste.",
            type:.scale010, min:0, max:10, step:1, minL:"No interference", maxL:"Cannot eat due to symptoms",
            isHighBad:true, weight:1.5, thresh:4, belowThresh:["N_PHYSIO_DETAIL"]))
        qs.append(q("N_PHYSIO_DETAIL","NUTRITION","clinical",
            "Which physical symptoms most interfere with eating? (Select all that apply)",
            type:.multiSelect, weight:1.0,
            options:["Dental pain / ill-fitting dentures","Nausea","Vomiting","Abdominal pain / cramping",
                     "GERD / acid reflux / heartburn","Difficulty swallowing (dysphagia)","Dry mouth","Loss of taste / smell"]))

        // HYGIENE
        qs.append(q("H_BATH","HYGIENE","clinical",
            "How independently can the participant bathe or shower?",
            type:.scale010, minL:"Fully dependent", maxL:"Fully independent",
            isHighBad:false, weight:2.0, thresh:5, belowThresh:["H_BATH_BARRIERS"]))
        qs.append(q("H_BATH_BARRIERS","HYGIENE","clinical",
            "What are the barriers to independent bathing?",
            type:.multiSelect, weight:1.0,
            options:["Pain prevents bathing","Cannot get in/out of tub or shower",
                     "Too fatigued to bathe","Requires physical assistance",
                     "Uses shower chair or bench","Requires caregiver help"]))
        qs.append(q("H_BATH_FREQ","HYGIENE","clinical",
            "How many times per week does the participant bathe or shower?",
            sub:"0 = never, 7 = daily",
            type:.count, min:0, max:7, step:1, minL:"Never", maxL:"Daily",
            isHighBad:false, weight:1.5, thresh:3, belowThresh:["H_BATH_REASON"]))
        qs.append(q("H_BATH_REASON","HYGIENE","clinical",
            "What is the primary reason for infrequent bathing?",
            type:.multiSelect, weight:1.0,
            options:["Physical inability","Pain or discomfort","Fatigue or low energy",
                     "Depression / lack of motivation","No running water or utilities","Cannot afford supplies"]))
        qs.append(q("H_DRESS","HYGIENE","clinical",
            "How independently can the participant dress and manage personal grooming?",
            type:.scale010, minL:"Fully dependent", maxL:"Fully independent",
            isHighBad:false, weight:1.5))
        qs.append(q("H_HOME","HYGIENE","clinical",
            "How well does the participant maintain a clean and sanitary living environment?",
            type:.scale010, minL:"Unable to maintain (unsafe)", maxL:"Maintains well",
            isHighBad:false, weight:1.0))
        qs.append(q("H_UTILITIES","HYGIENE","sdoh",
            "Is there a risk of utility shutoff (water, electricity, heat) that could affect hygiene?",
            type:.yesNo, weight:1.5, ifYes:["H_UTILITIES_IMPACT"]))
        qs.append(q("H_UTILITIES_IMPACT","HYGIENE","sdoh",
            "On a scale of 0–10, how severely does lack of utilities affect hygiene?",
            type:.scale010, minL:"Not at all", maxL:"Cannot maintain hygiene", isHighBad:true, weight:1.5))
        qs.append(q("H_SUPPLIES_NEEDED","HYGIENE","sdoh",
            "Does the participant need routine hygiene supplies to maintain personal hygiene?",
            sub:"Examples include soap, shampoo, deodorant, oral care items, briefs, or skin-care products.",
            type:.yesNo, weight:0.0, ifYes:["H_SUPPLIES"]))
        qs.append(q("H_SUPPLIES","HYGIENE","sdoh",
            "When hygiene supplies are needed, does cost limit access to those supplies?",
            type:.yesNo, weight:1.0, ifYes:["H_SUPPLIES_IMPACT"]))
        qs.append(q("H_SUPPLIES_IMPACT","HYGIENE","sdoh",
            "On a scale of 0–10, how much does this limit hygiene?",
            type:.scale010, minL:"Minimal", maxL:"Cannot maintain hygiene", isHighBad:true, weight:1.0))
        qs.append(q("H_PHYSICAL_IMPACT","HYGIENE","clinical",
            "How much does the participant's physical health affect the ability to maintain personal hygiene and keep the living space clean?",
            sub:"Consider pain, fatigue, mobility, strength, and stamina.",
            type:.scale010, min:0, max:10, step:1, minL:"No impact at all", maxL:"Completely prevents cleanliness",
            isHighBad:true, weight:1.5))
        qs.append(q("H_EMOTIONAL_IMPACT","HYGIENE","mh",
            "How much does the participant's emotional health or mood affect the ability to maintain personal hygiene and keep the living space clean?",
            sub:"Consider depression, anxiety, grief, or low motivation.",
            type:.scale010, min:0, max:10, step:1, minL:"No impact at all", maxL:"Completely prevents cleanliness",
            isHighBad:true, weight:1.5))

        // EXCRETION
        qs.append(q("E_TOILET_INDEPENDENCE","EXCRETION","clinical",
            "How independently can the participant get to and use the toilet?",
            type:.scale010, minL:"Fully dependent", maxL:"Fully independent",
            isHighBad:false, weight:2.0, thresh:5, belowThresh:["E_TOILET_BARRIERS"]))
        qs.append(q("E_TOILET_BARRIERS","EXCRETION","clinical",
            "What limits toileting independence?",
            type:.multiSelect, weight:1.0,
            options:["Mobility impairment reaching bathroom","Cannot transfer on/off toilet safely",
                     "Requires assistive device (raised seat, grab bars)","Requires physical assistance",
                     "Bathroom not accessible","Urgency prevents timely access"]))
        qs.append(q("E_INCONTINENCE","EXCRETION","clinical",
            "Does the participant experience urinary or bowel incontinence?",
            type:.yesNo, weight:2.0, ifYes:["E_INCONTINENCE_FREQ","E_INCONTINENCE_TYPE"]))
        qs.append(q("E_INCONTINENCE_FREQ","EXCRETION","clinical",
            "How frequently does incontinence occur?",
            type:.frequency, weight:1.5,
            options:["Rarely (occasional accidents)","Sometimes (weekly)",
                     "Often (daily)","Constant / requires full pad/diaper use"]))
        qs.append(q("E_INCONTINENCE_TYPE","EXCRETION","clinical",
            "Type of incontinence present:",
            type:.multiSelect, weight:1.0,
            options:["Urinary only","Bowel only","Both urinary and bowel",
                     "Stress incontinence","Urge incontinence","Functional incontinence"]))
        qs.append(q("E_SUPPLIES","EXCRETION","sdoh",
            "Does the participant lack access to incontinence supplies due to cost or availability?",
            type:.yesNo, weight:1.5, ifYes:["E_SUPPLIES_IMPACT"]))
        qs.append(q("E_SUPPLIES_IMPACT","EXCRETION","sdoh",
            "On a scale of 0–10, how severely does lack of supplies affect daily function and dignity?",
            type:.scale010, minL:"Minimal", maxL:"Severely impairs daily life", isHighBad:true, weight:1.5))
        qs.append(q("E_BATHROOM_ACCESS","EXCRETION","sdoh",
            "Is the bathroom fully accessible and safe for the participant's needs?",
            type:.yesNo, isHighBad:false, weight:1.0, ifNo:["E_BATHROOM_ISSUES"]))
        qs.append(q("E_BATHROOM_ISSUES","EXCRETION","sdoh",
            "What accessibility issues exist?",
            type:.multiSelect, weight:1.0,
            options:["No grab bars","Slippery floor / fall risk","Toilet too low",
                     "Narrow doorway","Bathroom on different floor","Shared bathroom (limited access)"]))
        qs.append(q("E_MH_COGNITION","EXCRETION","mh",
            "Do cognitive difficulties affect awareness of toileting needs or ability to manage toileting?",
            type:.yesNo, weight:1.0, ifYes:["E_MH_IMPACT"]))
        qs.append(q("E_MH_IMPACT","EXCRETION","mh",
            "On a scale of 0–10, how severely do cognitive/MH issues affect toileting?",
            type:.scale010, minL:"Minimal", maxL:"Complete unawareness", isHighBad:true, weight:1.0))
        qs.append(q("E_URGENCY_IMPACT","EXCRETION","clinical",
            "How much does urgency (feeling the need to rush to the bathroom) affect the participant's day-to-day activities or sleep?",
            sub:"0 = never / not at all, 10 = severely disrupts daily life and sleep every day.",
            type:.scale010, min:0, max:10, step:1, minL:"No impact", maxL:"Severely disrupts daily life and sleep",
            isHighBad:true, weight:1.5, thresh:4, belowThresh:["E_URGENCY_DETAIL"]))
        qs.append(q("E_URGENCY_DETAIL","EXCRETION","clinical",
            "How does urgency most affect the participant? (Select all that apply)",
            type:.multiSelect, weight:1.0,
            options:["Interrupts sleep / wakes the participant at night","Limits how far the participant can travel from a bathroom",
                     "Causes embarrassment or social avoidance","Leads to accidents before reaching the bathroom",
                     "Requires planning all outings around bathroom access"]))
        qs.append(q("E_BOWEL_MEDS_FREQ","EXCRETION","clinical",
            "How often does the participant take medication to control diarrhea or help with constipation?",
            sub:"Include both over-the-counter (Imodium, MiraLax) and prescribed medications.",
            type:.frequency, weight:1.0,
            options:["Never","Rarely (as needed, less than monthly)","Sometimes (a few times per month)",
                     "Often (weekly)","Daily or near-daily"]))
        qs.append(q("E_PRESCRIBED_BOWEL","EXCRETION","clinical",
            "Does the participant take any prescribed medications that affect urination or bowel movements?",
            sub:"Examples: diuretics (water pills), opioids, anticholinergics, or medications prescribed for bladder/bowel control.",
            type:.yesNo, weight:1.0, ifYes:["E_PRESCRIBED_BOWEL_DETAIL"]))
        qs.append(q("E_PRESCRIBED_BOWEL_DETAIL","EXCRETION","clinical",
            "How much do those medications affect the participant's daily toileting routine?",
            type:.scale010, min:0, max:10, step:1, minL:"Minimal effect", maxL:"Major disruption to daily routine",
            isHighBad:true, weight:1.0))

        // ACTIVITY
        qs.append(q("A_AMBULATION","ACTIVITY","clinical",
            "How independently can the participant walk inside and outside the home?",
            type:.scale010, minL:"Bedbound/Chairbound", maxL:"Walks freely",
            isHighBad:false, weight:2.0, thresh:5, belowThresh:["A_AMBULATION_AIDS"]))
        qs.append(q("A_AMBULATION_AIDS","ACTIVITY","clinical",
            "What aids or supports are used for ambulation?",
            type:.multiSelect, weight:1.0,
            options:["Cane","Walker / rollator","Manual wheelchair","Power wheelchair",
                     "Bedbound — cannot ambulate","Requires physical assistance of another person"]))
        qs.append(q("A_TRANSFERS","ACTIVITY","clinical",
            "How independently can the participant transfer (bed to chair, sitting to standing)?",
            type:.scale010, minL:"Requires full assistance", maxL:"Fully independent",
            isHighBad:false, weight:1.5))
        qs.append(q("A_FALLS","ACTIVITY","clinical",
            "In the past month, has the participant fallen or nearly fallen?",
            type:.yesNo, weight:1.5, ifYes:["A_FALLS_COUNT"]))
        qs.append(q("A_FALLS_COUNT","ACTIVITY","clinical",
            "How many times did the participant fall or nearly fall in the past month?",
            type:.count, min:0, max:10, step:1, minL:"0", maxL:"10+",
            isHighBad:true, weight:1.5))
        qs.append(q("A_PAIN_ACTIVITY","ACTIVITY","clinical",
            "In the past four weeks, has bodily pain limited physical activity or movement?",
            type:.yesNo, weight:1.5, ifYes:["A_PAIN_LEVEL","A_PAIN_INTERFERENCE"]))
        qs.append(q("A_PAIN_LEVEL","ACTIVITY","clinical",
            "On a scale of 0–10, how severe has the pain been on average?",
            sub:"0 = none, 10 = worst imaginable",
            type:.scale010, minL:"No pain", maxL:"Worst imaginable", isHighBad:true, weight:1.5))
        qs.append(q("A_PAIN_INTERFERENCE","ACTIVITY","clinical",
            "On a scale of 0–10, how much has pain interfered with day-to-day tasks?",
            sub:"0 = not at all, 10 = completely prevents activity",
            type:.scale010, minL:"Not at all", maxL:"Completely prevents activity", isHighBad:true, weight:1.5))
        qs.append(q("A_FATIGUE","ACTIVITY","clinical",
            "How much has fatigue limited physical activity in the past four weeks?",
            type:.scale010, minL:"No fatigue / no limit", maxL:"Too fatigued for any activity",
            isHighBad:true, weight:1.5))
        qs.append(q("A_IADL_SHOPPING","ACTIVITY","clinical",
            "How independently can the participant manage shopping and errands?",
            sub:"Grocery shopping, pharmacy runs, and other errands outside the home.",
            type:.scale010, min:0, max:10, step:1, minL:"Cannot shop at all", maxL:"Fully independent",
            isHighBad:false, weight:1.5))
        qs.append(q("A_IADL_FINANCES","ACTIVITY","clinical",
            "How independently can the participant manage finances and bills?",
            sub:"Paying bills, managing bank accounts, budgeting, and handling money.",
            type:.scale010, min:0, max:10, step:1, minL:"Cannot manage finances at all", maxL:"Fully independent",
            isHighBad:false, weight:1.5))
        qs.append(q("A_IADL_TRANSPORT","ACTIVITY","clinical",
            "How independently can the participant arrange and use transportation?",
            sub:"Driving, using public transit, scheduling rides, or getting to appointments.",
            type:.scale010, min:0, max:10, step:1, minL:"Cannot arrange transport at all", maxL:"Fully independent",
            isHighBad:false, weight:1.5))
        qs.append(q("A_IADL_HOUSEKEEPING","ACTIVITY","clinical",
            "How independently can the participant manage housekeeping and laundry?",
            sub:"Cleaning, vacuuming, dishes, and doing laundry.",
            type:.scale010, min:0, max:10, step:1, minL:"Cannot manage housekeeping at all", maxL:"Fully independent",
            isHighBad:false, weight:1.5))
        qs.append(q("A_ASSISTIVE_RELIANCE","ACTIVITY","clinical",
            "How much does the participant rely on assistive devices for mobility and daily safety?",
            sub:"Examples: cane, walker, grab bars, shower chair, wheelchair, hospital bed, stair lift.",
            type:.scale010, min:0, max:10, step:1, minL:"Do not use any assistive devices", maxL:"Completely dependent on devices for safe function",
            isHighBad:true, weight:1.0, thresh:3, belowThresh:["A_ASSISTIVE_DEVICES"]))
        qs.append(q("A_ASSISTIVE_DEVICES","ACTIVITY","clinical",
            "Which assistive devices does the participant use? (Select all that apply)",
            type:.multiSelect, weight:1.0,
            options:["Cane","Walker / rollator","Grab bars","Shower chair / bath bench",
                     "Manual wheelchair","Power wheelchair","Hospital bed","Stair lift",
                     "Home oxygen / CPAP","Other medical equipment"]))
        qs.append(q("A_TRANSPORT","ACTIVITY","sdoh",
            "Do transportation barriers limit ability to attend appointments or perform daily tasks?",
            type:.yesNo, weight:1.5, ifYes:["A_TRANSPORT_IMPACT"]))
        qs.append(q("A_TRANSPORT_IMPACT","ACTIVITY","sdoh",
            "On a scale of 0–10, how severely do transportation barriers limit activity?",
            type:.scale010, minL:"Minimal", maxL:"Cannot leave home", isHighBad:true, weight:1.5))
        qs.append(q("A_HOME_SAFETY","ACTIVITY","sdoh",
            "Is the participant's home environment safe and accessible for their mobility level?",
            type:.yesNo, isHighBad:false, weight:1.0, ifNo:["A_HOME_HAZARDS"]))
        qs.append(q("A_HOME_HAZARDS","ACTIVITY","sdoh",
            "What home safety hazards are present?",
            type:.multiSelect, weight:1.0,
            options:["Clutter / fall hazards","No grab bars","Stairs without railing",
                     "Poor lighting","Unsafe neighborhood","No emergency call system"]))
        qs.append(q("A_MH_ACTIVITY","ACTIVITY","mh",
            "How much has emotional health or mood reduced the participant's motivation for daily activities in the past two weeks?",
            sub:"0 = not at all affected, 10 = completely unable to engage in daily activities due to mood.",
            type:.scale010, min:0, max:10, step:1, minL:"No impact on motivation", maxL:"Cannot engage due to mood",
            isHighBad:true, weight:1.5))

        // TREATMENT
        qs.append(q("T_ART_TAKING","TREATMENT","clinical",
            "Is the participant currently taking HIV antiretroviral therapy (ART) as prescribed?",
            type:.yesNo, isHighBad:false, weight:2.5,
            ifYes:["T_ART_ADHERENCE","T_ART_MISSED"],
            ifNo:["T_ART_REASON"]))
        qs.append(q("T_ART_ADHERENCE","TREATMENT","clinical",
            "On a scale of 0–10, how consistently does the participant take ART?",
            sub:"0 = almost never, 10 = every dose as prescribed",
            type:.scale010, minL:"Almost never", maxL:"Every dose as prescribed",
            isHighBad:false, weight:2.0, thresh:7, belowThresh:["T_ART_BARRIERS"]))
        qs.append(q("T_ART_MISSED","TREATMENT","clinical",
            "In the past 30 days, how many ART doses has the participant missed?",
            sub:"A rough estimate is fine.",
            type:.count, min:0, max:30, step:1, minL:"None missed", maxL:"30 (all)",
            isHighBad:true, weight:1.5))
        qs.append(q("T_ART_REASON","TREATMENT","clinical",
            "Why is the participant not taking ART?",
            type:.multiSelect, weight:2.0,
            options:["Side effects / intolerance","Forgot / disorganized","Cannot afford medications",
                     "Cannot access pharmacy","Feels better / doesn't think they need it",
                     "Substance use interfering","Depression / doesn't care","Recently diagnosed / not yet started"]))
        qs.append(q("T_ART_BARRIERS","TREATMENT","clinical",
            "What are the main barriers to consistent ART adherence?",
            type:.multiSelect, weight:1.5,
            options:["Side effects","Complex regimen / timing","Forgetting doses",
                     "Running out of medications","Pharmacy access issues",
                     "Lack of routine / unstable housing","Substance use",
                     "Depression or mental health","Stigma / concealment from others"]))
        qs.append(q("T_REGIMEN_COMPLEXITY","TREATMENT","clinical",
            "How difficult is it to manage the participant's full medication regimen?",
            sub:"Consider timing, side effects, and number of medications.",
            type:.scale010, minL:"Very easy / simple", maxL:"Extremely difficult / complex",
            isHighBad:true, weight:1.5, thresh:5, belowThresh:["T_REGIMEN_DETAIL"]))
        qs.append(q("T_REGIMEN_DETAIL","TREATMENT","clinical",
            "What makes the regimen difficult to manage?",
            type:.multiSelect, weight:1.0,
            options:["Many medications (polypharmacy)","Complex timing (multiple times/day)",
                     "Significant side effects","Drug interactions","Requires food or fasting",
                     "Requires refrigeration","High pill burden"]))
        qs.append(q("T_APPOINTMENTS","TREATMENT","clinical",
            "How consistently does the participant attend HIV specialist and primary care appointments?",
            type:.scale010, minL:"Never attends", maxL:"Attends all appointments",
            isHighBad:false, weight:1.5, thresh:7, belowThresh:["T_APPT_BARRIERS"]))
        qs.append(q("T_APPT_BARRIERS","TREATMENT","clinical",
            "What prevents consistent appointment attendance?",
            type:.multiSelect, weight:1.0,
            options:["Transportation","Work or caregiving responsibilities","Mental health / anxiety",
                     "Forgetting appointments","Fear of diagnosis / stigma",
                     "Poor relationship with provider","Financial barriers","Cannot make appointments independently"]))
        qs.append(q("T_UNDERSTANDING","TREATMENT","clinical",
            "How well does the participant understand their HIV condition, treatment plan, and medications?",
            type:.scale010, minL:"Little to no understanding", maxL:"Full understanding",
            isHighBad:false, weight:1.0))
        qs.append(q("T_MED_COST","TREATMENT","sdoh",
            "Do medication costs, insurance issues, or pharmacy access limit the ability to get medications?",
            type:.yesNo, weight:1.5, ifYes:["T_MED_COST_IMPACT"]))
        qs.append(q("T_MED_COST_IMPACT","TREATMENT","sdoh",
            "On a scale of 0–10, how severely do these access barriers affect medication adherence?",
            type:.scale010, minL:"Minimal", maxL:"Cannot access medications", isHighBad:true, weight:1.5))
        qs.append(q("T_HOUSING_MED","TREATMENT","sdoh",
            "Does housing instability or lack of safe storage affect medication adherence?",
            type:.yesNo, weight:1.5, ifYes:["T_HOUSING_MED_IMPACT"]))
        qs.append(q("T_HOUSING_MED_IMPACT","TREATMENT","sdoh",
            "On a scale of 0–10, how severely does housing instability affect medication adherence?",
            type:.scale010, minL:"Minimal", maxL:"Prevents adherence entirely", isHighBad:true, weight:1.5))
        qs.append(q("T_SUD_MED","TREATMENT","mh",
            "Does substance use (alcohol, drugs) interfere with taking medications consistently?",
            type:.yesNo, weight:1.5, ifYes:["T_SUD_IMPACT"]))
        qs.append(q("T_SUD_IMPACT","TREATMENT","mh",
            "On a scale of 0–10, how much does substance use interfere with medication adherence?",
            type:.scale010, minL:"Minimal interference", maxL:"Prevents adherence", isHighBad:true, weight:1.5))
        qs.append(q("T_MH_MED","TREATMENT","mh",
            "Does depression, anxiety, or low motivation interfere with adhering to the treatment plan?",
            type:.yesNo, weight:1.0, ifYes:["T_MH_IMPACT"]))
        qs.append(q("T_MH_IMPACT","TREATMENT","mh",
            "On a scale of 0–10, how much does mental health interfere with treatment adherence?",
            type:.scale010, minL:"Minimal", maxL:"Unable to adhere due to MH", isHighBad:true, weight:1.0))
        qs.append(q("T_ED_VISITS","TREATMENT","clinical",
            "How many times has the participant visited the Emergency Department in the past 12 months?",
            sub:"Include all ER/ED visits for any reason.",
            type:.count, min:0, max:10, step:1, minL:"0 visits", maxL:"10+ visits",
            isHighBad:true, weight:1.5))
        qs.append(q("T_PROACTIVE_CARE","TREATMENT","clinical",
            "How much do you agree with this statement: \"I don't wait for my doctor to contact me for check-ups and routine lab work — I am proactive in scheduling my own appointments.\"",
            sub:"0 = strongly disagree, 10 = strongly agree.",
            type:.scale010, min:0, max:10, step:1, minL:"Strongly disagree (never proactive)", maxL:"Strongly agree (always proactive)",
            isHighBad:false, weight:1.5))
        qs.append(q("T_APPT_AWARENESS","TREATMENT","clinical",
            "How much do you agree with this statement: \"I can easily tell you all my upcoming medical and behavioral health appointments within the next 30 days.\"",
            sub:"0 = strongly disagree, 10 = strongly agree.",
            type:.scale010, min:0, max:10, step:1, minL:"Strongly disagree (unaware of appointments)", maxL:"Strongly agree (knows all appointments)",
            isHighBad:false, weight:1.5))

        return qs
    }
}

extension CFAWizardQuestion {
    var readableResponse: String {
        switch answerType {
        case .yesNo:
            guard let value = answer.yesNo else { return "Not answered" }
            return value ? "Yes" : "No"
        case .scale010, .scale15, .count:
            guard let value = answer.numericValue else { return "Not answered" }
            if scaleStep >= 1 {
                return "\(Int(value)) / \(Int(scaleMax))"
            }
            return String(format: "%.1f / %.0f", value, scaleMax)
        case .frequency:
            return answer.selectedOptions.first ?? "Not answered"
        case .multiSelect:
            return answer.selectedOptions.isEmpty ? "Not answered" : answer.selectedOptions.joined(separator: ", ")
        case .freeText:
            return answer.text.isEmpty ? "Not answered" : answer.text
        }
    }
}

extension CFAAssessmentV3 {
    func answeredQuestions(for domainID: String) -> [CFAWizardQuestion] {
        questions.filter { $0.domain == domainID && $0.answer.isAnswered }
    }

    func narrativeSummary(for domainID: String) -> String {
        guard let result = domainResults.first(where: { $0.id == domainID }) else { return "" }
        return result.displayNarrative.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension Double { func rounded(toPlaces p: Int) -> Double { let d = pow(10.0, Double(p)); return (self * d).rounded() / d } }

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Scoring Engine V3
// ─────────────────────────────────────────────────────────────────────────────

struct CFAScoringEngineV3 {

    static func score(domain: String, questions: [CFAWizardQuestion],
                      assessment: AssessmentRecord?, participant: Participant?,
                      presentation: CFAObjectivePresentationV3,
                      domainObjectiveFindings: String = "") -> (score: Int, bullets: [String], narrative: String) {
        var bullets = [String]()
        var score = 11
        let domainQs = questions.filter { $0.domain == domain && $0.answer.isAnswered }

        // Wizard questions: all answered scalar, yes/no, count, and frequency items
        // contribute through a weighted average impairment baseline. Multi-select and
        // free-text follow-ups do not create numeric impairment on their own; they
        // instead provide context and trigger severity bullets when critical options are selected.
        var weightedImpairmentTotal = 0.0
        var totalWeight = 0.0
        for q in domainQs {
            guard let imp = q.impairmentScore else { continue }
            let weightedImp = imp * q.weight
            weightedImpairmentTotal += weightedImp
            totalWeight += q.weight

            let severity: String?
            if weightedImp >= 0.85 { severity = "Critical impairment" }
            else if weightedImp >= 0.65 { severity = "Severe impairment" }
            else if weightedImp >= 0.45 { severity = "Moderate impairment" }
            else if weightedImp >= 0.25 { severity = "Mild impairment" }
            else { severity = nil }

            if let severity {
                bullets.append("\(q.text) Response: \(fa(q)). \(severity).")
            }
        }

        if totalWeight > 0 {
            let avgImpairment = weightedImpairmentTotal / totalWeight
            score = scoreFromAverageImpairment(avgImpairment)
        }

        // Multi-select critical flags
        for q in domainQs where q.answerType == .multiSelect {
            let opts = q.answer.selectedOptions
            if opts.contains("Bedbound — cannot ambulate") || opts.contains("Cannot manage at all") {
                score = min(score, 1); bullets.append("Wizard: Participant is bedbound or cannot manage at all.")
            }
            if opts.contains("Requires physical assistance of another person") { score = min(score, 3); bullets.append("Wizard: Requires physical assistance of another person.") }
            if opts.contains("Cachexia / wasting") { score = min(score, 3); bullets.append("Wizard: Cachexia/wasting noted.") }
            if opts.contains("Constant / requires full pad/diaper use") { score = min(score, 3); bullets.append("Wizard: Constant incontinence requiring pad/diaper.") }
            // ED visit scoring
        }
        // Special scoring: ED visits
        for q in domainQs where q.id == "T_ED_VISITS" {
            if let v = q.answer.numericValue {
                if v >= 4 { score = min(score, 3); bullets.append("Wizard: \(Int(v)) ED visits in past year — high utilization, poor care engagement.") }
                else if v >= 2 { score = min(score, 5); bullets.append("Wizard: \(Int(v)) ED visits in past year — moderate utilization concern.") }
                else if v >= 1 { score = min(score, 7); bullets.append("Wizard: \(Int(v)) ED visit(s) in past year — possible care gap.") }
            }
        }
        // Special scoring: IADL subscores — if 3+ out of 4 are impaired, flag
        let iadlIDs = ["A_IADL_SHOPPING","A_IADL_FINANCES","A_IADL_TRANSPORT","A_IADL_HOUSEKEEPING"]
        let iadlScores = domainQs.filter { iadlIDs.contains($0.id) }.compactMap { q -> Double? in
            guard let v = q.answer.numericValue else { return nil }
            return (10 - v) / 10   // convert to impairment 0–1
        }
        if iadlScores.count >= 3 {
            let avgIADL = iadlScores.reduce(0,+) / Double(iadlScores.count)
            if avgIADL > 0.7 { score = min(score, 3); bullets.append("Wizard: Severely impaired across multiple IADL domains (avg impairment \(Int(avgIADL*100))%).") }
            else if avgIADL > 0.5 { score = min(score, 5); bullets.append("Wizard: Moderately impaired across multiple IADL domains.") }
            else if avgIADL > 0.3 { score = min(score, 7); bullets.append("Wizard: Mild-moderate IADL impairment across domains.") }
        }

        // Scales
        if let a = assessment {
            for (s, b) in scaleBullets(domain: domain, scales: a.scales, fn: a.functionalStatus) {
                score = min(score, s); bullets.append(b)
            }
            for (s, b) in medicalBullets(domain: domain, assessment: a) {
                score = min(score, s); bullets.append(b)
            }
        }
        if let p = participant {
            for (s, b) in medicationBullets(domain: domain, participant: p) {
                score = min(score, s); bullets.append(b)
            }
        }
        for (s, b) in presentationBullets(domain: domain, presentation: presentation) {
            score = min(score, s); bullets.append(b)
        }

        if bullets.isEmpty { bullets.append("No significant impairments identified from available data. Independent function assumed.") }

        let narrative = buildNarrative(domain: domain, score: score, bullets: bullets, questions: domainQs, presentation: presentation, domainObjectiveFindings: domainObjectiveFindings)
        return (max(1, score), bullets, narrative)
    }

    private static func scoreFromAverageImpairment(_ value: Double) -> Int {
        switch value {
        case ..<0.12: return 11      // essentially independent
        case ..<0.35: return 7       // mild / intermittent limitation
        case ..<0.60: return 5       // moderate support need
        case ..<0.85: return 3       // considerable assistance needed
        default: return 1            // total / near-total dependence
        }
    }

    private static func fa(_ q: CFAWizardQuestion) -> String {
        switch q.answerType {
        case .yesNo: return q.answer.yesNo == true ? "Yes" : "No"
        case .scale010, .count, .scale15:
            if let v = q.answer.numericValue { return q.scaleStep >= 1 ? "\(Int(v))/\(Int(q.scaleMax))" : String(format: "%.1f/%.0f", v, q.scaleMax) }
            return "—"
        case .frequency: return q.answer.selectedOptions.first ?? "—"
        case .multiSelect: return q.answer.selectedOptions.prefix(2).joined(separator: ", ")
        case .freeText: return q.answer.text.prefix(30).description
        }
    }

    static func scaleBullets(domain: String, scales: ClinicalScales, fn: FunctionalStatus?) -> [(Int, String)] {
        var out = [(Int, String)]()
        let katz = scales.katzCompleted ? scales.katz : nil
        let lawton = scales.lawtonCompleted ? scales.lawton : nil
        let phq9 = scales.phq9Completed ? scales.phq9 : nil
        let gad7 = scales.gad7Completed ? scales.gad7 : nil
        let pam = scales.pam13Completed ? scales.pam13 : nil
        let sdoh = scales.sdohCompleted ? scales.sdoh : nil
        let sf = scales.sf36Completed ? scales.sf36 : nil

        switch domain {
        case "NUTRITION":
            if katz?.feeding == 0 { out.append((3, "Katz ADL: Dependent in feeding.")) }
            if fn?.adlNeeds.contains("Eating") == true { out.append((3, "Intake ADL: Assistance needed for eating.")) }
            if lawton?.foodPreparation == 0 { out.append((5, "Lawton IADL: Needs meals prepared/served.")) }
            if lawton?.shopping == 0 { out.append((7, "Lawton IADL: Cannot shop independently.")) }
            if sdoh?.worriedFood == true || sdoh?.foodNotLast == true { out.append((5, "SDOH: Food insecurity reported.")) }
            if let p = phq9, p.total >= 10 { out.append((7, "PHQ-9 \(p.total): Depression may affect nutritional self-care.")) }
            if let s = sf, s.gh >= 0 && s.gh < 40 { out.append((5, "SF-36 General Health \(s.gh)/100: Poor self-rated health — nutritional vulnerability.")) }
            if let s = sf, s.vt >= 0 && s.vt < 35 { out.append((7, "SF-36 Vitality \(s.vt)/100: Severe fatigue likely limits meal preparation.")) }
        case "HYGIENE":
            if katz?.bathing == 0 && katz?.dressing == 0 { out.append((3, "Katz ADL: Dependent in both bathing and dressing.")) }
            else if katz?.bathing == 0 { out.append((5, "Katz ADL: Dependent in bathing.")) }
            else if katz?.dressing == 0 { out.append((5, "Katz ADL: Dependent in dressing.")) }
            if fn?.adlNeeds.contains("Bathing") == true { out.append((5, "Intake ADL: Assistance needed for bathing.")) }
            if fn?.adlNeeds.contains("Dressing") == true { out.append((5, "Intake ADL: Assistance needed for dressing.")) }
            if sdoh?.utilityShutoff == true { out.append((5, "SDOH: Utility shutoff risk — affects hygiene access.")) }
            if let p = phq9, p.total >= 10 { out.append((7, "PHQ-9 \(p.total): MH symptoms may reduce hygiene motivation.")) }
            if let s = sf, s.bp >= 0 && s.bp < 35 { out.append((7, "SF-36 Bodily Pain \(s.bp)/100: Pain may limit hygiene performance.")) }
            if let s = sf, s.rp >= 0 && s.rp < 30 { out.append((5, "SF-36 Role-Physical \(s.rp)/100: Severe physical role limitations affect self-care.")) }
        case "EXCRETION":
            if katz?.continence == 0 { out.append((3, "Katz ADL: Dependent in continence.")) }
            if katz?.toileting == 0 { out.append((5, "Katz ADL: Dependent in toileting.")) }
            if fn?.adlNeeds.contains("Continence") == true { out.append((3, "Intake ADL: Assistance needed for continence.")) }
            if fn?.adlNeeds.contains("Toileting") == true { out.append((5, "Intake ADL: Assistance needed for toileting.")) }
            if let s = sf, s.bp >= 0 && s.bp < 30 { out.append((5, "SF-36 Bodily Pain \(s.bp)/100: Severe pain limits timely toileting.")) }
        case "ACTIVITY":
            if katz?.transferring == 0 { out.append((3, "Katz ADL: Dependent in transfers.")) }
            if fn?.adlNeeds.contains("Transferring") == true { out.append((3, "Intake ADL: Assistance needed for transfers.")) }
            switch fn?.mobilityStatus {
            case "Bedbound": out.append((1, "Intake mobility: Bedbound."))
            case "Uses Wheelchair": out.append((5, "Intake mobility: Uses wheelchair."))
            case "Uses Cane/Walker": out.append((7, "Intake mobility: Uses cane or walker."))
            default: break
            }
            if let l = lawton {
                let dep = l.dependentDomains.count
                if dep >= 4 { out.append((3, "Lawton IADL: Dependent in \(dep)/8 domains.")) }
                else if dep >= 2 { out.append((5, "Lawton IADL: Dependent in \(l.dependentDomains.joined(separator: ", ")).")) }
                else if dep == 1 { out.append((7, "Lawton IADL: Dependent in \(l.dependentDomains[0]).")) }
            }
            if sdoh?.transportBarrier == true { out.append((7, "SDOH: Transportation barriers limit community access.")) }
            if let p = phq9, p.total >= 10 { out.append((7, "PHQ-9 \(p.total): MH may reduce activity participation.")) }
            if let g = gad7, g.total >= 10 { out.append((7, "GAD-7 \(g.total): Anxiety may restrict activity range.")) }
            if let s = sf {
                if s.pf >= 0 && s.pf < 25 { out.append((3, "SF-36 Physical Functioning \(s.pf)/100: Very severely limited.")) }
                else if s.pf >= 0 && s.pf < 50 { out.append((5, "SF-36 Physical Functioning \(s.pf)/100: Significantly limited.")) }
                else if s.pf >= 0 && s.pf < 70 { out.append((7, "SF-36 Physical Functioning \(s.pf)/100: Moderately limited.")) }
                if s.bp >= 0 && s.bp < 30 { out.append((5, "SF-36 Bodily Pain \(s.bp)/100: Severe pain restricts activity.")) }
                if s.vt >= 0 && s.vt < 25 { out.append((5, "SF-36 Vitality \(s.vt)/100: Severe fatigue limits activity.")) }
            }
        case "TREATMENT":
            if let p = pam {
                if p.activationLevel == 1 { out.append((5, "PAM-13 Level 1 (\(p.pamScore)/100): Disengaged from self-management.")) }
                else if p.activationLevel == 2 { out.append((7, "PAM-13 Level 2 (\(p.pamScore)/100): Becoming aware but lacks confidence.")) }
            }
            if lawton?.medications == 0 { out.append((3, "Lawton IADL: Not capable of managing own medications.")) }
            if fn?.iadlNeeds.contains("Medication Management") == true { out.append((5, "Intake IADL: Assistance needed with medication management.")) }
            if let p = phq9 {
                if p.total >= 15 { out.append((5, "PHQ-9 \(p.total): Severe depression — high non-adherence risk.")) }
                else if p.total >= 10 { out.append((7, "PHQ-9 \(p.total): Moderate depression — adherence at risk.")) }
            }
            if let s = sf {
                if s.mh >= 0 && s.mh < 30 { out.append((5, "SF-36 Mental Health \(s.mh)/100: Severely poor MH — high adherence risk.")) }
                else if s.mh >= 0 && s.mh < 50 { out.append((7, "SF-36 Mental Health \(s.mh)/100: Below-average MH may affect adherence.")) }
            }
        default: break
        }
        return out
    }

    static func medicalBullets(domain: String, assessment: AssessmentRecord) -> [(Int, String)] {
        var out = [(Int, String)]()
        func dx(_ sys: String) -> [String] {
            assessment.medicalHistory.systems.first(where: { $0.systemName == sys })?
                .diagnoses.filter { $0.status == "Active" || $0.status == "Active & Historical" }
                .map { $0.name } ?? []
        }
        switch domain {
        case "NUTRITION":
            for d in ["Crohn's Disease","Ulcerative Colitis","Pancreatitis","Esophageal Varices"] where dx("GASTROINTESTINAL").contains(d) {
                out.append((5, "Active dx: \(d) — impacts nutritional intake."))
            }
            let endo = dx("ENDOCRINE/METABOLIC")
            if endo.contains(where: { $0.lowercased().contains("diabetes") }) {
                out.append((7, "Active dx: Diabetes — requires dietary management."))
            }
        case "HYGIENE":
            for d in ["Stroke/CVA","Parkinson's Disease","Multiple Sclerosis","HIV-Associated Neurocognitive Disorder"] where dx("NEUROLOGICAL").contains(d) {
                out.append((5, "Active neuro dx: \(d) — affects self-care."))
            }
            for d in ["Rheumatoid Arthritis","Lupus (SLE)","Avascular Necrosis","Osteoarthritis","Fibromyalgia"] where dx("MUSCULOSKELETAL").contains(d) {
                out.append((7, "Active MSK dx: \(d) — may limit ADL performance."))
            }
        case "EXCRETION":
            for d in ["Neurogenic Bladder","Urinary Incontinence"] where dx("RENAL/UROLOGICAL").contains(d) {
                out.append((5, "Active dx: \(d)."))
            }
            if dx("RENAL/UROLOGICAL").contains("End-Stage Renal Disease (ESRD)") {
                out.append((5, "Active ESRD — complex urological management."))
            }
        case "ACTIVITY":
            for d in ["Stroke/CVA","Parkinson's Disease","HIV-Associated Neurocognitive Disorder","Multiple Sclerosis"] where dx("NEUROLOGICAL").contains(d) {
                out.append((5, "Active neuro dx: \(d) — affects mobility."))
            }
            for d in ["Osteoarthritis","Rheumatoid Arthritis","Avascular Necrosis","Osteoporosis","Fracture History"] where dx("MUSCULOSKELETAL").contains(d) {
                out.append((7, "Active MSK dx: \(d) — limits physical activity."))
            }
        case "TREATMENT":
            for d in ["Major Depressive Disorder","Bipolar Disorder","Schizophrenia","Opioid Use Disorder","Substance Use Disorder"] where dx("PSYCHIATRIC/MENTAL HEALTH").contains(d) {
                out.append((7, "Active psychiatric/SUD dx: \(d) — increases non-adherence risk."))
            }
            if assessment.hivInfo.virallySuppressed == "No" { out.append((5, "Not virally suppressed — ART adherence concern.")) }
            if !assessment.hivInfo.onART { out.append((5, "Not currently on ART — engagement concern.")) }
        default: break
        }
        return out
    }

    static func medicationBullets(domain: String, participant: Participant) -> [(Int, String)] {
        var out = [(Int, String)]()
        let meds = participant.medications.filter { $0.isActive }
        let names = meds.map { $0.name.lowercased() }
        switch domain {
        case "TREATMENT":
            let c = meds.count
            if c >= 10 { out.append((5, "Polypharmacy: \(c) active medications — significantly complex regimen.")) }
            else if c >= 6 { out.append((7, "Polypharmacy: \(c) active medications — moderately complex regimen.")) }
            let artCount = meds.filter { $0.isART }.count
            if artCount >= 2 { out.append((7, "Multiple ART agents (\(artCount)) — complex adherence requirements.")) }
            if names.contains(where: { $0.contains("cabenuva") || $0.contains("lenacapavir") }) {
                out.append((7, "Injectable long-acting ART — adherence to injection schedule is critical."))
            }
        case "ACTIVITY":
            let sedating = ["opioid","morphine","oxycodone","hydrocodone","methadone","diazepam","lorazepam","clonazepam","alprazolam","quetiapine","olanzapine","trazodone","gabapentin","pregabalin"]
            if names.contains(where: { n in sedating.contains(where: { n.contains($0) }) }) {
                out.append((7, "Sedating medications in regimen — may reduce activity tolerance and increase fall risk."))
            }
        case "EXCRETION":
            if names.contains(where: { $0.contains("furosemide") || $0.contains("lasix") || $0.contains("torsemide") || $0.contains("bumetanide") }) {
                out.append((7, "Loop diuretic use — increases urinary frequency and urgency."))
            }
        case "NUTRITION":
            if names.contains(where: { $0.contains("megace") || $0.contains("megestrol") || $0.contains("marinol") || $0.contains("dronabinol") }) {
                out.append((7, "Appetite stimulant prescribed — indicates prior concern about nutritional intake."))
            }
        default: break
        }
        return out
    }

    static func presentationBullets(domain: String, presentation: CFAObjectivePresentationV3) -> [(Int, String)] {
        var out = [(Int, String)]()
        switch domain {
        case "HYGIENE":
            if presentation.appearanceNeat == false { out.append((5, "Objective: Participant appeared unkempt/disheveled at contact.")) }
            if presentation.odorPresent { out.append((5, "Objective: Body odor noted during contact.")) }
            if presentation.visibleSkinIssues { out.append((5, "Objective: Skin concern noted — \(presentation.skinIssueDetail).")) }
        case "NUTRITION":
            if presentation.weightChangeObserved && presentation.weightChangeTrend == "Loss" {
                out.append((5, "Objective: Apparent weight loss noted at contact."))
            }
        case "ACTIVITY":
            if presentation.ambulates == false { out.append((5, "Objective: Ambulation impaired or requiring assistance.")) }
            if presentation.usesAssistiveDevice { out.append((7, "Objective: Uses \(presentation.assistiveDeviceDetail).")) }
            if presentation.breathingLabored { out.append((7, "Objective: Labored breathing — may limit exertion.")) }
            if presentation.edemaObserved { out.append((7, "Objective: Edema noted — \(presentation.edemaDetail).")) }
            if presentation.distressObserved { out.append((5, "Objective: Signs of distress — \(presentation.distressDetail).")) }
        case "TREATMENT":
            if presentation.memoryIssuesObserved { out.append((7, "Objective: Memory difficulties noted — medication management at risk.")) }
            if presentation.confusedAppears { out.append((5, "Objective: Appeared confused — medication management capacity in question.")) }
            if presentation.affectDepressed { out.append((7, "Objective: Depressed affect noted — adherence risk.")) }
        default: break
        }
        return out
    }


    private static func buildNarrative(domain: String, score: Int, bullets: [String],
                                        questions: [CFAWizardQuestion],
                                        presentation: CFAObjectivePresentationV3,
                                        domainObjectiveFindings: String = "") -> String {
        let label = ["NUTRITION":"Nutrition","HYGIENE":"Hygiene & Personal Care",
                     "EXCRETION":"Excretion","ACTIVITY":"Activity & Mobility",
                     "TREATMENT":"Treatment & Medication"][domain] ?? domain

        let scoredEvidence = normalizedScoringBullets(bullets)
        let baseline = baselineFunctionSentence(for: domain, questions: questions)
        let barriers = barrierSummarySentence(for: domain, primaryBullets: scoredEvidence.primary, questions: questions)
        let strengths = strengthsSentence(for: domain, score: score, questions: questions)
        let rationale = scoreRationaleSentence(label: label, score: score)

        var paragraphs = [String]()
        if !baseline.isEmpty { paragraphs.append("Baseline function: " + baseline) }
        if !barriers.isEmpty { paragraphs.append("Barriers / risks: " + barriers) }
        if !strengths.isEmpty { paragraphs.append("Supports / strengths: " + strengths) }
        paragraphs.append("Score rationale: " + rationale)

        if let objectiveSentence = objectiveSupportSentence(for: domain, presentation: presentation, customObjectiveFindings: domainObjectiveFindings) {
            paragraphs.append(objectiveSentence)
        }

        return paragraphs.joined(separator: "\n\n")
    }

    private static func baselineFunctionSentence(for domain: String, questions: [CFAWizardQuestion]) -> String {
        let independentItems = questions.compactMap { q -> String? in
            guard q.answer.isAnswered, let imp = q.impairmentScore, imp <= 0.2 else { return nil }
            let stem = normalizedQuestionStem(q.text)
            if stem.contains("walk") || stem.contains("transfer") { return "mobility and transfers are largely preserved" }
            if stem.contains("bathe") || stem.contains("dress") { return "the participant remains largely independent with personal care" }
            if stem.contains("toilet") { return "toileting remains largely independent" }
            if stem.contains("prepare meals") || stem.contains("shop") { return "basic meal planning and food access skills are generally intact" }
            if stem.contains("appointments") || stem.contains("treatment") { return "the participant demonstrates meaningful engagement with treatment tasks" }
            return nil
        }
        let unique = Array(Set(independentItems))
        return unique.isEmpty ? "Assessment findings show mixed functional capacity across this domain." : joinAsClinicalSentence(unique) + "."
    }

    private static func barrierSummarySentence(for domain: String, primaryBullets: [String], questions: [CFAWizardQuestion]) -> String {
        let cleaned = primaryBullets.prefix(4).map { bullet in
            bullet
                .replacingOccurrences(of: "Response:", with: "with")
                .replacingOccurrences(of: "Critical impairment.", with: "significant impact")
                .replacingOccurrences(of: "Severe impairment.", with: "substantial impact")
                .replacingOccurrences(of: "Moderate impairment.", with: "moderate impact")
                .replacingOccurrences(of: "Mild impairment.", with: "mild impact")
        }
        if !cleaned.isEmpty {
            return joinAsClinicalSentence(Array(cleaned)) + "."
        }
        return "No major barriers were identified during this assessment."
    }

    private static func strengthsSentence(for domain: String, score: Int, questions: [CFAWizardQuestion]) -> String {
        var items = [String]()
        if score >= 7 {
            items.append("the participant retains meaningful day-to-day functional capacity")
        }
        if questions.contains(where: { $0.answer.isAnswered && $0.answerType == .yesNo && $0.answer.yesNo == false }) {
            items.append("the participant reports several protective factors and absence of additional high-risk barriers")
        }
        if items.isEmpty {
            items.append("ongoing nursing oversight and targeted support can help maintain current function and reduce risk")
        }
        return joinAsClinicalSentence(items) + "."
    }

    private static func scoreRationaleSentence(label: String, score: Int) -> String {
        switch score {
        case 11:
            return "Current findings support a score of 11/11 in the \(label) domain, reflecting independence with no clinically significant need for assistance."
        case 7:
            return "Current findings support a score of 7/11 in the \(label) domain, reflecting largely preserved function with intermittent support, cueing, or monitoring needs."
        case 5:
            return "Current findings support a score of 5/11 in the \(label) domain, reflecting ongoing functional barriers that warrant regular nursing oversight and supportive intervention."
        case 3:
            return "Current findings support a score of 3/11 in the \(label) domain, reflecting substantial impairment and a consistent need for hands-on support."
        default:
            return "Current findings support a score of 1/11 in the \(label) domain, reflecting inability to safely manage this domain without full assistance."
        }
    }

    private static func narrativeEvidenceSentences(for questions: [CFAWizardQuestion]) -> [String] {
        questions.compactMap { question in
            guard question.answer.isAnswered else { return nil }
            let response = question.readableResponse.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !response.isEmpty, response != "Not answered" else { return nil }

            switch question.answerType {
            case .yesNo:
                guard let yes = question.answer.yesNo else { return nil }
                let stem = normalizedQuestionStem(question.text)
                return yes ? "the participant reports \(stem)" : "the participant denies \(stem)"
            case .scale010, .scale15, .count:
                let stem = normalizedQuestionStem(question.text)
                return "\(stem) is rated as \(response)"
            case .frequency:
                let stem = normalizedQuestionStem(question.text)
                return "\(stem) occurs \(response.lowercased())"
            case .multiSelect:
                let picked = question.answer.selectedOptions
                guard !picked.isEmpty else { return nil }
                if picked.count == 1 {
                    return "the participant identifies \(picked[0].lowercased()) in relation to \(normalizedQuestionStem(question.text))"
                }
                return "the participant identifies the following in relation to \(normalizedQuestionStem(question.text)): \(picked.joined(separator: ", "))"
            case .freeText:
                let text = question.answer.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                return "additional assessment detail notes: \(text)"
            }
        }
    }

    private static func normalizedQuestionStem(_ text: String) -> String {
        var stem = text
            .replacingOccurrences(of: "Does the participant ", with: "")
            .replacingOccurrences(of: "Is the participant ", with: "")
            .replacingOccurrences(of: "Can the participant ", with: "")
            .replacingOccurrences(of: "Has the participant ", with: "")
            .replacingOccurrences(of: "How often does the participant ", with: "")
            .replacingOccurrences(of: "How many ", with: "")
        stem = stem.trimmingCharacters(in: .whitespacesAndNewlines)
        if stem.hasSuffix("?") { stem.removeLast() }
        return stem.isEmpty ? "the assessed item" : stem.prefix(1).lowercased() + stem.dropFirst()
    }

    private static func normalizedScoringBullets(_ bullets: [String]) -> (primary: [String], secondary: [String]) {
        let cleaned = bullets.map { bullet -> String in
            bullet
                .replacingOccurrences(of: "Wizard: ", with: "")
                .replacingOccurrences(of: "Objective: ", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }

        let primary = cleaned.filter {
            !$0.hasPrefix("PHQ") && !$0.hasPrefix("GAD") && !$0.hasPrefix("PAM") &&
            !$0.hasPrefix("SF-36") && !$0.hasPrefix("SDOH") && !$0.hasPrefix("Polypharmacy") &&
            !$0.hasPrefix("Multiple ART") && !$0.hasPrefix("Sedating") && !$0.hasPrefix("Loop") &&
            !$0.hasPrefix("Appetite") && !$0.hasPrefix("Injectable")
        }
        let secondary = cleaned.filter { !primary.contains($0) }
        return (dedupe(primary), dedupe(secondary))
    }

    private static func objectiveSupportSentence(for domain: String,
                                               presentation: CFAObjectivePresentationV3,
                                               customObjectiveFindings: String = "") -> String? {
        let custom = customObjectiveFindings.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            return "Objective findings: " + custom
        }
        guard presentation.hasContent else { return nil }
        var items = [String]()

        if let neat = presentation.appearanceNeat {
            items.append(neat ? "the participant appeared neat and groomed" : "the participant appeared unkempt or disheveled")
        }
        if presentation.odorPresent && domain == "HYGIENE" {
            items.append("body odor was noted during contact")
        }
        if let clothingAppropriate = presentation.clothingAppropriate, domain == "HYGIENE" {
            items.append(clothingAppropriate ? "clothing was appropriate to the setting" : "clothing appeared inappropriate to the setting")
        }
        if presentation.visibleSkinIssues && !presentation.skinIssueDetail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && ["HYGIENE", "TREATMENT"].contains(domain) {
            items.append("skin concerns were noted (\(presentation.skinIssueDetail.lowercased()))")
        }

        if let calm = presentation.affectCalm, ["HYGIENE", "TREATMENT"].contains(domain) {
            if calm {
                items.append("affect was calm and appropriate")
            } else {
                let moodFlags = [
                    presentation.affectAnxious ? "anxious" : nil,
                    presentation.affectDepressed ? "depressed" : nil,
                    presentation.affectFlat ? "flat" : nil,
                    presentation.affectLabile ? "labile" : nil
                ].compactMap { $0 }
                if moodFlags.isEmpty {
                    items.append("affect was not calm or fully appropriate")
                } else {
                    items.append("affect appeared " + moodFlags.joined(separator: ", "))
                }
            }
        }

        if ["TREATMENT", "ACTIVITY"].contains(domain) {
            if let speechClear = presentation.speechClear {
                if speechClear {
                    items.append("speech was clear and coherent")
                } else if presentation.speechSlurred {
                    items.append("speech was slurred")
                } else if presentation.speechDisorganized {
                    items.append("speech was disorganized")
                } else {
                    items.append("speech was not fully clear")
                }
            }
            if let oriented = presentation.orientedX3 {
                items.append(oriented ? "the participant appeared oriented to person, place, and time" : "the participant appeared disoriented or confused")
            }
            if presentation.confusedAppears {
                items.append("confusion was observed during contact")
            }
            if presentation.memoryIssuesObserved {
                items.append("memory difficulty was observed during contact")
            }
            if let followsConversation = presentation.followsConversation {
                items.append(followsConversation ? "the participant was able to follow the conversation" : "the participant had difficulty following the conversation")
            }
        }

        if domain == "ACTIVITY" {
            if let ambulates = presentation.ambulates {
                items.append(ambulates ? "the participant was ambulatory without apparent difficulty" : "ambulation appeared impaired or required assistance")
            }
            if presentation.usesAssistiveDevice && !presentation.assistiveDeviceDetail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                items.append("an assistive device was used (\(presentation.assistiveDeviceDetail.lowercased()))")
            }
            if presentation.breathingLabored {
                items.append("labored breathing was observed")
            }
            if presentation.edemaObserved && !presentation.edemaDetail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                items.append("edema was noted (\(presentation.edemaDetail.lowercased()))")
            }
        }

        if presentation.distressObserved && !presentation.distressDetail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && ["ACTIVITY", "HYGIENE", "EXCRETION", "NUTRITION"].contains(domain) {
            items.append("signs of distress were observed (\(presentation.distressDetail.lowercased()))")
        }
        if presentation.weightChangeObserved && !presentation.weightChangeTrend.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && domain == "NUTRITION" {
            items.append("an apparent \(presentation.weightChangeTrend.lowercased()) in weight was noted")
        }

        guard !items.isEmpty else { return nil }
        return "Objective presentation during contact corroborates this score in that " + joinAsClinicalSentence(items) + "."
    }

    private static func dedupe(_ items: [String]) -> [String] {
        var seen = Set<String>()
        return items.filter { seen.insert($0).inserted }
    }

    private static func joinAsClinicalSentence(_ items: [String]) -> String {
        let cleaned = items.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
              .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        }.filter { !$0.isEmpty }
        switch cleaned.count {
        case 0: return ""
        case 1: return cleaned[0]
        case 2: return cleaned[0] + " and " + cleaned[1]
        default:
            return cleaned.dropLast().joined(separator: "; ") + "; and " + cleaned.last!
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Main Wizard View
// ─────────────────────────────────────────────────────────────────────────────

struct CFAAssessmentScaleView: View {
    let assessmentID: UUID
    @EnvironmentObject var store: AppStore
    @State private var cfa: CFAAssessmentV3
    @State private var activeStep: String = "presentation"

    let domainOrder = ["NUTRITION", "HYGIENE", "EXCRETION", "ACTIVITY", "TREATMENT"]

    init(assessmentID: UUID, existing: CFAAssessmentV2? = nil) {
        self.assessmentID = assessmentID
        let key = "mcwp_cfa_v3_\(assessmentID.uuidString)"
        if let data = UserDefaults.standard.data(forKey: key),
           let loaded = try? JSONDecoder().decode(CFAAssessmentV3.self, from: data) {
            _cfa = State(initialValue: loaded)
        } else {
            var fresh = CFAAssessmentV3()
            fresh.assessmentID = assessmentID
            _cfa = State(initialValue: fresh)
        }
    }

    func save() {
        hydrateLinkedAnswersFromAssessmentIfNeeded()
        let key = "mcwp_cfa_v3_\(assessmentID.uuidString)"
        if let data = try? JSONEncoder().encode(cfa) { UserDefaults.standard.set(data, forKey: key) }
        syncToAssessment()
    }

    private func hydrateLinkedAnswersFromAssessmentIfNeeded() {
        guard let assessment = store.assessment(for: assessmentID) else { return }
        if let idx = cfa.questions.firstIndex(where: { $0.id == "T_ART_TAKING" }), !cfa.questions[idx].answer.isAnswered {
            cfa.questions[idx].answer = CFAWizardAnswer(yesNo: assessment.hivInfo.onART)
        }
    }

    private func linkedARTAnswer() -> Bool? {
        cfa.questions.first(where: { $0.id == "T_ART_TAKING" })?.answer.yesNo
    }

    func syncToAssessment() {
        guard var a = store.assessment(for: assessmentID) else { return }

        if let artTaking = linkedARTAnswer() {
            a.hivInfo.onART = artTaking
            if !artTaking {
                a.hivInfo.artRegimen = ""
            }
        }

        for d in cfa.domainResults where d.wizardComplete {
            let sc: CFAScore
            switch d.finalScore {
            case 10...11: sc = .independent
            case 7...9:   sc = .minimal
            case 5...6:   sc = .moderate
            case 3...4:   sc = .considerable
            default:      sc = .totallyDependent
            }
            if let i = a.cfaDomains.firstIndex(where: { $0.domainName == d.id }) {
                a.cfaDomains[i].score = sc
                a.cfaDomains[i].clinicianNotes = d.displayNarrative
            } else {
                var r = CFADomainResult()
                r.domainName = d.id; r.score = sc; r.clinicianNotes = d.displayNarrative
                a.cfaDomains.append(r)
            }
        }
        store.update(a)
    }

    func recompute(_ domainID: String) {
        let assessment = store.assessment(for: assessmentID)
        let participant = assessment.flatMap { store.participant(for: $0.participantID) }
        let currentObjective = cfa.domainResults.first(where: { $0.id == domainID })?.objectiveFindings ?? ""
        let (score, bullets, narrative) = CFAScoringEngineV3.score(
            domain: domainID, questions: cfa.questions,
            assessment: assessment, participant: participant,
            presentation: cfa.objectivePresentation,
            domainObjectiveFindings: currentObjective)
        if let idx = cfa.domainResults.firstIndex(where: { $0.id == domainID }) {
            cfa.domainResults[idx].recommendedScore = score
            cfa.domainResults[idx].clinicianScore = score
            cfa.domainResults[idx].reasoningBullets = bullets
            cfa.domainResults[idx].narrativeJustification = narrative
            cfa.domainResults[idx].wizardComplete = true
        }
        save()
    }


    var allSteps: [String] { ["presentation"] + domainOrder + ["validation"] }

    var currentStepIndex: Int { allSteps.firstIndex(of: activeStep) ?? 0 }

    func stepLabel(_ step: String) -> String {
        if step == "presentation" { return "Presentation" }
        if step == "validation" { return "Review" }
        return cfa.domainResults.first(where: { $0.id == step })?.displayName ?? step
    }

    func navigateRelative(_ offset: Int) {
        let target = min(max(0, currentStepIndex + offset), allSteps.count - 1)
        activeStep = allSteps[target]
    }

    var body: some View {
        HStack(spacing: 0) {
            // Nav sidebar
            VStack(spacing: 0) {
                Text("CFA Wizard").font(.headline).padding(14)
                Divider()
                ScrollView {
                    VStack(spacing: 2) {
                        navRow("presentation", label: "Participant Presentation",
                               icon: "person.fill", complete: cfa.objectivePresentation.hasContent)
                        Divider().padding(.vertical, 4)
                        ForEach(domainOrder, id: \.self) { domain in
                            if let dr = cfa.domainResults.first(where: { $0.id == domain }) {
                                navRow(domain, label: dr.displayName, icon: dr.icon, complete: dr.wizardComplete, dr: dr)
                            }
                        }
                        Divider().padding(.vertical, 4)
                        navRow("validation", label: "Review & Validate",
                               icon: "checkmark.seal.fill", complete: cfa.validationComplete)
                    }
                    .padding(.vertical, 8)
                }
                Divider()
                VStack(spacing: 3) {
                    Text("\(cfa.domainResults.reduce(0) { $0 + $1.finalScore })")
                        .font(.title.bold()).foregroundColor(.accentColor)
                    Text("Total Score").font(.caption2).foregroundColor(.secondary)
                    Text("/ \(domainOrder.count * 11)").font(.caption2).foregroundColor(.secondary)
                }.padding(12)
            }
            .frame(width: 210)
            .background(Color.pageBackground)

            Divider()

            VStack(spacing: 0) {
                CFAWizardPersistentHeader(
                    activeStepLabel: stepLabel(activeStep),
                    currentStepIndex: currentStepIndex,
                    totalSteps: allSteps.count,
                    domainResults: cfa.domainResults,
                    canGoBack: currentStepIndex > 0,
                    canGoNext: currentStepIndex < allSteps.count - 1,
                    onBack: { navigateRelative(-1) },
                    onNext: { navigateRelative(1) },
                    onJumpToDomain: { activeStep = $0 }
                )
                .background(Color(nsColor: .windowBackgroundColor))
                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if activeStep == "presentation" {
                            ObjectivePresentationEditor(presentation: $cfa.objectivePresentation, onSave: save)
                        } else if activeStep == "validation" {
                            CFAValidationView(cfa: $cfa, domainOrder: domainOrder, onSave: save, onRecompute: recompute)
                        } else if domainOrder.contains(activeStep) {
                            CFADomainWizardView(domainID: activeStep, cfa: $cfa,
                                onComplete: {
                                    recompute(activeStep)
                                    if let idx = domainOrder.firstIndex(of: activeStep) {
                                        activeStep = idx < domainOrder.count - 1 ? domainOrder[idx + 1] : "validation"
                                    }
                                }, onSave: save)
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .onAppear {
            hydrateLinkedAnswersFromAssessmentIfNeeded()
        }
    }

    @ViewBuilder private func navRow(_ step: String, label: String, icon: String, complete: Bool, dr: CFADomainResultV3? = nil) -> some View {
        Button { activeStep = step } label: {
            HStack(spacing: 10) {
                Image(systemName: complete ? "checkmark.circle.fill" : icon)
                    .foregroundColor(complete ? .green : activeStep == step ? .accentColor : .secondary)
                    .font(.callout)
                Text(label).font(.callout)
                    .foregroundColor(activeStep == step ? .accentColor : .adaptivePrimary)
                    .bold(activeStep == step)
                Spacer()
                if let dr = dr, dr.wizardComplete {
                    Text("\(dr.finalScore)")
                        .font(.caption2.bold()).foregroundColor(dr.scoreColor)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(dr.scoreColor.opacity(0.12)).cornerRadius(4)
                }
                if activeStep == step {
                    Image(systemName: "chevron.right").font(.caption2).foregroundColor(.accentColor)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(activeStep == step ? Color.accentColor.opacity(0.08) : Color.clear)
            .overlay(Rectangle().fill(Color.accentColor).frame(width: 3)
                .opacity(activeStep == step ? 1 : 0), alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}


struct CFAWizardPersistentHeader: View {
    let activeStepLabel: String
    let currentStepIndex: Int
    let totalSteps: Int
    let domainResults: [CFADomainResultV3]
    let canGoBack: Bool
    let canGoNext: Bool
    let onBack: () -> Void
    let onNext: () -> Void
    let onJumpToDomain: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("CFA Wizard").font(.headline)
                    Text("Step \(currentStepIndex + 1) of \(totalSteps) • \(activeStepLabel)")
                        .font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button(action: onBack) {
                        Label("Previous", systemImage: "chevron.left")
                    }
                    .disabled(!canGoBack)
                    .focusable()
                    Button(action: onNext) {
                        Label("Next", systemImage: "chevron.right")
                    }
                    .disabled(!canGoNext)
                    .focusable()
                }
                .buttonStyle(.bordered)
            }

            ProgressView(value: totalSteps <= 1 ? 0 : Double(currentStepIndex), total: Double(max(totalSteps - 1, 1)))
                .controlSize(.large)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(domainResults) { dr in
                        Button {
                            onJumpToDomain(dr.id)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: dr.icon).font(.caption)
                                Text(dr.displayName).font(.caption.bold())
                                Text(dr.wizardComplete ? "\(dr.finalScore)" : "—")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6).padding(.vertical, 3)
                                    .background((dr.wizardComplete ? dr.scoreColor : Color.secondary).opacity(0.15))
                                    .foregroundColor(dr.wizardComplete ? dr.scoreColor : .secondary)
                                    .cornerRadius(6)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 8)
                            .background(Color.cardBackground)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.adaptiveSeparator, lineWidth: 1))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                        .focusable()
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Objective Presentation Editor
// ─────────────────────────────────────────────────────────────────────────────

struct ObjectivePresentationEditor: View {
    @Binding var presentation: CFAObjectivePresentationV3
    let onSave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Participant Presentation", systemImage: "person.fill").font(.title2.bold())
                Text("Document gross observations from this telephonic or in-person contact. These findings feed directly into CFA domain scoring.")
                    .font(.callout).foregroundColor(.secondary)
            }

            FormCard {
                HStack(spacing: 16) {
                    FormField("Contact Type") {
                        Picker("", selection: $presentation.contactType) {
                            Text("Telephonic").tag("Telephonic")
                            Text("In Person").tag("In Person")
                        }.onChange(of: presentation.contactType) { _ in onSave() }
                    }
                    FormField("Contact Date") { DatePickerField("", text: $presentation.date) }
                }
            }

            presSection("Appearance & Grooming", icon: "person.crop.circle", color: .blue) {
                triState("Appeared neat and well-groomed", yes: optBind(\.appearanceNeat))
                check("Body odor present", $presentation.odorPresent)
                check("Visible skin issues (wounds, rash, lesions)", $presentation.visibleSkinIssues)
                if presentation.visibleSkinIssues {
                    TextField("Describe skin concern...", text: $presentation.skinIssueDetail)
                        .textFieldStyle(.roundedBorder).font(.callout).padding(.leading, 24)
                        .onChange(of: presentation.skinIssueDetail) { _ in onSave() }
                }
            }

            presSection("Affect, Mood & Speech", icon: "brain.head.profile", color: .purple) {
                triState("Calm and appropriate affect", yes: optBind(\.affectCalm))
                check("Anxious / agitated", $presentation.affectAnxious)
                check("Depressed / tearful", $presentation.affectDepressed)
                check("Flat affect", $presentation.affectFlat)
                check("Labile affect", $presentation.affectLabile)
                Divider()
                triState("Speech clear and coherent", yes: optBind(\.speechClear))
                check("Slurred speech", $presentation.speechSlurred)
                check("Disorganized / tangential speech", $presentation.speechDisorganized)
            }

            presSection("Gross Cognitive Observations", icon: "memorychip", color: .indigo) {
                triState("Appeared oriented (person, place, time)", yes: optBind(\.orientedX3))
                check("Appeared confused or disoriented", $presentation.confusedAppears)
                check("Memory lapses noted during conversation", $presentation.memoryIssuesObserved)
                triState("Follows conversation without difficulty", yes: optBind(\.followsConversation))
            }

            if presentation.contactType == "In Person" {
                presSection("Physical Observations (In Person)", icon: "figure.stand", color: .orange) {
                    triState("Ambulating without apparent difficulty", yes: optBind(\.ambulates))
                    check("Uses assistive device", $presentation.usesAssistiveDevice)
                    if presentation.usesAssistiveDevice {
                        TextField("Device type...", text: $presentation.assistiveDeviceDetail)
                            .textFieldStyle(.roundedBorder).font(.callout).padding(.leading, 24)
                            .onChange(of: presentation.assistiveDeviceDetail) { _ in onSave() }
                    }
                    check("Signs of physical distress", $presentation.distressObserved)
                    if presentation.distressObserved {
                        TextField("Describe...", text: $presentation.distressDetail)
                            .textFieldStyle(.roundedBorder).font(.callout).padding(.leading, 24)
                            .onChange(of: presentation.distressDetail) { _ in onSave() }
                    }
                    check("Apparent weight change since last contact", $presentation.weightChangeObserved)
                    if presentation.weightChangeObserved {
                        Picker("Trend", selection: $presentation.weightChangeTrend) {
                            Text("Loss").tag("Loss"); Text("Gain").tag("Gain")
                        }
                        .pickerStyle(.segmented).frame(width: 200).padding(.leading, 24)
                        .onChange(of: presentation.weightChangeTrend) { _ in onSave() }
                    }
                    check("Labored breathing observed", $presentation.breathingLabored)
                    check("Edema observed", $presentation.edemaObserved)
                    if presentation.edemaObserved {
                        TextField("Location and severity...", text: $presentation.edemaDetail)
                            .textFieldStyle(.roundedBorder).font(.callout).padding(.leading, 24)
                            .onChange(of: presentation.edemaDetail) { _ in onSave() }
                    }
                }
            }

            FormCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Overall Clinical Impression").font(.headline)
                    HStack(spacing: 8) {
                        ForEach(["Well","Fair","Concerning","Critical"], id: \.self) { level in
                            Button { presentation.overallImpressionLevel = level; onSave() } label: {
                                Text(level).font(.callout)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(presentation.overallImpressionLevel == level
                                        ? impColor(level) : Color.cardBackground)
                                    .foregroundColor(presentation.overallImpressionLevel == level ? .white : .adaptivePrimary)
                                    .cornerRadius(8)
                                    .overlay(RoundedRectangle(cornerRadius: 8)
                                        .stroke(presentation.overallImpressionLevel == level
                                            ? impColor(level) : Color.adaptiveSeparator, lineWidth: 1))
                            }.buttonStyle(.plain)
                                .focusable()
                        }
                    }
                    FormField("Additional Presentation Notes") {
                        PolishableTextEditor(text: $presentation.presentationNotes, height: 80,
                            placeholder: "Any additional objective observations not captured above...")
                            .onChange(of: presentation.presentationNotes) { _ in onSave() }
                    }
                }
            }
        }
    }

    private func impColor(_ level: String) -> Color {
        switch level { case "Well": return .green; case "Fair": return .blue;
        case "Concerning": return .orange; default: return .red }
    }

    private func optBind(_ kp: WritableKeyPath<CFAObjectivePresentationV3, Bool?>) -> Binding<Bool?> {
        Binding(get: { presentation[keyPath: kp] }, set: { presentation[keyPath: kp] = $0; onSave() })
    }

    @ViewBuilder private func presSection<C: View>(_ title: String, icon: String, color: Color, @ViewBuilder content: () -> C) -> some View {
        FormCard {
            VStack(alignment: .leading, spacing: 10) {
                Label(title, systemImage: icon).font(.headline).foregroundColor(color)
                content()
            }
        }
    }

    @ViewBuilder private func check(_ label: String, _ b: Binding<Bool>) -> some View {
        Toggle(label, isOn: Binding(get: { b.wrappedValue }, set: { b.wrappedValue = $0; onSave() }))
            .toggleStyle(.checkbox).font(.callout)
            .focusable()
    }

    @ViewBuilder private func triState(_ label: String, yes: Binding<Bool?>) -> some View {
        HStack(spacing: 12) {
            Text(label).font(.callout)
            Spacer()
            HStack(spacing: 6) {
                ForEach([("Yes", true), ("No", false)], id: \.0) { text, val in
                    Button {
                        yes.wrappedValue = yes.wrappedValue == val ? nil : val; onSave()
                    } label: {
                        Text(text).font(.caption)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(yes.wrappedValue == val
                                ? (val ? Color.green : Color.red).opacity(0.85) : Color.cardBackground)
                            .foregroundColor(yes.wrappedValue == val ? .white : .adaptivePrimary)
                            .cornerRadius(6)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.adaptiveSeparator, lineWidth: 1))
                    }.buttonStyle(.plain)
                        .focusable()
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Domain Wizard View
// ─────────────────────────────────────────────────────────────────────────────

struct CFADomainWizardView: View {
    let domainID: String
    @Binding var cfa: CFAAssessmentV3
    let onComplete: () -> Void
    let onSave: () -> Void

    var domainResult: CFADomainResultV3? { cfa.domainResults.first { $0.id == domainID } }

    var visibleQuestions: [CFAWizardQuestion] {
        let all = cfa.questions.filter { $0.domain == domainID }
        let allUnlocked = Set(all.flatMap { $0.followUpIfYes + $0.followUpIfNo })
        var visible = Set(all.filter { !allUnlocked.contains($0.id) }.map { $0.id })
        var changed = true
        while changed {
            changed = false
            for q in all where visible.contains(q.id) {
                guard let ans = cfa.questions.first(where: { $0.id == q.id })?.answer else { continue }
                let unlock: [String]
                switch q.answerType {
                case .yesNo:
                    unlock = ans.yesNo == true ? q.followUpIfYes : (ans.yesNo == false ? q.followUpIfNo : [])
                case .scale010, .count, .scale15:
                    if let v = ans.numericValue, let t = q.followUpThreshold {
                        if q.id == "A_ASSISTIVE_RELIANCE" {
                            unlock = v > t ? q.followUpIfNo : q.followUpIfYes
                        } else {
                            unlock = v < t ? q.followUpIfNo : q.followUpIfYes
                        }
                    } else { unlock = [] }
                default: unlock = []
                }
                for id in unlock where !visible.contains(id) { visible.insert(id); changed = true }
            }
        }
        return all.filter { visible.contains($0.id) }
    }

    func setAnswer(_ answer: CFAWizardAnswer, forID id: String) {
        if let idx = cfa.questions.firstIndex(where: { $0.id == id }) {
            cfa.questions[idx].answer = answer
        }
        onSave()
    }

    private func recomputeIfNeeded() {
        guard let drIndex = cfa.domainResults.firstIndex(where: { $0.id == domainID }) else {
            onSave()
            return
        }
        let objective = cfa.domainResults[drIndex].objectiveFindings.trimmingCharacters(in: .whitespacesAndNewlines)
        func replacingObjective(in narrative: String) -> String {
            let trimmed = narrative.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return objective.isEmpty ? narrative : "Objective findings: " + objective }
            let paragraphs = trimmed.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            let filtered = paragraphs.filter {
                let lower = $0.lowercased()
                return !lower.hasPrefix("objective findings:") && !lower.hasPrefix("objective presentation during contact corroborates")
            }
            if objective.isEmpty {
                return filtered.joined(separator: "\n\n")
            } else {
                return (filtered + ["Objective findings: " + objective]).joined(separator: "\n\n")
            }
        }

        cfa.domainResults[drIndex].narrativeJustification = replacingObjective(in: cfa.domainResults[drIndex].narrativeJustification)
        if !cfa.domainResults[drIndex].clinicianNarrative.isEmpty {
            cfa.domainResults[drIndex].clinicianNarrative = replacingObjective(in: cfa.domainResults[drIndex].clinicianNarrative)
        }
        onSave()
    }

    var answeredCount: Int { visibleQuestions.filter { $0.answer.isAnswered }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let dr = domainResult {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(Color.accentColor.opacity(0.12)).frame(width: 52, height: 52)
                        Image(systemName: dr.icon).font(.title2).foregroundColor(.accentColor)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(dr.displayName).font(.title2.bold())
                        Text("\(answeredCount) of \(visibleQuestions.count) questions answered")
                            .font(.callout).foregroundColor(.secondary)
                    }
                    Spacer()
                    if dr.wizardComplete {
                        VStack(spacing: 2) {
                            Text("\(dr.finalScore)").font(.title.bold()).foregroundColor(dr.scoreColor)
                            Text(dr.interpretation).font(.caption2).foregroundColor(dr.scoreColor)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(dr.scoreColor.opacity(0.1)).cornerRadius(10)
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(Color.adaptiveSeparator).frame(height: 6)
                        RoundedRectangle(cornerRadius: 4).fill(Color.accentColor)
                            .frame(width: visibleQuestions.isEmpty ? 0 : geo.size.width * CGFloat(answeredCount) / CGFloat(visibleQuestions.count), height: 6)
                    }
                }.frame(height: 6)
            }

            let clinical = visibleQuestions.filter { $0.category == "clinical" }
            let sdoh     = visibleQuestions.filter { $0.category == "sdoh" }
            let mh       = visibleQuestions.filter { $0.category == "mh" }

            if !clinical.isEmpty { qGroup("Clinical Assessment", icon: "stethoscope", color: .blue, qs: clinical) }
            if !sdoh.isEmpty { qGroup("Social Determinants", icon: "house.and.flag", color: .orange, qs: sdoh) }
            if !mh.isEmpty { qGroup("Mental Health & Cognitive", icon: "brain.head.profile", color: .purple, qs: mh) }

            if let drIndex = cfa.domainResults.firstIndex(where: { $0.id == domainID }) {
                FormCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Objective Findings").font(.headline)
                            Spacer()
                            Text("Does not affect scoring").font(.caption).foregroundColor(.secondary)
                        }
                        Text("Document domain-specific objective observations that should appear in the narrative for this section.")
                            .font(.caption).foregroundColor(.secondary)
                        PolishableTextEditor(
                            text: Binding(
                                get: { cfa.domainResults[drIndex].objectiveFindings },
                                set: {
                                    cfa.domainResults[drIndex].objectiveFindings = $0
                                    if cfa.domainResults[drIndex].wizardComplete {
                                        recomputeIfNeeded()
                                    } else {
                                        onSave()
                                    }
                                }
                            ),
                            height: 110,
                            placeholder: "Enter objective findings specific to this domain..."
                        )
                    }
                }
            }

            Button { onComplete() } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Calculate Score & Continue").bold()
                }
                .frame(maxWidth: .infinity).padding(14)
                .background(Color.accentColor).foregroundColor(.white).cornerRadius(10)
            }.buttonStyle(.plain)
        }
    }

    @ViewBuilder private func qGroup(_ title: String, icon: String, color: Color, qs: [CFAWizardQuestion]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) { Image(systemName: icon).foregroundColor(color); Text(title).font(.headline) }
            ForEach(qs) { q in
                WizardQuestionCard(question: q, color: color) { updated in setAnswer(updated, forID: q.id) }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Wizard Question Card
// ─────────────────────────────────────────────────────────────────────────────

struct WizardQuestionCard: View {
    let question: CFAWizardQuestion
    let color: Color
    let onAnswer: (CFAWizardAnswer) -> Void
    @State private var local: CFAWizardAnswer

    init(question: CFAWizardQuestion, color: Color, onAnswer: @escaping (CFAWizardAnswer) -> Void) {
        self.question = question; self.color = color; self.onAnswer = onAnswer
        _local = State(initialValue: question.answer)
    }

    var answered: Bool { local.isAnswered }

    var impactColor: Color {
        guard let v = local.numericValue else { return .secondary }
        let pct = (v - question.scaleMin) / max(1, question.scaleMax - question.scaleMin)
        let bad = question.isHighBad ? pct : (1 - pct)
        return bad < 0.25 ? .green : bad < 0.5 ? Color(red:0.5,green:0.75,blue:0.1) : bad < 0.75 ? .orange : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 3)
                    .frame(height: question.subText.isEmpty ? 18 : 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(question.text).font(.callout.bold())
                    if !question.subText.isEmpty {
                        Text(question.subText).font(.caption).foregroundColor(.secondary)
                    }
                }
            }

            switch question.answerType {
            case .yesNo:
                HStack(spacing: 10) {
                    ForEach([("Yes",true),("No",false)], id:\.0) { label, val in
                        Button {
                            local.yesNo = val; onAnswer(local)
                        } label: {
                            HStack(spacing:6) {
                                Image(systemName: local.yesNo==val ? (val ? "checkmark.circle.fill":"xmark.circle.fill") : "circle")
                                    .foregroundColor(local.yesNo==val ? (val ? .green : .red) : .secondary)
                                Text(label).font(.callout.bold())
                            }
                            .padding(.horizontal,18).padding(.vertical,9)
                            .background(local.yesNo==val ? (val ? Color.green.opacity(0.12):Color.red.opacity(0.12)) : Color.cardBackground)
                            .foregroundColor(local.yesNo==val ? (val ? .green:.red) : .adaptivePrimary)
                            .cornerRadius(9)
                            .overlay(RoundedRectangle(cornerRadius:9).stroke(local.yesNo==val ? (val ? Color.green:Color.red) : Color.adaptiveSeparator, lineWidth:1.5))
                        }.buttonStyle(.plain)
                        .focusable()
                    }
                }

            case .scale010, .scale15, .count:
                VStack(spacing:6) {
                    HStack {
                        Text(local.numericValue==nil ? "—" : question.scaleStep>=1 ? "\(Int(local.numericValue!))" : String(format:"%.1f",local.numericValue!))
                            .font(.title2.bold()).foregroundColor(impactColor)
                        Text("/ \(Int(question.scaleMax))").font(.caption).foregroundColor(.secondary)
                        Spacer()
                        if local.numericValue==nil {
                            Button("Set value") {
                                let mid = (question.scaleMin+question.scaleMax)/2
                                local.numericValue = (mid/question.scaleStep).rounded()*question.scaleStep
                                onAnswer(local)
                            }.font(.caption).foregroundColor(color).buttonStyle(.plain)
                        }
                    }
                    Slider(value: Binding(
                        get: { local.numericValue ?? (question.scaleMin+question.scaleMax)/2 },
                        set: { v in
                            let s = (v/question.scaleStep).rounded()*question.scaleStep
                            local.numericValue = min(question.scaleMax,max(question.scaleMin,s))
                            onAnswer(local)
                        }
                    ), in: question.scaleMin...question.scaleMax, step: question.scaleStep)
                    .accentColor(impactColor).opacity(local.numericValue==nil ? 0.5 : 1.0)
                    .focusable()
                    HStack {
                        Text(question.minLabel).font(.caption2).foregroundColor(.secondary)
                        Spacer()
                        Text(question.maxLabel).font(.caption2).foregroundColor(.secondary)
                    }
                }

            case .frequency:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing:7) {
                        ForEach(question.options, id:\.self) { opt in
                            Button {
                                local.selectedOptions = local.selectedOptions.contains(opt) ? [] : [opt]
                                onAnswer(local)
                            } label: {
                                Text(opt).font(.callout)
                                    .padding(.horizontal,12).padding(.vertical,7)
                                    .background(local.selectedOptions.contains(opt) ? color : Color.cardBackground)
                                    .foregroundColor(local.selectedOptions.contains(opt) ? .white : .adaptivePrimary)
                                    .cornerRadius(20)
                                    .overlay(RoundedRectangle(cornerRadius:20).stroke(local.selectedOptions.contains(opt) ? color : Color.adaptiveSeparator, lineWidth:1))
                            }.buttonStyle(.plain)
                                .focusable()
                        }
                    }
                }

            case .multiSelect:
                VStack(alignment:.leading, spacing:6) {
                    ForEach(question.options, id:\.self) { opt in
                        Button {
                            if local.selectedOptions.contains(opt) { local.selectedOptions.removeAll{$0==opt} }
                            else { local.selectedOptions.append(opt) }
                            onAnswer(local)
                        } label: {
                            HStack(spacing:10) {
                                Image(systemName: local.selectedOptions.contains(opt) ? "checkmark.square.fill":"square")
                                    .foregroundColor(local.selectedOptions.contains(opt) ? color : .secondary)
                                Text(opt).font(.callout).foregroundColor(.adaptivePrimary)
                                Spacer()
                            }
                            .padding(.horizontal,10).padding(.vertical,6)
                            .background(local.selectedOptions.contains(opt) ? color.opacity(0.07) : Color.clear)
                            .cornerRadius(6)
                        }.buttonStyle(.plain)
                        .focusable()
                    }
                }

            case .freeText:
                TextField("Enter response...", text: Binding(
                    get: { local.text },
                    set: { local.text = $0; onAnswer(local) }
                )).textFieldStyle(.roundedBorder)
                    .focusable()
            }

            if answered {
                Button("Clear answer") { local = CFAWizardAnswer(); onAnswer(local) }
                    .font(.caption2).foregroundColor(.secondary).buttonStyle(.plain)
                    .focusable()
            }
        }
        .padding(14)
        .background(Color.cardBackground)
        .cornerRadius(10)
        .shadow(color:.black.opacity(0.04), radius:3, x:0, y:1)
        .overlay(RoundedRectangle(cornerRadius:10)
            .stroke(answered ? color.opacity(0.35) : Color.adaptiveSeparator, lineWidth: answered ? 1.5 : 1))
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Validation View
// ─────────────────────────────────────────────────────────────────────────────

struct CFAValidationView: View {
    @Binding var cfa: CFAAssessmentV3
    let domainOrder: [String]
    let onSave: () -> Void
    let onRecompute: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Review & Validate CFA Scores", systemImage: "checkmark.seal.fill").font(.title2.bold())
                Text("Review the recommended score and narrative justification for each domain. Agree with the finding, or adjust the score and edit the narrative before finalizing.")
                    .font(.callout).foregroundColor(.secondary)
            }

            // Score summary strip
            HStack(spacing: 8) {
                ForEach(cfa.domainResults) { dr in
                    VStack(spacing: 4) {
                        Text("\(dr.finalScore)").font(.title2.bold()).foregroundColor(dr.scoreColor)
                        Text(dr.displayName.components(separatedBy:" ").first ?? "").font(.caption2).foregroundColor(.secondary)
                        Circle().fill(dr.clinicianAgreed ? Color.green : Color.orange).frame(width:6,height:6)
                    }
                    .frame(maxWidth:.infinity).padding(.vertical,10)
                    .background(Color.cardBackground).cornerRadius(10)
                }
                VStack(spacing:4) {
                    Text("\(cfa.domainResults.reduce(0){$0+$1.finalScore})").font(.title2.bold()).foregroundColor(.accentColor)
                    Text("Total").font(.caption2).foregroundColor(.secondary)
                }
                .frame(minWidth:56).padding(.vertical,10)
                .background(Color.accentColor.opacity(0.08)).cornerRadius(10)
            }

            ForEach($cfa.domainResults) { $dr in
                ValidationDomainCard(dr: $dr, onRecompute: { onRecompute(dr.id) }, onSave: onSave)
            }

            if cfa.domainResults.allSatisfy({ $0.wizardComplete }) {
                Button {
                    cfa.validationComplete = true; onSave()
                } label: {
                    HStack {
                        Image(systemName: cfa.validationComplete ? "checkmark.seal.fill" : "checkmark.seal")
                        Text(cfa.validationComplete ? "Validation Complete ✓" : "Mark Validation Complete").bold()
                    }
                    .frame(maxWidth:.infinity).padding(14)
                    .background(cfa.validationComplete ? Color.green : Color.accentColor)
                    .foregroundColor(.white).cornerRadius(10)
                }.buttonStyle(.plain)
            }
        }
    }
}

struct ValidationDomainCard: View {
    @Binding var dr: CFADomainResultV3
    let onRecompute: () -> Void
    let onSave: () -> Void
    @State private var expanded = true

    var body: some View {
        VStack(alignment:.leading, spacing:0) {
            Button { withAnimation(.easeInOut(duration:0.2)) { expanded.toggle() } } label: {
                HStack(spacing:12) {
                    RoundedRectangle(cornerRadius:2).fill(dr.scoreColor).frame(width:4,height:40)
                    Image(systemName:dr.icon).foregroundColor(dr.scoreColor).font(.title3)
                    VStack(alignment:.leading,spacing:2) {
                        Text(dr.displayName).font(.headline)
                        Text(dr.interpretation).font(.caption).foregroundColor(dr.scoreColor)
                    }
                    Spacer()
                    Button {
                        dr.clinicianAgreed.toggle(); onSave()
                    } label: {
                        Label(dr.clinicianAgreed ? "Agreed":"Adjusted",
                              systemImage: dr.clinicianAgreed ? "checkmark.circle.fill":"pencil.circle.fill")
                            .font(.caption).bold()
                            .padding(.horizontal,10).padding(.vertical,4)
                            .background(dr.clinicianAgreed ? Color.green.opacity(0.12):Color.orange.opacity(0.12))
                            .foregroundColor(dr.clinicianAgreed ? .green:.orange)
                            .cornerRadius(8)
                    }.buttonStyle(.plain)
                    Picker("", selection: $dr.clinicianScore) {
                        ForEach([1,3,5,7,11], id:\.self) { Text("\($0)").tag($0) }
                    }
                    .frame(width:80)
                    .onChange(of: dr.clinicianScore) { _ in dr.clinicianAgreed = dr.clinicianScore==dr.recommendedScore; onSave() }
                    Image(systemName: expanded ? "chevron.up":"chevron.down").font(.caption).foregroundColor(.secondary)
                }
                .padding(14).background(Color.cardBackground)
            }.buttonStyle(.plain)

            if expanded {
                Divider()
                VStack(alignment:.leading,spacing:14) {
                    HStack {
                        Text("Recommended: \(dr.recommendedScore)/11 — \(dr.interpretation)")
                            .font(.caption).foregroundColor(.secondary)
                        Spacer()
                        Button("Recompute") { onRecompute() }
                            .font(.caption).buttonStyle(.bordered).controlSize(.mini)
                    }
                    if !dr.reasoningBullets.isEmpty {
                        VStack(alignment:.leading,spacing:4) {
                            Text("SCORING FACTORS").font(.caption.bold()).foregroundColor(.secondary)
                            ForEach(dr.reasoningBullets, id:\.self) { b in
                                HStack(alignment:.top,spacing:6) {
                                    Text("•").foregroundColor(.secondary)
                                    Text(b).font(.caption).foregroundColor(.adaptivePrimary)
                                }
                            }
                        }
                        .padding(10).background(Color.sectionFill).cornerRadius(8)
                    }
                    VStack(alignment:.leading,spacing:6) {
                        HStack {
                            Text("NARRATIVE JUSTIFICATION").font(.caption.bold()).foregroundColor(.secondary)
                            Spacer()
                            if !dr.clinicianNarrative.isEmpty {
                                Button("Reset") { dr.clinicianNarrative = ""; onSave() }
                                    .font(.caption2).buttonStyle(.plain).foregroundColor(.secondary)
                            }
                        }
                        PolishableTextEditor(
                            text: Binding(
                                get: { dr.clinicianNarrative.isEmpty ? dr.narrativeJustification : dr.clinicianNarrative },
                                set: { dr.clinicianNarrative = $0; onSave() }
                            ),
                            height: 120,
                            placeholder: "Auto-generated narrative. Edit to customize..."
                        )
                    }
                }
                .padding(16).background(Color.pageBackground)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:12))
        .overlay(RoundedRectangle(cornerRadius:12)
            .stroke(dr.clinicianAgreed ? dr.scoreColor.opacity(0.3):Color.orange.opacity(0.5),
                    lineWidth: dr.clinicianAgreed ? 1:2))
        .shadow(color:.black.opacity(0.04),radius:4,x:0,y:1)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – AppStore Extension (V2 compatibility + V3 storage)
// ─────────────────────────────────────────────────────────────────────────────

extension AppStore {
    private static let cfaV2Key = "mcwp_cfa_v2"

    var cfaV2Assessments: [CFAAssessmentV2] {
        guard let data = UserDefaults.standard.data(forKey: Self.cfaV2Key),
              let dec = try? JSONDecoder().decode([CFAAssessmentV2].self, from: data) else { return [] }
        return dec
    }

    func cfaAssessment(for id: UUID) -> CFAAssessmentV2? {
        cfaV2Assessments.first { $0.assessmentID == id }
    }

    nonisolated func cfaV3(for id: UUID) -> CFAAssessmentV3? {
        let key = "mcwp_cfa_v3_\(id.uuidString)"
        guard let data = UserDefaults.standard.data(forKey: key),
              let loaded = try? JSONDecoder().decode(CFAAssessmentV3.self, from: data) else { return nil }
        return loaded
    }

    // Legacy save (kept for backward compat)
    func saveCFAAssessment(_ cfa: CFAAssessmentV2, for id: UUID) {
        var all = cfaV2Assessments
        if let idx = all.firstIndex(where: { $0.assessmentID == id }) { all[idx] = cfa } else { all.append(cfa) }
        if let data = try? JSONEncoder().encode(all) { UserDefaults.standard.set(data, forKey: Self.cfaV2Key) }
    }
}

// V2 stub kept so MCWPApp.swift references compile without change
struct CFAAssessmentV2: Codable, Identifiable {
    var id = UUID()
    var assessmentID = UUID()
    var completedAt = Date()
    var domains: [CFADomainV2] = []
    var totalScore: Int { 0 }
    var overallComplete: Bool { false }
}

struct CFADomainV2: Codable, Identifiable {
    var id = UUID(); var name = ""; var icon = ""
    var questions: [CFASliderQuestion] = []
    var finalScoreInt: Int { 11 }
    var finalScore: Double { 11 }
    var clinicalScore: Double { 11 }
    var sdohPenalty: Double { 0 }
    var mhPenalty: Double { 0 }
    var isComplete: Bool { false }
    var completion: Int { 0 }
    var interpretation: String { "Independent" }
    var scoreColor: Color { .green }
}

struct CFASliderQuestion: Codable, Identifiable {
    var id = UUID(); var question = ""; var detail = ""
    var minLabel = ""; var maxLabel = ""
    var minValue: Double = 0; var maxValue: Double = 10; var step: Double = 1
    var value: Double? = nil; var isHighBad = true; var category = ""; var notes = ""
}
