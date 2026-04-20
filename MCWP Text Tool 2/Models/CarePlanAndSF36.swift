// CarePlanAndSF36.swift
import Foundation
import SwiftUI

struct SF36Result: Codable {
    // RAND 36-Item Short Form Survey (SF-36) — full validated instrument
    var assessedBy  = ""
    var assessDate  = ""
    var assessType  = "Initial"
    var clinicalNotes = ""

    // ── Q1–Q2: General Health / Health Change ────────────────────────────────
    var q1  = ""  // Excellent/Very good/Good/Fair/Poor
    var q2  = ""  // Much better…Much worse

    // ── Q3–Q12: Physical Functioning (Yes limited a lot=1 / a little=2 / No=3)
    var q3  = ""  // Vigorous activities
    var q4  = ""  // Moderate activities
    var q5  = ""  // Lifting/carrying groceries
    var q6  = ""  // Climbing several flights of stairs
    var q7  = ""  // Climbing one flight of stairs
    var q8  = ""  // Bending, kneeling, stooping
    var q9  = ""  // Walking more than a mile
    var q10 = ""  // Walking several blocks
    var q11 = ""  // Walking one block
    var q12 = ""  // Bathing or dressing yourself

    // ── Q13–Q16: Role-Physical (Yes=1 / No=2) ────────────────────────────────
    var q13 = ""  // Cut down time on work (physical)
    var q14 = ""  // Accomplished less (physical)
    var q15 = ""  // Limited in kind of work (physical)
    var q16 = ""  // Had difficulty (physical)

    // ── Q17–Q19: Role-Emotional (Yes=1 / No=2) ───────────────────────────────
    var q17 = ""  // Cut down time on work (emotional)
    var q18 = ""  // Accomplished less (emotional)
    var q19 = ""  // Did work less carefully (emotional)

    // ── Q20: Social Functioning (extent) ─────────────────────────────────────
    var q20 = ""  // Not at all/Slightly/Moderately/Quite a bit/Extremely

    // ── Q21: Bodily Pain severity ─────────────────────────────────────────────
    var q21 = ""  // None/Very mild/Mild/Moderate/Severe/Very severe

    // ── Q22: Pain interference ────────────────────────────────────────────────
    var q22 = ""  // Not at all/A little bit/Moderately/Quite a bit/Extremely

    // ── Q23–Q31: Vitality + Mental Health (6-point frequency) ────────────────
    var q23 = ""  // Full of pep
    var q24 = ""  // Very nervous
    var q25 = ""  // Down in dumps
    var q26 = ""  // Calm and peaceful
    var q27 = ""  // Lot of energy
    var q28 = ""  // Downhearted and blue
    var q29 = ""  // Worn out
    var q30 = ""  // Happy person
    var q31 = ""  // Tired

    // ── Q32: Social Functioning (time) ───────────────────────────────────────
    var q32 = ""  // All/Most/Some/A little/None of the time

    // ── Q33–Q36: General Health Perceptions (True/False) ─────────────────────
    var q33 = ""  // Get sick easier than others
    var q34 = ""  // As healthy as anybody I know
    var q35 = ""  // Expect health to get worse
    var q36 = ""  // My health is excellent

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Domain Scores (0–100, higher = better health)
    // RAND scoring algorithm:
    //   Step 1: Recode items per scoring key
    //   Step 2: Average recoded items per domain
    //   Step 3: Transform: (mean - lowest) / range * 100
    // ─────────────────────────────────────────────────────────────────────────

    // Physical Functioning (Q3–Q12): range 10–30 → 0–100
    var pf: Int {
        let raw = [q3,q4,q5,q6,q7,q8,q9,q10,q11,q12].compactMap { pf3($0) }
        guard !raw.isEmpty else { return -1 }
        let mean = Double(raw.reduce(0,+)) / Double(raw.count)
        return Int(((mean - 1.0) / 2.0) * 100)
    }

    // Role-Physical (Q13–Q16): Yes=1→0, No=2→100; range 0–100
    var rp: Int {
        let raw = [q13,q14,q15,q16].compactMap { yn($0) }
        guard !raw.isEmpty else { return -1 }
        return Int(Double(raw.reduce(0,+)) / Double(raw.count))
    }

    // Role-Emotional (Q17–Q19): Yes=1→0, No=2→100; range 0–100
    var re: Int {
        let raw = [q17,q18,q19].compactMap { yn($0) }
        guard !raw.isEmpty else { return -1 }
        return Int(Double(raw.reduce(0,+)) / Double(raw.count))
    }

    // Bodily Pain (Q21 + Q22):
    //   Q21: None=6,VeryMild=5.4,Mild=4.2,Moderate=3.1,Severe=2.2,VerySevere=1
    //   Q22: Not at all=6,Little=4.75,Moderately=3.5,QuiteBit=2.25,Extremely=1
    //   raw range 2–12 → 0–100
    var bp: Int {
        guard !q21.isEmpty, !q22.isEmpty else {
            // Score whichever is available alone
            if !q21.isEmpty { let s=bpQ21(q21); return s>=0 ? Int(((s-1.0)/5.0)*100) : -1 }
            if !q22.isEmpty { let s=bpQ22(q22); return s>=0 ? Int(((s-1.0)/5.0)*100) : -1 }
            return -1
        }
        let s21 = bpQ21(q21), s22 = bpQ22(q22)
        guard s21 >= 0, s22 >= 0 else { return -1 }
        return Int(((((s21+s22)/2.0) - 1.0) / 5.0) * 100)
    }

    // General Health (Q1 + Q33–Q36):
    //   Q1: Excellent=5,VeryGood=4.4,Good=3.4,Fair=2,Poor=1
    //   Q33,Q35: recode DT=1,MT=2,DK=3,MF=4,DF=5
    //   Q34,Q36: reverse recode DF=1,MF=2,DK=3,MT=4,DT=5
    //   raw range 5–25 → 0–100
    var gh: Int {
        let s1  = ghQ1(q1)
        let s33 = tfRaw(q33, reverse: false)
        let s34 = tfRaw(q34, reverse: true)
        let s35 = tfRaw(q35, reverse: false)
        let s36 = tfRaw(q36, reverse: true)
        let valid = [s1,s33,s34,s35,s36].filter { $0 >= 0 }
        guard !valid.isEmpty else { return -1 }
        let mean = Double(valid.reduce(0,+)) / Double(valid.count)
        return Int(((mean - 1.0) / 4.0) * 100)
    }

    // Vitality (Q23,Q27,Q29,Q31):
    //   Q23,Q27 positive items: All=6,Most=5,GoodBit=4,Some=3,Little=2,None=1
    //   Q29,Q31 negative items: reverse
    //   range 4–24 → 0–100
    var vt: Int {
        let pos = [q23,q27].compactMap { freq6($0, reverse: false) }
        let neg = [q29,q31].compactMap { freq6($0, reverse: true)  }
        let all = pos + neg
        guard !all.isEmpty else { return -1 }
        let mean = Double(all.reduce(0,+)) / Double(all.count)
        return Int(((mean - 1.0) / 5.0) * 100)
    }

