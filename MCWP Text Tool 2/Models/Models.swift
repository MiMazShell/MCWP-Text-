// Models.swift
// MCWP Nursing Documentation Tool
// All data structures for assessments, scales, and stored records.

import Foundation

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – CFA Score
// ─────────────────────────────────────────────────────────────────────────────

enum CFAScore: Int, Codable, CaseIterable, Identifiable {
    case totallyDependent   = 1
    case considerable       = 3
    case moderate           = 5
    case minimal            = 7
    case independent        = 11

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .totallyDependent: return "Totally Dependent"
        case .considerable:     return "Considerable Assistance"
        case .moderate:         return "Moderate Assistance"
        case .minimal:          return "Minimal Assistance"
        case .independent:      return "Independent"
        }
    }

    var color: String {   // SwiftUI color name
        switch self {
        case .totallyDependent: return "red"
        case .considerable:     return "orange"
        case .moderate:         return "yellow"
        case .minimal:          return "blue"
        case .independent:      return "green"
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Patient Demographics
// ─────────────────────────────────────────────────────────────────────────────

struct PatientDemographics: Codable {
    var lastName        = ""
    var firstName       = ""
    var middleName      = ""
    var preferredName   = ""
    var dateOfBirth     = ""
    var ssn4            = ""
    var mediCalID       = ""
    var medicareID      = ""
    var gender          = ""
    var sexualOrientation = ""
    var raceEthnicity   = ""
    var primaryPhone    = ""
    var alternatePhone  = ""
    var email           = ""
    var preferredContact = ""
    var livingSituation = ""

    // Emergency contact
    var ecName          = ""
    var ecRelationship  = ""
    var ecPhone         = ""
    var ecPhoneAlt      = ""

    var fullName: String {
        "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Language & Culture
// ─────────────────────────────────────────────────────────────────────────────

struct LanguageCulture: Codable {
    var primaryLanguage         = "English"
    var interpreterNeeded       = false
    var literacyLevel           = ""
    var religiousAffiliation    = ""
    var religiousAffectscare    = false
    var religiousCareDetail     = ""
    var culturalNotes           = ""
    var dietaryRestrictions: [String] = []
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – HIV Information
// ─────────────────────────────────────────────────────────────────────────────

struct HIVInfo: Codable {
    var diagnosisDate       = ""
    var ageAtDiagnosis      = ""
    var diagnosisMethod     = ""
    var aidsDiagnosis       = false
    var aidsDiagnosisDate   = ""
    var oiHistory           = false
    var oiList              = ""
    var cd4Count            = ""
    var cd4Date             = ""
    var viralLoad           = ""
    var viralLoadDate       = ""
    var onART               = false
    var artRegimen          = ""
    var virallySuppressed   = "Unknown"   // "Yes" / "No" / "Unknown"
    var notes               = ""
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Healthcare Providers
// ─────────────────────────────────────────────────────────────────────────────

struct Provider: Codable, Identifiable {
    var id          = UUID()
    var name        = ""
    var specialty   = ""
    var clinic      = ""
    var phone       = ""
    var fax         = ""
    var lastVisit   = ""
    var visitFrequency = ""
}

struct HealthcareProviders: Codable {
    var primaryCare     = Provider()
    var hivSpecialist   = Provider()
    var additional: [Provider] = []
    var pharmacyName    = ""
    var pharmacyPhone   = ""
    var pharmacyAddress = ""
    var pharmacyFax     = ""
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Drug Allergy
// ─────────────────────────────────────────────────────────────────────────────

struct DrugAllergy: Codable, Identifiable {
    var id          = UUID()
    var drugName    = ""
    var reaction    = ""
    var severity    = "Moderate"   // Mild / Moderate / Severe
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Functional Status (intake-level)
// ─────────────────────────────────────────────────────────────────────────────

struct FunctionalStatus: Codable {
    var adlNeeds: [String]      = []    // Bathing, Dressing, Toileting, etc.
    var iadlNeeds: [String]     = []    // Medications, Finances, etc.
    var mobilityStatus          = "Independent"
    var waiverServicesNeeded: [String] = []
    var substanceTobacco        = "Never"
    var substanceAlcohol        = "None"
    var substanceDrugs          = "None"
    var ivDrugUse               = "Never"
    var mentalHealthDx: [String] = []
    var currentlyInMHServices   = false
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Medical/Surgical History
// ─────────────────────────────────────────────────────────────────────────────

struct DiagnosisEntry: Codable, Identifiable {
    var id       = UUID()
    var name     = ""
    var status   = "Active"    // Active / Historical / Active & Historical
    var comments = ""
}

struct ProcedureEntry: Codable, Identifiable {
    var id           = UUID()
    var name         = ""
    var date         = ""
    var complications = ""
}

struct BodySystemRecord: Codable, Identifiable {
    var id          = UUID()
    var systemName  = ""
    var deniedAll   = false
    var diagnoses: [DiagnosisEntry]  = []
    var procedures: [ProcedureEntry] = []
    var notes       = ""
}

enum AcuteCareEventKind: String, Codable, CaseIterable, Identifiable {
    case emergencyDepartment = "Emergency Department Visit"
    case hospitalAdmission = "Hospital Admission"
    var id: String { rawValue }
}

enum EDDisposition: String, Codable, CaseIterable, Identifiable {
    case admitted = "Admitted"
    case dischargedHome = "Discharged Home"
    case observation = "Observation"
    case transferred = "Transferred"
    case other = "Other"
    var id: String { rawValue }
}

struct Hospitalization: Codable, Identifiable {
    var id          = UUID()
    var date        = ""
    var facility    = ""
    var reason      = ""
    var lengthOfStay = ""
    var kindRawValue = AcuteCareEventKind.hospitalAdmission.rawValue
    var dispositionRawValue = EDDisposition.dischargedHome.rawValue
    var admissionDate = ""
    var dischargeDate = ""
    var notes = ""

    var kind: AcuteCareEventKind {
        get { AcuteCareEventKind(rawValue: kindRawValue) ?? .hospitalAdmission }
        set { kindRawValue = newValue.rawValue }
    }

    var disposition: EDDisposition {
        get { EDDisposition(rawValue: dispositionRawValue) ?? .dischargedHome }
        set { dispositionRawValue = newValue.rawValue }
    }
}

struct MedicalHistory: Codable {
    var systems: [BodySystemRecord] = []
    var additionalConditions = ""
    var additionalProcedures = ""
    var hospitalizations: [Hospitalization] = []
    var finalNotes = ""
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – CFA Domain Assessment
// ─────────────────────────────────────────────────────────────────────────────

struct CFADomainResult: Codable, Identifiable {
    var id              = UUID()
    var domainNumber    = 0
    var domainName      = ""
    var score           = CFAScore.independent
    var suggestedScore  = CFAScore.independent
    var suggestedReasons: [String] = []
    var clinicianNotes  = ""
    var findings: [String: [String]] = [:]  // section -> [bullet points]
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Clinical Scales
// ─────────────────────────────────────────────────────────────────────────────

struct KatzADLResult: Codable {
    var bathing         = 1   // 1=Independent, 0=Dependent
    var dressing        = 1
    var toileting       = 1
    var transferring    = 1
    var continence      = 1
    var feeding         = 1

    var total: Int { bathing + dressing + toileting + transferring + continence + feeding }

    var interpretation: String {
        switch total {
        case 6:      return "Full Function — Independent in all six"
        case 4...5:  return "Moderate Impairment — Needs some assistance"
        case 2...3:  return "Severe Impairment — Needs significant assistance"
        default:     return "Very Severe Impairment — Very dependent"
        }
    }

    var dependentActivities: [String] {
        var dep: [String] = []
        if bathing     == 0 { dep.append("Bathing") }
        if dressing    == 0 { dep.append("Dressing") }
        if toileting   == 0 { dep.append("Toileting") }
        if transferring == 0 { dep.append("Transferring") }
        if continence  == 0 { dep.append("Continence") }
        if feeding     == 0 { dep.append("Feeding") }
        return dep
    }
}

struct LawtonIADLResult: Codable {
    // 1 = independent in that domain, 0 = dependent
    var telephone       = 1
    var shopping        = 1
    var foodPreparation = 1
    var housekeeping    = 1
    var laundry         = 1
    var transportation  = 1
    var medications     = 1
    var finances        = 1

    var responses: [String: String] = [:]   // domain -> selected option text

    var total: Int {
        telephone + shopping + foodPreparation + housekeeping +
        laundry + transportation + medications + finances
    }

    var interpretation: String {
        switch total {
        case 8:      return "Fully independent in all IADLs"
        case 6...7:  return "Mostly independent; minimal assistance needed"
        case 4...5:  return "Moderate assistance needed"
        case 2...3:  return "Significant assistance needed"
        default:     return "Severely dependent"
        }
    }

    var dependentDomains: [String] {
        var dep: [String] = []
        if telephone       == 0 { dep.append("Telephone") }
        if shopping        == 0 { dep.append("Shopping") }
        if foodPreparation == 0 { dep.append("Food Preparation") }
        if housekeeping    == 0 { dep.append("Housekeeping") }
        if laundry         == 0 { dep.append("Laundry") }
        if transportation  == 0 { dep.append("Transportation") }
        if medications     == 0 { dep.append("Medications") }
        if finances        == 0 { dep.append("Finances") }
        return dep
    }
}

struct PHQ9Result: Codable {
    var scores: [Int] = Array(repeating: 0, count: 9)  // Q1–Q9, 0–3 each
    var functionalImpairment = "Not difficult at all"

    var total: Int { scores.reduce(0, +) }
    var suicideFlag: Bool { scores.count >= 9 && scores[8] >= 1 }

    var interpretation: String {
        switch total {
        case 0...4:   return "Minimal depression"
        case 5...9:   return "Mild depression"
        case 10...14: return "Moderate depression"
        case 15...19: return "Moderately severe depression"
        default:      return "Severe depression"
        }
    }
}

struct GAD7Result: Codable {
    var scores: [Int] = Array(repeating: 0, count: 7)

    var total: Int { scores.reduce(0, +) }

    var interpretation: String {
        switch total {
        case 0...4:  return "Minimal anxiety"
        case 5...9:  return "Mild anxiety"
        case 10...14: return "Moderate anxiety"
        default:     return "Severe anxiety"
        }
    }
}

struct PAM13Result: Codable {
    // scores[i] = 1–4 or nil for N/A
    var scores: [Int?] = Array(repeating: nil, count: 13)

    var validAnswered: Int { scores.compactMap { $0 }.count }
    var rawTotal: Int { scores.compactMap { $0 }.reduce(0, +) }

    var pamScore: Int {
        guard validAnswered > 0 else { return 0 }
        let maxP = validAnswered * 4
        let minP = validAnswered * 1
        guard maxP > minP else { return 50 }
        return Int(Double(rawTotal - minP) / Double(maxP - minP) * 100)
    }

    var activationLevel: Int {
        switch pamScore {
        case 0...47:  return 1
        case 48...55: return 2
        case 56...67: return 3
        default:      return 4
        }
    }

    var levelDescription: String {
        switch activationLevel {
        case 1: return "Disengaged — believes they have little role in managing their health"
        case 2: return "Becoming Aware — beginning to see their role but lacks confidence"
        case 3: return "Taking Action — has key facts and beginning to act"
        default: return "Maintaining Behaviors — adopting and sustaining healthy behaviors"
        }
    }
}

struct SDOHResult: Codable {
    // Housing
    var livingSituation     = ""
    var worriedHousing      = false
    var placesLived         = ""
    var homeProblems: [String] = []

    // Food
    var worriedFood         = false
    var foodNotLast         = false
    var healthyFoodAccess   = ""

    // Transportation
    var transportBarrier    = false
    var transportMode       = ""

    // Utilities
    var utilityShutoff      = false
    var workingPhone        = true

    // Safety
    var feelSafe            = ""
    var afraidPartner       = false
    var physicallyHurt      = false

    // Financial
    var payBasics           = ""
    var healthInsurance     = true
    var medVsNecessities    = false

    // Employment
    var employmentStatus    = ""
    var income              = ""

    // Social
    var socialContact       = ""
    var feelsLonely         = false
    var hasSupportPerson    = true
    var isCaregiver         = false

    // Substance (screener level)
    var alcoholFrequency    = ""
    var tobaccoUse          = false
    var recreationalDrugs   = false

    // Mental health screener
    var depressedFrequency  = ""
    var anxiousFrequency    = ""

    // HIV-specific
    var hivDiscrimination   = false
    var hivPrivacyConcerns  = false
    var peerSupportAccess   = false

    var identifiedNeeds: [String] {
        var needs: [String] = []
        if worriedHousing || livingSituation == "Homeless" || livingSituation == "Shelter" {
            needs.append("Housing instability")
        }
        if worriedFood || foodNotLast { needs.append("Food insecurity") }
        if transportBarrier { needs.append("Transportation barriers") }
        if utilityShutoff { needs.append("Utility insecurity") }
        if afraidPartner || physicallyHurt { needs.append("Safety concerns") }
        if payBasics == "Hard" || payBasics == "Very hard" || medVsNecessities {
            needs.append("Financial strain")
        }
        if feelsLonely { needs.append("Social isolation") }
        if recreationalDrugs || alcoholFrequency == "4+ times/week" {
            needs.append("Substance use concerns")
        }
        if depressedFrequency == "Nearly every day" || anxiousFrequency == "Nearly every day" {
            needs.append("Mental health concerns")
        }
        if hivDiscrimination || hivPrivacyConcerns { needs.append("HIV-related social needs") }
        return needs.isEmpty ? ["No immediate social needs identified"] : needs
    }
}

struct ClinicalScales: Codable {
    var katzCompleted   = false
    var katz            = KatzADLResult()
    var lawtonCompleted = false
    var lawton          = LawtonIADLResult()
    var phq9Completed   = false
    var phq9            = PHQ9Result()
    var gad7Completed   = false
    var gad7            = GAD7Result()
    var pam13Completed  = false
    var pam13           = PAM13Result()
    var sdohCompleted   = false
    var sdoh            = SDOHResult()
    var sf36Completed   = false
    var sf36            = SF36Result()
}

/// A scale completed standalone (not tied to a full assessment).
/// Stored per-participant so results are trendable over time.
struct StandaloneScaleRecord: Codable, Identifiable {
    var id            = UUID()
    var participantID = UUID()
    var completedDate = ""
    var scaleType     = ""     // matches ScaleType.rawValue
    var scales        = ClinicalScales()
    var notes         = ""
    var completedByCheckInID: UUID? = nil  // if completed during a check-in
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant (standalone profile, links all records)
// ─────────────────────────────────────────────────────────────────────────────

// 20 most common HIV antiretroviral drugs
let HIV_ART_DRUGS: [String] = [
    // Integrase Inhibitors
    "Biktarvy (BIC/TAF/FTC)",
    "Triumeq (DTG/ABC/3TC)",
    "Dovato (DTG/3TC)",
    "Cabenuva (CAB+RPV injectable)",
    "Sunlenca (Lenacapavir injectable)",
    // NNRTIs
    "Odefsey (RPV/TAF/FTC)",
    "Complera (RPV/TDF/FTC)",
    "Sustiva/Atripla (EFV)",
    "Pifeltro (DOR)",
    // NRTIs
    "Descovy (TAF/FTC)",
    "Truvada (TDF/FTC)",
    "Epzicom/Kivexa (ABC/3TC)",
    "Ziagen (Abacavir/ABC)",
    "Emtriva (Emtricitabine/FTC)",
    "Viread (Tenofovir/TDF)",
    // Protease Inhibitors
    "Prezcobix (DRV/COBI)",
    "Reyataz (Atazanavir/ATV)",
    "Norvir (Ritonavir/RTV) — booster",
    // CCR5 / Attachment
    "Selzentry (Maraviroc/MVC)",
    // Boosters / Other
    "Tybost (Cobicistat/COBI)",
]

struct Specialist: Codable, Identifiable, Hashable {
    var id          = UUID()
    var specialty   = ""
    var providerName = ""
    var phone       = ""
    var notes       = ""
}

struct ServiceProvider: Codable, Identifiable, Hashable {
    var id              = UUID()
    var organization    = ""
    var primaryContact  = ""
    var phone           = ""
    var services        = ""
    var notes           = ""
}

struct AssistiveDevice: Codable, Identifiable, Hashable {
    var id          = UUID()
    var deviceName  = ""
    var notes       = ""
}

struct MedicationEntry: Codable, Identifiable, Hashable {
    var id          = UUID()
    var name        = ""
    var dose        = ""          // e.g. "10 mg"
    var frequency   = ""          // e.g. "Once daily"
    var route       = ""          // e.g. "Oral", "Injection"
    var prescriber  = ""          // prescribing provider
    var indication  = ""          // what it's for
    var startDate   = ""
    var isActive    = true        // false = discontinued
    var discontinuedDate = ""
    var notes       = ""
    var isART       = false       // true = antiretroviral

    var displayLabel: String {
        var parts = [name]
        if !dose.isEmpty      { parts.append(dose) }
        if !frequency.isEmpty { parts.append(frequency) }
        return parts.joined(separator: " — ")
    }
}

let COMMON_SPECIALTIES = [
    "Cardiology", "Dentistry", "Dermatology", "Endocrinology",
    "Gastroenterology", "Hematology/Oncology", "Hepatology",
    "HIV/Infectious Disease", "Mental Health/Psychiatry", "Nephrology",
    "Neurology", "Ophthalmology", "Orthopedics", "Pain Management",
    "Palliative Care", "Physical Therapy", "Podiatry", "Pulmonology",
    "Rheumatology", "Social Work", "Substance Use Counseling",
    "Urology", "Other"
]

let COMMON_ASSISTIVE_DEVICES = [
    "Cane", "Walker / Rollator", "Wheelchair (manual)", "Wheelchair (power)",
    "Hospital bed", "Raised toilet seat", "Shower chair / Bath bench",
    "Grab bars", "Stair lift", "Handheld shower", "TENS unit",
    "Home oxygen / CPAP", "Nebulizer", "Pill organizer / medication reminder",
    "Live-in caregiver", "Part-time caregiver / home health aide",
    "Conservator / Legal guardian", "Representative payee",
    "Service animal", "Visual aid / magnifier", "Hearing aid", "Other"
]


struct HIVLabEntry: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var collectedDate = ""
    var cd4 = ""
    var viralLoad = ""
    var virallySuppressed = "Unknown"
    var notes = ""
    var createdAt = Date()
}

struct Participant: Codable, Identifiable, Hashable {
    var id          = UUID()
    var createdAt   = Date()

    // Soft delete support
    var isDeleted   = false
    var deletedAt: Date? = nil

    // Core identity — mirrors PatientDemographics for quick access
    var firstName   = ""
    var lastName    = ""
    var preferredName = ""
    var dateOfBirth = ""
    var mediCalID   = ""
    var medicareID  = ""   // optional secondary insurance
    var primaryPhone = ""
    var email       = ""
    var homeAddress = ""
    var livingSituation = ""

    // Language & culture
    var primaryLanguage   = ""
    var interpreterNeeded = false
    var culturalReligiousNotes = ""
    var mobilityAccommodations = ""

    // HIV summary for quick display
    var hivDxDate   = ""
    var cd4         = ""
    var viralLoad   = ""
    var onART       = false
    var virallySuppressed = "Unknown"
    var hivLabHistory: [HIVLabEntry] = []
    var artRegimen  = ""
    var artDrugs: [String] = []
    var artDrugsOther = ""
    var calFreshExpireDate = ""
    var calFreshAwardAmount = ""
    var supplementalFoodCardAmount = ""
    var transportationSupport = "None"

    // In-Home Supportive Services
    var ihssProvider = ""
    var ihssHoursPerMonth = ""
    var ihssPhone    = ""
    var ihssStartDate = ""
    var ihssWorkerName = ""

    // Medical history — editable independently of assessments
    var medicalHistory  = MedicalHistory()

    // Functional status — pulled from most recent scales
    var lastKatzTotal: Int? = nil
    var lastKatzInterpretation = ""
    var lastLawtonTotal: Int? = nil
    var lastLawtonInterpretation = ""
    var lastScalesDate = ""

    // Care team
    var primaryNurseName  = ""
    var hivSpecialistName = ""
    var specialists: [Specialist] = []
    var assistiveDevices: [AssistiveDevice] = []
    var medications: [MedicationEntry] = []   // full medication list

    // Other service providers
    var serviceProviders: [ServiceProvider] = []
    var tasks: [ParticipantTask] = []

    /// All active diagnoses across all body systems
    var activeDiagnoses: [(system: String, entry: DiagnosisEntry)] {
        medicalHistory.systems.flatMap { sys in
            sys.diagnoses
                .filter { $0.status == "Active" || $0.status == "Active & Historical" }
                .map { (system: sys.systemName, entry: $0) }
        }
    }

    var fullName: String {
        let n = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? "Unnamed Participant" : n
    }

    var displayName: String {
        preferredName.isEmpty ? fullName : "\(fullName) (\(preferredName))"
    }

    var artSummary: String {
        var drugs = artDrugs
        if !artDrugsOther.isEmpty { drugs.append(artDrugsOther) }
        return drugs.isEmpty ? artRegimen : drugs.joined(separator: ", ")
    }

    static func == (lhs: Participant, rhs: Participant) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}


struct AssessmentRecord: Codable, Identifiable, Hashable {

    // Hashable using just the id — ignores all other properties
    static func == (lhs: AssessmentRecord, rhs: AssessmentRecord) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    var id              = UUID()
    var participantID   = UUID()   // links to Participant
    var isDeleted       = false
    var deletedAt: Date? = nil
    var createdAt       = Date()
    var updatedAt       = Date()
    var assessmentType  = "Initial Assessment"   // or "Annual Reassessment"
    var assessDate      = ""
    var nurseName       = ""
    var nurseLicense    = ""
    var status          = AssessmentStatus.inProgress
    var finalizedAt: Date? = nil
    var finalizedBy     = ""

    var demographics    = PatientDemographics()
    var languageCulture = LanguageCulture()
    var hivInfo         = HIVInfo()
    var providers       = HealthcareProviders()
    var drugAllergies: [DrugAllergy] = []
    var nkda            = false
    var traumaHistory   = false
    var traumaTypes: [String] = []
    var triggers        = ""
    var copingStrategies = ""
    var sexuallyActive  = "Decline to answer"
    var riskCounselingProvided = false
    var functionalStatus = FunctionalStatus()

    var scales          = ClinicalScales()
    var medicalHistory  = MedicalHistory()
    var cfaDomains: [CFADomainResult] = []
    var psychosocialScore: Int? = nil
    var overallSDOHSummary = ""

    var nursingCFASubtotal: Int {
        cfaDomains.reduce(0) { $0 + $1.score.rawValue }
    }
    var totalCFAScore: Int? {
        guard let ps = psychosocialScore else { return nil }
        return nursingCFASubtotal + ps
    }
}

enum AssessmentStatus: String, Codable {
    case inProgress = "In Progress"
    case complete   = "Complete"
    case finalized  = "Finalized"
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Problem Progress Scales
// ─────────────────────────────────────────────────────────────────────────────

enum ProblemPriorityLevel: Int, Codable, CaseIterable, Hashable {
    case low = 1
    case moderate = 2
    case high = 3
    case critical = 4

    var label: String {
        switch self {
        case .low: return "Low"
        case .moderate: return "Moderate"
        case .high: return "High"
        case .critical: return "Critical"
        }
    }
}

enum ProblemProgressLevel: Int, Codable, CaseIterable, Hashable {
    case noProgress = 0
    case limited = 1
    case improving = 2
    case substantial = 3
    case maintenance = 4

    var label: String {
        switch self {
        case .noProgress: return "No Progress"
        case .limited: return "Limited Progress"
        case .improving: return "Improving"
        case .substantial: return "Substantial Progress"
        case .maintenance: return "Maintenance Mode"
        }
    }
}



struct ParticipantTaskUpdate: Codable, Identifiable, Hashable {
    var id = UUID()
    var date = ""
    var note = ""
    var reminderSent = false
    var waitingForResponse = false
    var noMovement = false
}

enum ParticipantTaskAssignee: String, Codable, CaseIterable, Hashable {
    case staff = "Staff"
    case participant = "Participant"

    var label: String {
        switch self {
        case .staff: return "Assigned to Me"
        case .participant: return "Assigned to Participant"
        }
    }
}

enum ParticipantTaskStatus: String, Codable, CaseIterable, Hashable {
    case inProgress = "In Progress"
    case onHold = "On Hold"
    case completed = "Completed"
    case deferred = "Deferred"

    var colorName: String {
        switch self {
        case .inProgress: return "orange"
        case .onHold: return "yellow"
        case .completed: return "green"
        case .deferred: return "gray"
        }
    }
}

struct ParticipantTask: Codable, Identifiable, Hashable {
    var id = UUID()
    var participantID = UUID()
    var createdAt = Date()
    var updatedAt = Date()
    var title = ""
    var detail = ""
    var assignedToRawValue = ParticipantTaskAssignee.staff.rawValue
    var dueDate = ""
    var statusRawValue = ParticipantTaskStatus.inProgress.rawValue
    var resolutionNote = ""
    var updates: [ParticipantTaskUpdate] = []

    var assignedTo: ParticipantTaskAssignee {
        get { ParticipantTaskAssignee(rawValue: assignedToRawValue) ?? .staff }
        set { assignedToRawValue = newValue.rawValue }
    }

    var status: ParticipantTaskStatus {
        get { ParticipantTaskStatus(rawValue: statusRawValue) ?? .inProgress }
        set { statusRawValue = newValue.rawValue }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Monthly Check-In
// ─────────────────────────────────────────────────────────────────────────────

struct MonthlyCheckIn: Codable, Identifiable {
    var id              = UUID()
    var participantID   = UUID()   // links to Participant
    var isDeleted       = false
    var deletedAt: Date? = nil
    var createdAt       = Date()
    var contactDate     = ""
    var monthName       = ""
    var participantName = ""
    var nurseName       = ""
    var contactType     = "Telephonic"   // "Telephonic" or "Face to Face"

    // HIV Lab Values (pre-filled from profile, editable here to track changes)
    var cd4Count        = ""
    var cd4Date         = ""
    var viralLoad       = ""
    var viralLoadDate   = ""
    var onART           = false
    var artRegimen      = ""
    var recentAcuteCareEvents: [Hospitalization] = []

    var followUpItems           = ""
    var treatmentPlanUpdates    = ""
    var upcomingAppointments    = ""
    var labResults              = ""
    var unplannedVisits         = ""
    var medicationChanges       = ""
    // Medication adherence tracking (replaces single skippedDoses field)
    var skippedDosesCount       = ""   // "How many doses skipped in the past 30 days?"
    var adherenceBarriers       = ""   // "What barriers made adherence difficult?"
    var adherenceSelfRating     = ""   // "How would you rate your overall adherence? (0–10)"
    var financeHousingChanges   = ""
    var abuseNeglect            = ""
    var vouchersReceived        = ""
    var voucherDispenseMethod   = ""
    var nutritionVoucherNote    = ""
    var transportVoucherNote    = ""
    var calFreshExpireDate      = ""
    var calFreshAwardAmount     = ""
    var supplementalFoodCardAmount = ""
    var transportationSupport   = ""
    var goalProgress            = ""
    // Per-problem progress tracking (keyed by problem UUID string)
    var problemProgressNotes: [String: String] = [:]   // problemID → progress note
    var problemPriority: [String: Int]         = [:]   // problemID → 1...4
    var problemProgressScale: [String: Int]    = [:]   // problemID → 0...4
    var problemDeferred: [String: Bool]         = [:]   // problemID → deferred?
    var problemAddressedAbove: [String: Bool]   = [:]   // problemID → addressed above?
    var followUpNextMonth       = ""
    var nextAppointmentType     = ""
    var nextAppointmentDate     = ""
    var isFinalized             = false
    var finalizedAt: Date?      = nil
    var finalizedBy             = ""   // nurse name at time of finalization

    static let defaultNutritionVoucher = """
        Participant continues to benefit from receiving a food voucher from this agency \
        1x/month in alignment with the nutritional goals outlined in the comprehensive \
        service plan, to have access to adequate nutritional resources for a cardiac and \
        diabetic focused diet as noted in the most recent Nursing Assessment. Food banks \
        have limited healthy options and CalFresh benefits are limited.
        """

    static let defaultTransportVoucher = """
        Participant continues to benefit from receiving a $60 gas voucher / Public \
        Transport from this agency 1x/month in alignment with the transportation goals \
        outlined in the comprehensive service plan, to have access to reliable NEMT to \
        attend medical and psychosocial appointments. Participant was encouraged to \
        access NEMT from managed care plan and family as much as possible.
        """
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Review (persistent record type)
// ─────────────────────────────────────────────────────────────────────────────

struct CarePlanReview: Codable, Identifiable, Hashable {
    var id              = UUID()
    var carePlanID      = UUID()
    var participantID   = UUID()
    var isDeleted       = false
    var deletedAt: Date? = nil
    var createdAt       = Date()
    var updatedAt       = Date()
    var isFinalized     = false
    var finalizedAt: Date? = nil
    var finalizedBy     = ""

    var reviewDate      = ""
    var reviewerName    = ""
    var nextReviewDate  = ""
    var overallNotes    = ""

    var problemReviews: [ProblemReview] = []

    struct ProblemReview: Codable, Identifiable, Hashable {
        var id              = UUID()
        var problemID       = UUID()
        var problemTitle    = ""
        var previousStatus  = ProblemStatus.notApplicable
        var newStatus       = ProblemStatus.notApplicable
        var priorityRawValue = ProblemPriorityLevel.moderate.rawValue
        var progressRawValue = ProblemProgressLevel.limited.rawValue
        var progressNote    = ""
        var deferred        = false
        var addressedAbove  = false

        var priority: ProblemPriorityLevel {
            get { ProblemPriorityLevel(rawValue: priorityRawValue) ?? .moderate }
            set { priorityRawValue = newValue.rawValue }
        }

        var progress: ProblemProgressLevel {
            get { ProblemProgressLevel(rawValue: progressRawValue) ?? .limited }
            set { progressRawValue = newValue.rawValue }
        }
    }

    var activeCount: Int {
        problemReviews.filter { $0.newStatus == .active || $0.newStatus == .ongoing }.count
    }

    var resolvedCount: Int {
        problemReviews.filter { $0.newStatus == .resolved }.count
    }

    static func == (lhs: CarePlanReview, rhs: CarePlanReview) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