    // Social Functioning (Q20 + Q32):
    //   Q20: Not at all=5,Slightly=4,Moderately=3,QuiteBit=2,Extremely=1
    //   Q32: None=5,Little=4,Some=3,Most=2,All=1
    //   range 2–10 → 0–100
    var sf: Int {
        let s20 = sfQ20(q20)
        let s32 = sfQ32(q32)
        let valid = [s20,s32].filter { $0 >= 0 }
        guard !valid.isEmpty else { return -1 }
        let mean = Double(valid.reduce(0,+)) / Double(valid.count)
        return Int(((mean - 1.0) / 4.0) * 100)
    }

    // Mental Health (Q24,Q25,Q26,Q28,Q30):
    //   Q24,Q25,Q28 negative items: reverse
    //   Q26,Q30 positive items: direct
    //   range 5–30 → 0–100
    var mh: Int {
        let neg = [q24,q25,q28].compactMap { freq6($0, reverse: true)  }
        let pos = [q26,q30].compactMap    { freq6($0, reverse: false) }
        let all = neg + pos
        guard !all.isEmpty else { return -1 }
        let mean = Double(all.reduce(0,+)) / Double(all.count)
        return Int(((mean - 1.0) / 5.0) * 100)
    }

    // PCS: Physical Component Summary (simplified average)
    var pcs: Int {
        let d = [pf,rp,bp,gh].filter { $0 >= 0 }
        guard !d.isEmpty else { return -1 }
        return d.reduce(0,+) / d.count
    }

    // MCS: Mental Component Summary (simplified average)
    var mcs: Int {
        let d = [vt,sf,re,mh].filter { $0 >= 0 }
        guard !d.isEmpty else { return -1 }
        return d.reduce(0,+) / d.count
    }

    var answeredCount: Int {
        [q1,q2,q3,q4,q5,q6,q7,q8,q9,q10,q11,q12,
         q13,q14,q15,q16,q17,q18,q19,q20,q21,q22,
         q23,q24,q25,q26,q27,q28,q29,q30,q31,q32,
         q33,q34,q35,q36].filter { !$0.isEmpty }.count
    }
    var isComplete: Bool { answeredCount == 36 }

    var interpretation: String {
        let d = [pf,rp,re,bp,gh,vt,sf,mh].filter { $0 >= 0 }
        guard !d.isEmpty else { return "Not scored" }
        let avg = d.reduce(0,+) / d.count
        switch avg {
        case 75...100: return "Good to excellent health"
        case 50...74:  return "Moderate health"
        case 25...49:  return "Below-average health"
        default:       return "Poor health"
        }
    }

    // ── Scoring helpers ───────────────────────────────────────────────────────

    // Q3–Q12 physical functioning: "Yes, limited a lot"=1 / "Yes, limited a little"=2 / "No, not limited at all"=3
    private func pf3(_ s: String) -> Int? {
        switch s {
        case "Yes, limited a lot":     return 1
        case "Yes, limited a little":  return 2
        case "No, not limited at all": return 3
        default: return nil
        }
    }

    // Q13–Q19 yes/no: Yes=0 (problem present), No=100 (no problem)
    private func yn(_ s: String) -> Int? {
        switch s { case "Yes": return 0; case "No": return 100; default: return nil }
    }

    // Q21 bodily pain severity (RAND recoding)
    private func bpQ21(_ s: String) -> Double {
        switch s {
        case "None":       return 6.0
        case "Very mild":  return 5.4
        case "Mild":       return 4.2
        case "Moderate":   return 3.1
        case "Severe":     return 2.2
        case "Very severe":return 1.0
        default: return -1
        }
    }

    // Q22 pain interference (RAND recoding)
    private func bpQ22(_ s: String) -> Double {
        switch s {
        case "Not at all":  return 6.0
        case "A little bit":return 4.75
        case "Moderately":  return 3.5
        case "Quite a bit": return 2.25
        case "Extremely":   return 1.0
        default: return -1
        }
    }

    // Q1 general health (RAND recoding)
    private func ghQ1(_ s: String) -> Double {
        switch s {
        case "Excellent":  return 5.0
        case "Very good":  return 4.4
        case "Good":       return 3.4
        case "Fair":       return 2.0
        case "Poor":       return 1.0
        default: return -1
        }
    }

    // Q33–Q36 true/false (RAND recoding); reverse=true means DT=5,DF=1
    private func tfRaw(_ s: String, reverse: Bool) -> Double {
        let base: Double
        switch s {
        case "Definitely true":  base = 1
        case "Mostly true":      base = 2
        case "Don't know":       base = 3
        case "Mostly false":     base = 4
        case "Definitely false": base = 5
        default: return -1
        }
        return reverse ? (6 - base) : base
    }

    // Q23–Q31 frequency 6-point scale
    private func freq6(_ s: String, reverse: Bool) -> Double? {
        let base: Double
        switch s {
        case "All of the time":       base = 6
        case "Most of the time":      base = 5
        case "A good bit of the time":base = 4
        case "Some of the time":      base = 3
        case "A little of the time":  base = 2
        case "None of the time":      base = 1
        default: return nil
        }
        return reverse ? (7 - base) : base
    }

    // Q20 social extent (Not at all=best=5, Extremely=worst=1)
    private func sfQ20(_ s: String) -> Double {
        switch s {
        case "Not at all":  return 5
        case "Slightly":    return 4
        case "Moderately":  return 3
        case "Quite a bit": return 2
        case "Extremely":   return 1
        default: return -1
        }
    }

    // Q32 social time (None=best=5, All=worst=1)
    private func sfQ32(_ s: String) -> Double {
        switch s {
        case "None of the time":     return 5
        case "A little of the time": return 4
        case "Some of the time":     return 3
        case "Most of the time":     return 2
        case "All of the time":      return 1
        default: return -1
        }
    }
}



// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan (Comprehensive Service Plan) Model
// ─────────────────────────────────────────────────────────────────────────────

// Evaluation codes from the form
enum EvalCode: String, Codable, CaseIterable {
    case none = "—"
    case a = "A – Referral Initiated"
    case b = "B – Referral Refused"
    case c = "C – Services Refused"
    case d = "D – Services Initiated"
    case e = "E – Services Continued"
    case f = "F – Continued w/Changes"
    case g = "G – Discontinued"
    case h = "H – Not Delivered"
    case i = "I – Goal Achieved"
}

enum ProblemStatus: String, Codable, CaseIterable {
    case active   = "Active"
    case resolved = "Resolved"
    case ongoing  = "Ongoing"
    case onHold   = "On Hold"
    case notApplicable = "N/A"
}

// PSC Codes from the MCWP form
enum PSCCode: String, Codable, CaseIterable {
    case none       = "— Select —"
    case w          = "W – Medi-Cal Waiver"
    case one        = "1 – Private / 3rd Party"
    case three      = "3 – Medi-Cal"
    case four       = "4 – Medicare"
    case five       = "5 – Multiple Sources"
    case six        = "6 – Other"
    case seven      = "7 – Care Title I/II"
    case eight      = "8 – HOPWA"

    var shortLabel: String {
        switch self {
        case .none:  return "—"
        case .w:     return "W"
        case .one:   return "1"
        case .three: return "3"
        case .four:  return "4"
        case .five:  return "5"
        case .six:   return "6"
        case .seven: return "7"
        case .eight: return "8"
        }
    }
}

struct CarePlanIntervention: Codable, Identifiable {
    var id          = UUID()
    var text        = ""
    var pscCode     = PSCCode.none
    var startDate   = ""
    var evalCode    = EvalCode.none
    var notes       = ""
    var isCustom    = false   // true = typed by nurse, false = pre-populated from form
}

struct CarePlanProblem: Codable, Identifiable {
    var id              = UUID()
    var title           = ""
    var status          = ProblemStatus.notApplicable
    var dateIdentified  = ""
    var goals: [String] = []
    var customGoal      = ""
    var interventions: [CarePlanIntervention] = []
    var comments        = ""
    var isCustom        = false   // true = nurse-created, false = pre-populated
    var isActive: Bool { status == .active || status == .ongoing }
}

struct CarePlan: Codable, Identifiable {
    var id              = UUID()
    var participantID   = UUID()
    var isDeleted       = false
    var deletedAt: Date? = nil
    var createdAt       = Date()
    var updatedAt       = Date()

    var seriesNumber    = ""
    var planStartDate   = ""
    var planEndDate     = ""
    var rnCaseManager   = ""
    var swCaseManager   = ""

    var problems: [CarePlanProblem] = CarePlan.defaultProblems()

    var signatureDate   = ""
    var planDiscussed   = false
    var discussedDate   = ""
    var additionalNotes = ""

    var activeProblems: [CarePlanProblem] {
        problems.filter { $0.isActive }
    }

    // ── Pre-populated problem library from the form ───────────────────────────
    static func defaultProblems() -> [CarePlanProblem] {
        [
            problem("COMPROMISED IMMUNE STATUS",
                goals: [
                    "Will be able to maintain optimal health",
                    "Will be able to advocate for self",
                    "Will be able to report signs/symptoms of opportunistic infections",
                    "Will achieve and maintain viral suppression"
                ],
                interventions: [
                    "Monitor Primary Physician visit/care at least quarterly & PRN",
                    "RN & SW/CM reassess at least every 30 days",
                    "Contact in between reassessments PRN",
                    "Specialty Care quarterly & PRN by specialist",
                    "Monitor CD4 and viral load per MD orders",
                    "Education on signs/symptoms of OIs",
                    "Ongoing assessment by NCM"
                ]),
            problem("COMPLICATED MEDICATION REGIMEN",
                goals: [
                    "Will have access to prescribed medication",
                    "Will show adherence to medication regimen",
                    "Will report side effects or concerns to provider",
                    "Will achieve >95% ART adherence"
                ],
                interventions: [
                    "Medication adherence education/monitoring by RNCM q 30 days",
                    "Medication delivery by pharmacy",
                    "ADAP services re-certification annually",
                    "Pill box/medication organizer provided",
                    "Medication reminder system/app established",
                    "Adherence counseling and barrier identification",
                    "Directly Observed Therapy if indicated",
                    "Ongoing assessment by NCM"
                ]),
            problem("POTENTIAL SPREAD OF HIV / TRANSMISSION RISK",
                goals: [
                    "Will reduce risk of disease transmission",
                    "Will understand transmission prevention methods",
                    "Will engage in harm reduction practices",
                    "Will achieve undetectable viral load (U=U education)"
                ],
                interventions: [
                    "California Partner Notification Program",
                    "Health Education on HIV transmission and infection control",
                    "Safer sex education and supplies",
                    "PrEP/PEP education for partners",
                    "Syringe services program referral if applicable",
                    "U=U (Undetectable = Untransmittable) education",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("IMMUNIZATION",
                goals: [
                    "Will obtain immunizations PRN",
                    "Will maintain up-to-date vaccination status",
                    "Will understand importance of immunizations for immunocompromised"
                ],
                interventions: [
                    "Influenza Vaccine annually",
                    "Hepatitis B series",
                    "Hepatitis A Vaccine",
                    "Pneumococcal Vaccines (PCV13, PPSV23)",
                    "COVID-19 Vaccine/Booster",
                    "Shingles Vaccine (if CD4 >200)",
                    "Tdap Vaccine",
                    "Ongoing assessment by NCM"
                ]),
            problem("DIABETES MELLITUS",
                goals: [
                    "Will maintain blood glucose within target range",
                    "Will demonstrate understanding of diabetes self-management",
                    "Will achieve HbA1c goal as determined by provider",
                    "Will prevent or minimize diabetes-related complications"
                ],
                interventions: [
                    "Endocrinology/Diabetes specialist referral",
                    "Diabetes Self-Management Education (DSME)",
                    "Blood glucose monitoring supplies provided",
                    "Medication management and insulin teaching if applicable",
                    "Diabetic diet education and meal planning",
                    "Foot care education and regular foot exams",
                    "Annual eye exam for diabetic retinopathy",
                    "Monitor renal function per MD orders",
                    "Ongoing assessment by NCM"
                ]),
            problem("HYPERTENSION",
                goals: [
                    "Will maintain blood pressure within target range",
                    "Will understand importance of BP control",
                    "Will adhere to antihypertensive medication regimen",
                    "Will implement lifestyle modifications"
                ],
                interventions: [
                    "Blood pressure monitoring and documentation",
                    "Home BP monitor provided/education",
                    "Medication adherence education",
                    "Low sodium diet education (DASH diet)",
                    "Weight management counseling",
                    "Smoking cessation if applicable",
                    "Cardiology referral if indicated",
                    "Ongoing assessment by NCM"
                ]),
            problem("CARDIOVASCULAR DISEASE",
                goals: [
                    "Will maintain cardiac stability",
                    "Will recognize and report cardiac symptoms",
                    "Will adhere to cardiac medication regimen",
                    "Will reduce modifiable cardiovascular risk factors"
                ],
                interventions: [
                    "Cardiology follow-up per MD orders",
                    "Cardiac medication management",
                    "Heart healthy diet education",
                    "Cardiac rehabilitation referral if indicated",
                    "Daily weight monitoring for CHF",
                    "Symptom recognition education (chest pain, SOB, edema)",
                    "Lipid management and statin therapy monitoring",
                    "Ongoing assessment by NCM"
                ]),
            problem("RESPIRATORY / ASTHMA / COPD",
                goals: [
                    "Will maintain optimal respiratory function",
                    "Will demonstrate proper inhaler technique",
                    "Will recognize and respond to respiratory distress",
                    "Will reduce frequency of exacerbations"
                ],
                interventions: [
                    "Pulmonology referral if indicated",
                    "Inhaler technique education and return demonstration",
                    "Asthma/COPD Action Plan development",
                    "Peak flow monitoring if applicable",
                    "Smoking cessation counseling and resources",
                    "Home nebulizer/oxygen per MD orders",
                    "Trigger avoidance education",
                    "Pneumonia and flu vaccination",
                    "Ongoing assessment by NCM"
                ]),
            problem("CHRONIC KIDNEY DISEASE",
                goals: [
                    "Will maintain stable renal function",
                    "Will adhere to renal diet and fluid restrictions",
                    "Will understand signs of worsening kidney function",
                    "Will attend nephrology appointments as scheduled"
                ],
                interventions: [
                    "Nephrology referral and follow-up",
                    "Renal diet education (low sodium, potassium, phosphorus)",
                    "Medication review for nephrotoxic drugs",
                    "Monitor lab values (BUN, Cr, GFR, electrolytes)",
                    "Dialysis access planning if indicated",
                    "Fluid restriction education if applicable",
                    "Blood pressure control optimization",
                    "Ongoing assessment by NCM"
                ]),
            problem("HEPATITIS C CO-INFECTION",
                goals: [
                    "Will complete Hepatitis C treatment if eligible",
                    "Will achieve sustained virologic response (SVR)",
                    "Will understand liver health and monitoring needs",
                    "Will avoid hepatotoxic substances"
                ],
                interventions: [
                    "Hepatology/GI specialist referral",
                    "HCV treatment coordination with HIV provider",
                    "Liver function monitoring",
                    "Hepatocellular carcinoma screening if cirrhotic",
                    "Alcohol cessation counseling",
                    "Hepatitis A & B vaccination if not immune",
                    "Fibrosis staging (FibroScan, labs)",
                    "Ongoing assessment by NCM"
                ]),
            problem("CHRONIC LIVER DISEASE / CIRRHOSIS",
                goals: [
                    "Will maintain stable liver function",
                    "Will avoid hepatotoxic substances and medications",
                    "Will recognize and report signs of decompensation",
                    "Will adhere to cirrhosis management plan"
                ],
                interventions: [
                    "Hepatology/GI specialist follow-up",
                    "Hepatocellular carcinoma surveillance",
                    "Esophageal varices screening if indicated",
                    "Lactulose/Rifaximin for hepatic encephalopathy if needed",
                    "Low sodium diet for ascites management",
                    "Alcohol and substance use cessation",
                    "Medication review to avoid hepatotoxins",
                    "Ongoing assessment by NCM"
                ]),
            problem("NUTRITIONAL NEEDS / WEIGHT MAINTENANCE",
                goals: [
                    "Will have access to adequate nutritional resources",
                    "Will maintain optimum weight for height",
                    "Will have adequate caloric and protein intake",
                    "Will address food insecurity"
                ],
                interventions: [
                    "Nutritional counseling",
                    "Access to food banks",
                    "Access to food box/subsidy",
                    "Meal service or delivery",
                    "High Calorie Liquid Supplements",
                    "Provide food vouchers",
                    "CalFresh/SNAP application assistance",
                    "Ongoing assessment by NCM"
                ]),
            problem("OBESITY / WEIGHT MANAGEMENT",
                goals: [
                    "Will achieve gradual weight loss toward healthy BMI",
                    "Will understand relationship between weight and health",
                    "Will engage in regular physical activity as tolerated",
                    "Will make sustainable dietary changes"
                ],
                interventions: [
                    "Nutritional counseling and meal planning",
                    "Weight management program referral",
                    "Physical activity counseling and goal setting",
                    "Bariatric surgery evaluation if indicated",
                    "Monitor weight and BMI regularly",
                    "Address emotional/stress eating patterns",
                    "GLP-1 medication evaluation if appropriate",
                    "Ongoing assessment by NCM"
                ]),
            problem("PHYSICAL ACTIVITY / CARDIOVASCULAR FITNESS",
                goals: [
                    "Will improve cardiovascular functioning",
                    "Will engage in regular physical activity as tolerated",
                    "Will achieve weight reduction through increased activity",
                    "Will incorporate daily movement into routine"
                ],
                interventions: [
                    "Daily walking program",
                    "Group exercise classes referral",
                    "Gym membership assistance/referral",
                    "Physical therapy for exercise program development",
                    "Cardiac clearance for exercise if indicated",
                    "Activity tracking and goal setting",
                    "Chair exercises or seated activity program if mobility limited",
                    "Ongoing assessment by NCM"
                ]),
            problem("HIV WASTING / UNINTENTIONAL WEIGHT LOSS",
                goals: [
                    "Will prevent further weight loss",
                    "Will regain weight toward baseline/healthy weight",
                    "Will identify and address causes of weight loss",
                    "Will maintain adequate nutritional intake"
                ],
                interventions: [
                    "Evaluate for opportunistic infections or malignancy",
                    "High calorie/high protein diet education",
                    "Oral nutritional supplements (Ensure, Boost)",
                    "Appetite stimulant evaluation (Megace, Marinol)",
                    "Testosterone replacement if indicated",
                    "Treat underlying causes (depression, OIs, GI issues)",
                    "Weekly weight monitoring",
                    "Ongoing assessment by NCM"
                ]),
            problem("CHRONIC PAIN MANAGEMENT",
                goals: [
                    "Will have access to assistance with pain control",
                    "Pain level will be maintained at tolerable level",
                    "Will be able to perform daily activities with manageable pain",
                    "Will use multimodal pain management strategies"
                ],
                interventions: [
                    "Pain Management specialist referral",
                    "Pain medication management per MD orders",
                    "Acupuncture services",
                    "Therapeutic Massage services",
                    "PT/OT for pain management techniques",
                    "Non-pharmacological pain strategies education",
                    "TENS unit if indicated",
                    "Pain agreement/controlled substance monitoring",
                    "Ongoing assessment by NCM"
                ]),
            problem("PERIPHERAL NEUROPATHY",
                goals: [
                    "Will manage neuropathic pain effectively",
                    "Will prevent injury related to decreased sensation",
                    "Will maintain mobility and function despite neuropathy",
                    "Will adhere to neuropathy medication regimen"
                ],
                interventions: [
                    "Neurology referral if indicated",
                    "Neuropathic pain medication management",
                    "Foot care education and regular foot exams",
                    "Protective footwear recommendations",
                    "Fall prevention strategies",
                    "Physical therapy for gait and balance",
                    "Vitamin B12 supplementation if deficient",
                    "Ongoing assessment by NCM"
                ]),
            problem("FALLS / FALL RISK",
                goals: [
                    "Will remain free from falls",
                    "Will identify and modify fall risk factors",
                    "Will maintain safe home environment",
                    "Will use assistive devices appropriately"
                ],
                interventions: [
                    "Fall risk assessment and documentation",
                    "Home safety evaluation and modifications",
                    "PT/OT for strength, balance, and gait training",
                    "Assistive device evaluation (cane, walker)",
                    "Medication review for fall-risk medications",
                    "Vision and hearing evaluation",
                    "Grab bars, shower chair, bed rails as needed",
                    "Fall prevention education",
                    "Ongoing assessment by NCM"
                ]),
            problem("FUNCTIONAL STATUS / SELF-CARE DEFICIT",
                goals: [
                    "Will be able to meet domestic and personal care needs",
                    "Will maintain maximum independence in ADLs",
                    "Will have adequate support for IADLs",
                    "Will maintain dignity and quality of life"
                ],
                interventions: [
                    "In-Home Supportive Services (IHSS)",
                    "Volunteer services",
                    "Homemaker/Attendant Care services",
                    "Personal care assistance coordination",
                    "Adaptive equipment evaluation/provision",
                    "PT/OT for ADL training and strengthening",
                    "Caregiver training and support",
                    "Ongoing assessment by NCM"
                ]),
            problem("MOBILITY IMPAIRMENT",
                goals: [
                    "Will achieve safe & maximum mobility within limitations",
                    "Will have appropriate assistive devices",
                    "Will maintain safety in home environment",
                    "Will prevent further mobility decline"
                ],
                interventions: [
                    "PT/OT per MD orders",
                    "DME evaluation and provision (wheelchair, walker, cane)",
                    "Home modifications (ramps, grab bars, stair lift)",
                    "Fall prevention education and strategies",
                    "Transfer training for patient and caregivers",
                    "Mobility aid fitting and training",
                    "Exercise program for strength maintenance",
                    "Ongoing assessment by NCM"
                ]),
            problem("COMPLEX SKILLED NURSING CARE",
                goals: [
                    "Will receive skilled nursing services and/or treatments",
                    "Will maintain stability of medical condition",
                    "Will have care needs met in least restrictive setting"
                ],
                interventions: [
                    "Skilled Nursing visits per MD orders",
                    "Skilled Nursing Facility placement if indicated",
                    "Hospice services: In-Home or Residential",
                    "Home Health services",
                    "Wound care per MD orders",
                    "IV therapy/infusion services",
                    "Catheter care/ostomy care",
                    "Ongoing assessment by NCM"
                ]),
            problem("MENTAL HEALTH / DEPRESSION",
                goals: [
                    "Will maintain optimal mental health",
                    "Will have access to mental health services",
                    "Will develop effective coping strategies",
                    "Will report improved mood and functioning"
                ],
                interventions: [
                    "Psychiatry referral for medication management",
                    "Individual therapy/counseling",
                    "Attend Support Groups",
                    "PHQ-9 screening and monitoring",
                    "Antidepressant medication monitoring",
                    "Crisis intervention services and safety planning",
                    "Wellness Program",
                    "Ongoing assessment by SWCM"
                ]),
            problem("ANXIETY DISORDER",
                goals: [
                    "Will manage anxiety symptoms effectively",
                    "Will learn and utilize anxiety reduction techniques",
                    "Will maintain functioning despite anxiety",
                    "Will adhere to anxiety treatment plan"
                ],
                interventions: [
                    "Psychiatry referral if indicated",
                    "Therapy/counseling for anxiety (CBT, etc.)",
                    "GAD-7 screening and monitoring",
                    "Medication management if prescribed",
                    "Relaxation techniques education",
                    "Trigger identification and management",
                    "Support group referral",
                    "Ongoing assessment by SWCM"
                ]),
            problem("PTSD / TRAUMA HISTORY",
                goals: [
                    "Will process trauma in safe therapeutic environment",
                    "Will develop healthy coping mechanisms",
                    "Will reduce frequency/intensity of PTSD symptoms",
                    "Will feel safe and supported in care"
                ],
                interventions: [
                    "Trauma-informed care approach by all providers",
                    "Referral to trauma-specialized therapist",
                    "PTSD screening (PCL-5)",
                    "Safety planning and crisis resources",
                    "EMDR or other evidence-based trauma therapy",
                    "Psychiatric evaluation for medication if indicated",
                    "Avoid re-traumatization in care delivery",
                    "Ongoing assessment by SWCM"
                ]),
            problem("COGNITIVE IMPAIRMENT / HIV-ASSOCIATED NEUROCOGNITIVE DISORDER",
                goals: [
                    "Will maintain maximum cognitive function",
                    "Will have appropriate support for cognitive deficits",
                    "Will maintain safety related to cognitive impairment",
                    "Will have decision-making capacity assessed as needed"
                ],
                interventions: [
                    "Neurology referral for evaluation",
                    "Neuropsychological testing if indicated",
                    "Optimize ART for CNS penetration",
                    "Memory aids and compensatory strategies",
                    "Medication management assistance",
                    "Caregiver/family education and support",
                    "Safety evaluation (driving, finances, etc.)",
                    "Ongoing assessment by NCM"
                ]),
            problem("SUBSTANCE USE DISORDER",
                goals: [
                    "Will reduce harm associated with substance use",
                    "Will have access to treatment when ready",
                    "Will maintain safety while using substances",
                    "Will work toward recovery goals at own pace"
                ],
                interventions: [
                    "Motivational interviewing and stages of change assessment",
                    "Harm reduction services and education",
                    "Detox treatment referral when ready",
                    "Inpatient/Outpatient Rehab",
                    "MAT (Methadone, Suboxone, Vivitrol) referral",
                    "12-step groups, NA/AA Meetings",
                    "Syringe services program referral",
                    "Naloxone (Narcan) provision and training",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("ALCOHOL USE DISORDER",
                goals: [
                    "Will reduce harm associated with alcohol use",
                    "Will understand impact of alcohol on HIV and liver",
                    "Will engage in treatment when ready",
                    "Will maintain safety and reduce high-risk drinking"
                ],
                interventions: [
                    "AUDIT-C screening and monitoring",
                    "Brief intervention and motivational interviewing",
                    "Detox referral if medically indicated",
                    "Alcohol treatment program referral",
                    "AA meetings and sponsor support",
                    "Medication for AUD if appropriate (Naltrexone, etc.)",
                    "Liver function monitoring",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("TOBACCO / NICOTINE USE",
                goals: [
                    "Will reduce tobacco/nicotine use",
                    "Will engage with smoking cessation resources when ready",
                    "Will understand impact of smoking on health",
                    "Will achieve tobacco-free status when ready"
                ],
                interventions: [
                    "Assess readiness to quit at each visit",
                    "Smoking cessation counseling (5 A's)",
                    "Nicotine replacement therapy (patch, gum, lozenge)",
                    "Prescription cessation medications (Chantix, Wellbutrin)",
                    "Quitline referral (1-800-NO-BUTTS)",
                    "Harm reduction if not ready to quit",
                    "Ongoing assessment by NCM"
                ]),
            problem("POOR ENGAGEMENT WITH MEDICAL CARE",
                goals: [
                    "Will attend scheduled medical appointments",
                    "Will establish trusting relationship with care team",
                    "Will actively participate in treatment decisions",
                    "Will communicate barriers to engagement"
                ],
                interventions: [
                    "Identify and address barriers to care (transportation, etc.)",
                    "Appointment reminders (calls, texts)",
                    "Accompany to appointments if needed",
                    "Care coordination with all providers",
                    "Motivational interviewing re: engagement",
                    "Patient-centered care planning",
                    "Address social determinants affecting engagement",
                    "Flexible scheduling options",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("OUT OF HIV CARE / RE-ENGAGEMENT",
                goals: [
                    "Will re-establish HIV primary care",
                    "Will restart ART medication regimen",
                    "Will achieve viral suppression",
                    "Will maintain consistent engagement in care"
                ],
                interventions: [
                    "HIV provider appointment scheduling",
                    "ART restart with resistance testing",
                    "Identify reasons for falling out of care",
                    "Address barriers to re-engagement",
                    "Intensive case management during re-engagement",
                    "Peer support/navigation services",
                    "Incentives for appointment attendance if available",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("NEWLY DIAGNOSED HIV",
                goals: [
                    "Will understand HIV diagnosis and prognosis",
                    "Will initiate ART as soon as possible",
                    "Will cope with diagnosis in healthy manner",
                    "Will disclose status to appropriate supports"
                ],
                interventions: [
                    "HIV education and counseling post-diagnosis",
                    "Rapid ART initiation",
                    "Mental health support and assessment",
                    "Linkage to HIV case management",
                    "Peer support and mentorship",
                    "Partner notification and testing assistance",
                    "Benefits enrollment (ADAP, Medi-Cal, etc.)",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("DENTAL CARE",
                goals: [
                    "Will have access to regular dental care",
                    "Will maintain adequate oral health",
                    "Will address dental problems promptly"
                ],
                interventions: [
                    "Use RW dental services",
                    "Use of private dentist",
                    "Dental referral for urgent issues",
                    "Oral hygiene education",
                    "Denti-Cal enrollment assistance",
                    "Ongoing assessment by NCM"
                ]),
            problem("VISION CARE",
                goals: [
                    "Will have access to regular vision care",
                    "Will have corrective lenses as needed",
                    "Will monitor for HIV-related eye conditions"
                ],
                interventions: [
                    "Annual eye exam referral",
                    "CMV retinitis screening if severely immunocompromised",
                    "Eyeglasses assistance programs",
                    "Low vision resources if indicated",
                    "Ongoing assessment by NCM"
                ]),
            problem("MEDICAL INSURANCE / BENEFITS",
                goals: [
                    "Will have access to public or private insurance",
                    "Will maintain active benefits without lapse",
                    "Will understand benefit options and coverage"
                ],
                interventions: [
                    "Benefits Counseling",
                    "Medi-Cal application/renewal assistance",
                    "Medicare enrollment assistance",
                    "ADAP enrollment/re-certification",
                    "Covered California enrollment if applicable",
                    "Ryan White eligibility determination",
                    "Legal Referral Panel for denials/appeals",
                    "Ongoing assessment by SWCM"
                ]),
            problem("FINANCIAL INSTABILITY",
                goals: [
                    "Will be able to manage financial resources",
                    "Will have decreased risk for financial exploitation",
                    "Will access financial assistance programs",
                    "Will meet basic financial needs"
                ],
                interventions: [
                    "SSI/SSDI application assistance",
                    "Representative Payee setup if indicated",
                    "Emergency financial assistance (rent, utilities)",
                    "CalWORKs/General Assistance application",
                    "Financial literacy education",
                    "Budgeting assistance",
                    "Utility assistance programs (LIHEAP)",
                    "Ongoing assessment by SWCM"
                ]),
            problem("LEGAL ISSUES",
                goals: [
                    "Will be able to obtain legal information and advocacy",
                    "Will complete necessary legal documents",
                    "Will resolve outstanding legal issues"
                ],
                interventions: [
                    "Legal Referral Panel",
                    "Private Attorney referral",
                    "Advance Healthcare Directive completion",
                    "Power of Attorney documentation",
                    "POLST form completion if appropriate",
                    "Immigration legal services if needed",
                    "Criminal justice navigation if applicable",
                    "Ongoing assessment by SWCM"
                ]),
            problem("HOUSING INSTABILITY / HOMELESSNESS",
                goals: [
                    "Will have safe and stable housing",
                    "Will avoid eviction or loss of housing",
                    "Will access housing resources and subsidies"
                ],
                interventions: [
                    "Housing subsidy programs (HOPWA, Section 8)",
                    "Placement into NF, RCFCI, B&C Homes if indicated",
                    "Motel Vouchers for emergency shelter",
                    "Eviction prevention intervention",
                    "Housing navigation and search assistance",
                    "Rental assistance programs",
                    "Homeless services coordination",
                    "Ongoing assessment by SWCM"
                ]),
            problem("TRANSPORTATION BARRIERS",
                goals: [
                    "Will be able to access transportation to appointments",
                    "Will have reliable transportation options",
                    "Transportation will not be barrier to care"
                ],
                interventions: [
                    "Medi-Cal transportation benefit enrollment",
                    "Gas vouchers",
                    "Bus passes/tokens",
                    "Volunteer driver program",
                    "Ride-share assistance (Lyft, Uber Health)",
                    "Paratransit enrollment if eligible",
                    "Appointment coordination for transportation",
                    "Ongoing assessment by SWCM"
                ]),
            problem("SOCIAL ISOLATION / LACK OF SUPPORT",
                goals: [
                    "Will have adequate social support system",
                    "Will reduce feelings of isolation",
                    "Will engage in meaningful social activities"
                ],
                interventions: [
                    "Support group referral",
                    "Peer support program",
                    "Volunteer visitor program",
                    "Community center/senior center referral",
                    "Phone check-in program",
                    "Friendly caller/visitor services",
                    "Faith-based community connections if desired",
                    "Ongoing assessment by SWCM"
                ]),
            problem("DEPENDENT CARE / FAMILY NEEDS",
                goals: [
                    "Health needs are not at risk while managing family",
                    "Will have support for caregiving responsibilities",
                    "Family will have access to resources"
                ],
                interventions: [
                    "Respite Care services",
                    "Family counseling referral",
                    "Childcare assistance",
                    "Child welfare/CPS coordination if applicable",
                    "Family support group referral",
                    "Parenting resources and education",
                    "Ongoing assessment by SWCM"
                ]),
            problem("CAREGIVER STRESS / BURDEN",
                goals: [
                    "Caregiver will have adequate support",
                    "Caregiver stress will be manageable",
                    "Caregiver will have access to respite"
                ],
                interventions: [
                    "Caregiver needs assessment",
                    "Respite care coordination",
                    "Caregiver support group referral",
                    "Caregiver education and training",
                    "IHSS authorization optimization",
                    "Community resources for caregivers",
                    "Ongoing assessment by SWCM"
                ]),
            problem("PET CARE",
                goals: [
                    "Decreased risk of infection from pet care",
                    "Pet will be able to remain at home",
                    "Will have support for pet care needs"
                ],
                interventions: [
                    "Pet care assistance provisions",
                    "Animal rescue/adoption services if needed",
                    "Pet food assistance (PAWS, etc.)",
                    "Veterinary care assistance",
                    "Education on pet safety with immunosuppression",
                    "Ongoing assessment by NCM"
                ]),
            problem("EDUCATION / HEALTH LITERACY",
                goals: [
                    "Will understand disease process and medications",
                    "Will be able to participate in self-care",
                    "Will have health information in accessible format"
                ],
                interventions: [
                    "Health education at appropriate literacy level",
                    "Teach-back method to confirm understanding",
                    "Written materials in preferred language",
                    "Visual aids and demonstration",
                    "Family/caregiver education",
                    "Ongoing assessment by NCM"
                ]),
            problem("RISK ASSESSMENT & SAFETY",
                goals: [
                    "To decrease harm or potential for harm to client",
                    "Ensure client's basic safety and well-being",
                    "Promote a positive quality of life"
                ],
                interventions: [
                    "APS referral if abuse/neglect suspected",
                    "CPS referral if children at risk",
                    "Safety planning",
                    "Crisis intervention",
                    "Domestic violence resources if applicable",
                    "Suicide risk assessment and intervention",
                    "Ongoing assessment by NCM/SWCM"
                ]),
            problem("END OF LIFE / PALLIATIVE CARE",
                goals: [
                    "Will have wishes for end of life care documented",
                    "Will have access to palliative/comfort care",
                    "Will maintain dignity and quality of life",
                    "Family will be supported through end of life"
                ],
                interventions: [
                    "Goals of care discussion",
                    "Advance Directive completion",
                    "POLST form completion",
                    "Palliative care consultation",
                    "Hospice referral when appropriate",
                    "Spiritual care and chaplain services",
                    "Family support and bereavement resources",
                    "Ongoing assessment by NCM/SWCM"
                ]),
        ]
    }

    private static func problem(_ title: String,
                                 goals: [String],
                                 interventions: [String]) -> CarePlanProblem {
        var p = CarePlanProblem()
        p.title = title
        p.goals = goals
        p.interventions = interventions.map {
            CarePlanIntervention(text: $0)
        }
        return p
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Wizard & Templates
// ─────────────────────────────────────────────────────────────────────────────

/// A named template the nurse can pick to pre-activate a curated set of problems.
struct CarePlanTemplate: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let color: Color
    let description: String
    let problemTitles: [String]   // matched against CarePlan.defaultProblems() by title
}

extension CarePlanTemplate {
    static let all: [CarePlanTemplate] = [
        CarePlanTemplate(
            name: "Newly Diagnosed HIV",
            icon: "plus.circle.fill",
            color: .red,
            description: "For patients newly diagnosed. Covers engagement, ART initiation, transmission risk, benefits, and mental health.",
            problemTitles: [
                "NEWLY DIAGNOSED HIV",
                "COMPLICATED MEDICATION REGIMEN",
                "POTENTIAL SPREAD OF HIV / TRANSMISSION RISK",
                "IMMUNIZATION",
                "MENTAL HEALTH / DEPRESSION",
                "MEDICAL INSURANCE / BENEFITS",
                "EDUCATION / HEALTH LITERACY",
                "RISK ASSESSMENT & SAFETY"
            ]
        ),
        CarePlanTemplate(
            name: "Re-Engagement / Out of Care",
            icon: "arrow.counterclockwise.circle.fill",
            color: .orange,
            description: "For patients returning to HIV care after a gap. Prioritizes linkage, ART restart, and barrier removal.",
            problemTitles: [
                "OUT OF HIV CARE / RE-ENGAGEMENT",
                "COMPLICATED MEDICATION REGIMEN",
                "COMPROMISED IMMUNE STATUS",
                "POOR ENGAGEMENT WITH MEDICAL CARE",
                "MENTAL HEALTH / DEPRESSION",
                "TRANSPORTATION BARRIERS",
                "HOUSING INSTABILITY / HOMELESSNESS"
            ]
        ),
        CarePlanTemplate(
            name: "High Complexity / Multi-Morbidity",
            icon: "waveform.path.ecg",
            color: .purple,
            description: "For patients with multiple chronic conditions alongside HIV. Comprehensive medical and social support.",
            problemTitles: [
                "COMPROMISED IMMUNE STATUS",
                "COMPLICATED MEDICATION REGIMEN",
                "DIABETES MELLITUS",
                "HYPERTENSION",
                "CARDIOVASCULAR DISEASE",
                "CHRONIC KIDNEY DISEASE",
                "NUTRITIONAL NEEDS / WEIGHT MAINTENANCE",
                "MENTAL HEALTH / DEPRESSION",
                "FUNCTIONAL STATUS / SELF-CARE DEFICIT",
                "TRANSPORTATION BARRIERS"
            ]
        ),
        CarePlanTemplate(
            name: "Mental Health & Substance Use",
            icon: "brain.head.profile",
            color: .indigo,
            description: "For patients where mental health or SUD is the primary driver of care complexity.",
            problemTitles: [
                "MENTAL HEALTH / DEPRESSION",
                "ANXIETY DISORDER",
                "PTSD / TRAUMA HISTORY",
                "SUBSTANCE USE DISORDER",
                "ALCOHOL USE DISORDER",
                "COMPLICATED MEDICATION REGIMEN",
                "COMPROMISED IMMUNE STATUS",
                "RISK ASSESSMENT & SAFETY",
                "SOCIAL ISOLATION / LACK OF SUPPORT"
            ]
        ),
        CarePlanTemplate(
            name: "Housing & Social Determinants",
            icon: "house.fill",
            color: .teal,
            description: "For patients whose primary barriers are social — housing, food, finances, and transportation.",
            problemTitles: [
                "HOUSING INSTABILITY / HOMELESSNESS",
                "NUTRITIONAL NEEDS / WEIGHT MAINTENANCE",
                "TRANSPORTATION BARRIERS",
                "FINANCIAL INSTABILITY",
                "MEDICAL INSURANCE / BENEFITS",
                "SOCIAL ISOLATION / LACK OF SUPPORT",
                "COMPROMISED IMMUNE STATUS",
                "COMPLICATED MEDICATION REGIMEN"
            ]
        ),
        CarePlanTemplate(
            name: "Aging / Functional Decline",
            icon: "figure.walk.motion",
            color: .brown,
            description: "For older patients or those with significant functional decline. Emphasizes ADLs, safety, and care support.",
            problemTitles: [
                "FUNCTIONAL STATUS / SELF-CARE DEFICIT",
                "MOBILITY IMPAIRMENT",
                "FALLS / FALL RISK",
                "CHRONIC PAIN MANAGEMENT",
                "COMPLEX SKILLED NURSING CARE",
                "COGNITIVE IMPAIRMENT / HIV-ASSOCIATED NEUROCOGNITIVE DISORDER",
                "NUTRITIONAL NEEDS / WEIGHT MAINTENANCE",
                "COMPROMISED IMMUNE STATUS",
                "END OF LIFE / PALLIATIVE CARE"
            ]
        ),
        CarePlanTemplate(
            name: "Viral Suppression Focus",
            icon: "chart.line.downtrend.xyaxis",
            color: .green,
            description: "For patients who are unsuppressed or have adherence challenges. Targets ART engagement and barriers.",
            problemTitles: [
                "COMPROMISED IMMUNE STATUS",
                "COMPLICATED MEDICATION REGIMEN",
                "POTENTIAL SPREAD OF HIV / TRANSMISSION RISK",
                "POOR ENGAGEMENT WITH MEDICAL CARE",
                "MENTAL HEALTH / DEPRESSION",
                "SUBSTANCE USE DISORDER",
                "TRANSPORTATION BARRIERS"
            ]
        ),
    ]
}

/// Wizard answers — used to auto-suggest problems before the nurse finalizes
struct CarePlanWizardAnswers {
    // HIV status
    var isVirallySuppressed      = true
    var onART                    = true
    var cd4Below200              = false
    var recentlyOutOfCare        = false
    var newlyDiagnosed           = false

    // Medical
    var hasDiabetes              = false
    var hasHypertension          = false
    var hasCardiovascular        = false
    var hasCKD                   = false
    var hasHepatitisC            = false
    var hasChronicPain           = false
    var hasNeuropathy            = false
    var hasRespiratoryDisease    = false
    var hasLiverDisease          = false
    var hasHIVWasting            = false
    var isObese                  = false
    var hasCognitiveImpairment   = false

    // Mental health
    var hasDepression            = false
    var hasAnxiety               = false
    var hasPTSD                  = false
    var hasSUD                   = false
    var hasAlcoholUse            = false
    var hasTobaccoUse            = false

    // Functional
    var hasADLDeficits           = false
    var hasMobilityImpairment    = false
    var hasFallRisk              = false
    var needsSkilledNursing      = false

    // Social
    var hasHousingInstability    = false
    var hasFoodInsecurity        = false
    var hasTransportationBarrier = false
    var hasFinancialInstability  = false
    var hasInsuranceGap          = false
    var isSociallyIsolated       = false
    var hasLegalIssues           = false
    var needsDentalCare          = false
    var needsVisionCare          = false
    var hasPetCare               = false
    var hasDependentCare         = false

    // Engagement
    var poorEngagement           = false
    var hasTraumaHistory         = false
    var hasLowHealthLiteracy     = false
    var hasSafetyRisk            = false
    var atEndOfLife              = false

    /// Derive suggested problem titles from answers
    var suggestedProblemTitles: [String] {
        var titles = [String]()

        // Always include core HIV problems
        titles.append("COMPROMISED IMMUNE STATUS")
        titles.append("COMPLICATED MEDICATION REGIMEN")
        titles.append("IMMUNIZATION")

        if newlyDiagnosed        { titles.append("NEWLY DIAGNOSED HIV") }
        if recentlyOutOfCare     { titles.append("OUT OF HIV CARE / RE-ENGAGEMENT") }
        if !isVirallySuppressed  { titles.append("POTENTIAL SPREAD OF HIV / TRANSMISSION RISK") }
        if poorEngagement        { titles.append("POOR ENGAGEMENT WITH MEDICAL CARE") }

        if hasDiabetes           { titles.append("DIABETES MELLITUS") }
        if hasHypertension       { titles.append("HYPERTENSION") }
        if hasCardiovascular     { titles.append("CARDIOVASCULAR DISEASE") }
        if hasCKD                { titles.append("CHRONIC KIDNEY DISEASE") }
        if hasHepatitisC         { titles.append("HEPATITIS C CO-INFECTION") }
        if hasChronicPain        { titles.append("CHRONIC PAIN MANAGEMENT") }
        if hasNeuropathy         { titles.append("PERIPHERAL NEUROPATHY") }
        if hasRespiratoryDisease { titles.append("RESPIRATORY / ASTHMA / COPD") }
        if hasLiverDisease       { titles.append("CHRONIC LIVER DISEASE / CIRRHOSIS") }
        if hasHIVWasting         { titles.append("HIV WASTING / UNINTENTIONAL WEIGHT LOSS") }
        if isObese               { titles.append("OBESITY / WEIGHT MANAGEMENT") }
        if hasCognitiveImpairment { titles.append("COGNITIVE IMPAIRMENT / HIV-ASSOCIATED NEUROCOGNITIVE DISORDER") }

        if hasDepression         { titles.append("MENTAL HEALTH / DEPRESSION") }
        if hasAnxiety            { titles.append("ANXIETY DISORDER") }
        if hasPTSD || hasTraumaHistory { titles.append("PTSD / TRAUMA HISTORY") }
        if hasSUD                { titles.append("SUBSTANCE USE DISORDER") }
        if hasAlcoholUse         { titles.append("ALCOHOL USE DISORDER") }
        if hasTobaccoUse         { titles.append("TOBACCO / NICOTINE USE") }

        if hasADLDeficits        { titles.append("FUNCTIONAL STATUS / SELF-CARE DEFICIT") }
        if hasMobilityImpairment { titles.append("MOBILITY IMPAIRMENT") }
        if hasFallRisk           { titles.append("FALLS / FALL RISK") }
        if needsSkilledNursing   { titles.append("COMPLEX SKILLED NURSING CARE") }

        if hasHousingInstability { titles.append("HOUSING INSTABILITY / HOMELESSNESS") }
        if hasFoodInsecurity     { titles.append("NUTRITIONAL NEEDS / WEIGHT MAINTENANCE") }
        if hasTransportationBarrier { titles.append("TRANSPORTATION BARRIERS") }
        if hasFinancialInstability  { titles.append("FINANCIAL INSTABILITY") }
        if hasInsuranceGap          { titles.append("MEDICAL INSURANCE / BENEFITS") }
        if isSociallyIsolated       { titles.append("SOCIAL ISOLATION / LACK OF SUPPORT") }
        if hasLegalIssues           { titles.append("LEGAL ISSUES") }
        if needsDentalCare          { titles.append("DENTAL CARE") }
        if needsVisionCare          { titles.append("VISION CARE") }
        if hasPetCare               { titles.append("PET CARE") }
        if hasDependentCare         { titles.append("DEPENDENT CARE / FAMILY NEEDS") }

        if hasLowHealthLiteracy  { titles.append("EDUCATION / HEALTH LITERACY") }
        if hasSafetyRisk         { titles.append("RISK ASSESSMENT & SAFETY") }
        if atEndOfLife           { titles.append("END OF LIFE / PALLIATIVE CARE") }

        return titles
    }
}
