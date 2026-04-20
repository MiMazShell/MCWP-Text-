// ScalesAndSupport.swift
// Clinical scale administration views, monthly check-in, export, and shared UI components.

import SwiftUI
import UniformTypeIdentifiers

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Scales Menu (standalone mode)
// ─────────────────────────────────────────────────────────────────────────────

struct ScalesMenuView: View {
    var body: some View {
        ContentUnavailableView(
            "Clinical Scales",
            systemImage: "chart.bar.fill",
            description: Text("Open an assessment and use the Scales tab in Step 1 to administer scales. Scales completed there feed directly into CFA scoring.")
        )
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Scale Administration Sheet
// ─────────────────────────────────────────────────────────────────────────────

// ScaleType is defined here as the canonical version.
// ScaleSelectionPanel in MCWPApp.swift uses a typealias to this.
enum ScaleType: String, Identifiable {
    case katz, lawton, phq9, gad7, pam13, sdoh, sf36
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .katz:   return "Katz ADL Index"
        case .lawton: return "Lawton IADL Scale"
        case .phq9:   return "PHQ-9 (Depression)"
        case .gad7:   return "GAD-7 (Anxiety)"
        case .pam13:  return "PAM-13 (Activation)"
        case .sdoh:   return "SDOH Screening"
        case .sf36:   return "SF-36 Health Survey (RAND 36-Item)"
        }
    }
    var icon: String {
        switch self {
        case .katz:   return "figure.walk"
        case .lawton: return "house"
        case .phq9:   return "brain.head.profile"
        case .gad7:   return "waveform.path.ecg"
        case .pam13:  return "person.badge.plus"
        case .sdoh:   return "person.3"
        case .sf36:   return "heart.text.clipboard"
        }
    }
    var description: String {
        switch self {
        case .katz:   return "6 basic ADLs"
        case .lawton: return "8 instrumental ADLs"
        case .phq9:   return "9-item depression screen"
        case .gad7:   return "7-item anxiety screen"
        case .pam13:  return "13-item self-management"
        case .sdoh:   return "Social determinants"
        case .sf36:   return "36-item health survey (PF, RP, RE, BP, GH, VT, SF, MH)"
        }
    }
}

struct ScaleAdminView: View {
    @EnvironmentObject var store: AppStore
    let scale: ScaleType
    let assessmentID: UUID
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    switch scale {
                    case .katz:   KatzScaleView(assessmentID: assessmentID)
                    case .lawton: LawtonScaleView(assessmentID: assessmentID)
                    case .phq9:   PHQ9ScaleView(assessmentID: assessmentID)
                    case .gad7:   GAD7ScaleView(assessmentID: assessmentID)
                    case .pam13:  PAM13ScaleView(assessmentID: assessmentID)
                    case .sdoh:   SDOHScaleView(assessmentID: assessmentID)
                    case .sf36:   SF36ScaleView(assessmentID: assessmentID)
                    }
                }
                .padding(24)
            }
            .navigationTitle(scale.displayName)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .frame(minWidth: 700, minHeight: 600)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Katz ADL Scale
// ─────────────────────────────────────────────────────────────────────────────

struct KatzScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    private let activities: [(String, String, String)] = [
        ("Bathing",
         "INDEPENDENT: Bathes self completely or needs help with only ONE body part.",
         "DEPENDENT: Needs help with more than one body part, or total bathing."),
        ("Dressing",
         "INDEPENDENT: Gets clothes and dresses without help (may need help tying shoes).",
         "DEPENDENT: Needs help dressing or needs to be completely dressed."),
        ("Toileting",
         "INDEPENDENT: Goes to toilet, gets on/off, cleans self without help.",
         "DEPENDENT: Needs help transferring, cleaning self, or uses bedpan."),
        ("Transferring",
         "INDEPENDENT: Moves in/out of bed or chair unassisted (mechanical aids OK).",
         "DEPENDENT: Needs help moving from bed/chair, or requires complete transfer."),
        ("Continence",
         "INDEPENDENT: Complete self-control over urination and defecation.",
         "DEPENDENT: Partially or totally incontinent of bowel or bladder."),
        ("Feeding",
         "INDEPENDENT: Gets food from plate to mouth without help (food prep by another OK).",
         "DEPENDENT: Needs partial or total help with feeding, or parenteral feeding."),
    ]

    func scoreBinding(for activity: String, in assessment: AssessmentRecord) -> Binding<Int> {
        var a = assessment
        return Binding(
            get: {
                switch activity {
                case "Bathing":      return assessment.scales.katz.bathing
                case "Dressing":     return assessment.scales.katz.dressing
                case "Toileting":    return assessment.scales.katz.toileting
                case "Transferring": return assessment.scales.katz.transferring
                case "Continence":   return assessment.scales.katz.continence
                case "Feeding":      return assessment.scales.katz.feeding
                default:             return 1
                }
            },
            set: { val in
                switch activity {
                case "Bathing":      a.scales.katz.bathing      = val
                case "Dressing":     a.scales.katz.dressing     = val
                case "Toileting":    a.scales.katz.toileting    = val
                case "Transferring": a.scales.katz.transferring = val
                case "Continence":   a.scales.katz.continence   = val
                case "Feeding":      a.scales.katz.feeding      = val
                default: break
                }
                a.scales.katzCompleted = true
                // Update ADL needs from Katz result
                a.functionalStatus.adlNeeds = a.scales.katz.dependentActivities
                store.update(a)
            }
        )
    }

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                ScaleHeader(
                    name: "Katz Index of Independence in ADLs",
                    description: "Rate each activity as Independent (1) or Dependent (0). Score of 6 = full function.",
                    score: assessment.scales.katz.total,
                    maxScore: 6,
                    interpretation: assessment.scales.katz.interpretation
                )

                ForEach(activities, id: \.0) { activity, indepDesc, depDesc in
                    FormCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(activity.uppercased()).font(.headline)
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("Independent (1)", systemImage: "checkmark.circle.fill")
                                        .foregroundColor(.green).font(.subheadline)
                                    Text(indepDesc).font(.callout).foregroundColor(.secondary)
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("Dependent (0)", systemImage: "xmark.circle.fill")
                                        .foregroundColor(.red).font(.subheadline)
                                    Text(depDesc).font(.callout).foregroundColor(.secondary)
                                }
                            }
                            Picker("", selection: scoreBinding(for: activity, in: assessment)) {
                                Text("1 — Independent").tag(1)
                                Text("0 — Dependent").tag(0)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }

                if assessment.scales.katzCompleted {
                    FormCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Results").font(.headline)
                            Text("Total: \(assessment.scales.katz.total)/6")
                            Text("Interpretation: \(assessment.scales.katz.interpretation)")
                            if !assessment.scales.katz.dependentActivities.isEmpty {
                                Text("Dependent in: \(assessment.scales.katz.dependentActivities.joined(separator: ", "))")
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – PHQ-9 Scale
// ─────────────────────────────────────────────────────────────────────────────

struct PHQ9ScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    private let questions = [
        "Little interest or pleasure in doing things",
        "Feeling down, depressed, or hopeless",
        "Trouble falling or staying asleep, or sleeping too much",
        "Feeling tired or having little energy",
        "Poor appetite or overeating",
        "Feeling bad about yourself — or that you are a failure or have let yourself or your family down",
        "Trouble concentrating on things, such as reading or watching television",
        "Moving or speaking so slowly that other people could have noticed? Or the opposite — being so fidgety or restless that you have been moving around a lot more than usual",
        "Thoughts that you would be better off dead, or of hurting yourself in some way",
    ]

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                ScaleHeader(
                    name: "Patient Health Questionnaire (PHQ-9)",
                    description: "Over the last 2 weeks, how often have you been bothered by each problem?",
                    score: assessment.scales.phq9.total,
                    maxScore: 27,
                    interpretation: assessment.scales.phq9.interpretation
                )

                if assessment.scales.phq9.suicideFlag {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.red)
                        Text("⚠ Q9 POSITIVE — Conduct full suicide risk assessment immediately.")
                            .font(.headline).foregroundColor(.red)
                    }
                    .padding()
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
                }

                ForEach(Array(questions.enumerated()), id: \.0) { idx, question in
                    var a = assessment
                    FormCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Q\(idx+1). \(question)").font(.callout)
                            Picker("", selection: Binding(
                                get: {
                                    guard idx < assessment.scales.phq9.scores.count else { return 0 }
                                    return assessment.scales.phq9.scores[idx]
                                },
                                set: { val in
                                    if idx < a.scales.phq9.scores.count {
                                        a.scales.phq9.scores[idx] = val
                                    }
                                    a.scales.phq9Completed = true
                                    store.update(a)
                                }
                            )) {
                                Text("0 — Not at all").tag(0)
                                Text("1 — Several days").tag(1)
                                Text("2 — More than half the days").tag(2)
                                Text("3 — Nearly every day").tag(3)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – GAD-7 Scale
// ─────────────────────────────────────────────────────────────────────────────

struct GAD7ScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    private let questions = [
        "Feeling nervous, anxious, or on edge",
        "Not being able to stop or control worrying",
        "Worrying too much about different things",
        "Trouble relaxing",
        "Being so restless that it's hard to sit still",
        "Becoming easily annoyed or irritable",
        "Feeling afraid as if something awful might happen",
    ]

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                ScaleHeader(
                    name: "Generalized Anxiety Disorder 7-Item Scale (GAD-7)",
                    description: "Over the last 2 weeks, how often have you been bothered by each problem?",
                    score: assessment.scales.gad7.total,
                    maxScore: 21,
                    interpretation: assessment.scales.gad7.interpretation
                )
                ForEach(Array(questions.enumerated()), id: \.0) { idx, question in
                    var a = assessment
                    FormCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Q\(idx+1). \(question)").font(.callout)
                            Picker("", selection: Binding(
                                get: {
                                    guard idx < assessment.scales.gad7.scores.count else { return 0 }
                                    return assessment.scales.gad7.scores[idx]
                                },
                                set: { val in
                                    if idx < a.scales.gad7.scores.count {
                                        a.scales.gad7.scores[idx] = val
                                    }
                                    a.scales.gad7Completed = true
                                    store.update(a)
                                }
                            )) {
                                Text("0 — Not at all").tag(0)
                                Text("1 — Several days").tag(1)
                                Text("2 — More than half the days").tag(2)
                                Text("3 — Nearly every day").tag(3)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }
            }
        }
    }
}

// Lawton and PAM-13 follow same pattern — abbreviated here for length
struct LawtonScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    private let items: [(String, [(String, Int)])] = [
        ("Food Preparation", [
            ("Plans, prepares, and serves adequate meals independently", 1),
            ("Prepares adequate meals if supplied with ingredients", 0),
            ("Heats/serves prepared meals but diet is inadequate", 0),
            ("Needs to have meals prepared and served", 0),
        ]),
        ("Shopping", [
            ("Takes care of all shopping needs independently", 1),
            ("Shops independently for small purchases", 0),
            ("Needs to be accompanied on any shopping trip", 0),
            ("Completely unable to shop", 0),
        ]),
        ("Transportation", [
            ("Travels independently on public transportation or drives own car", 1),
            ("Arranges own travel via taxi; does not use public transit", 1),
            ("Travels on public transportation when accompanied", 1),
            ("Travel limited to taxi or car with assistance of another", 0),
            ("Does not travel at all", 0),
        ]),
        ("Medications", [
            ("Responsible for taking medications in correct dosages at correct time", 1),
            ("Takes responsibility if medication is prepared in advance", 0),
            ("Not capable of dispensing own medication", 0),
        ]),
        ("Finances", [
            ("Manages financial matters independently", 1),
            ("Manages day-to-day purchases; needs help with banking/major purchases", 1),
            ("Incapable of handling money", 0),
        ]),
        ("Housekeeping", [
            ("Maintains house alone or with occasional assistance", 1),
            ("Performs light daily tasks such as dishwashing and bed making", 1),
            ("Needs help with all home maintenance tasks", 1),
            ("Does not participate in any housekeeping tasks", 0),
        ]),
        ("Laundry", [
            ("Does personal laundry completely", 1),
            ("Launders small items only", 1),
            ("All laundry must be done by others", 0),
        ]),
        ("Telephone", [
            ("Operates telephone on own initiative; looks up and dials numbers", 1),
            ("Dials a few well-known numbers", 1),
            ("Answers telephone but does not dial", 1),
            ("Does not use telephone at all", 0),
        ]),
    ]

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                ScaleHeader(
                    name: "Lawton Instrumental Activities of Daily Living Scale",
                    description: "Select the statement that best describes the participant's current functioning.",
                    score: assessment.scales.lawton.total,
                    maxScore: 8,
                    interpretation: assessment.scales.lawton.interpretation
                )
                ForEach(items, id: \.0) { domain, options in
                    var a = assessment
                    FormCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(domain.uppercased()).font(.headline)
                            Picker("", selection: Binding(
                                get: { assessment.scales.lawton.responses[domain] ?? options[0].0 },
                                set: { selected in
                                    let score = options.first { $0.0 == selected }?.1 ?? 0
                                    a.scales.lawton.responses[domain] = selected
                                    switch domain {
                                    case "Food Preparation": a.scales.lawton.foodPreparation = score
                                    case "Shopping":         a.scales.lawton.shopping = score
                                    case "Transportation":   a.scales.lawton.transportation = score
                                    case "Medications":      a.scales.lawton.medications = score
                                    case "Finances":         a.scales.lawton.finances = score
                                    case "Housekeeping":     a.scales.lawton.housekeeping = score
                                    case "Laundry":          a.scales.lawton.laundry = score
                                    case "Telephone":        a.scales.lawton.telephone = score
                                    default: break
                                    }
                                    a.scales.lawtonCompleted = true
                                    // Update IADL needs from Lawton
                                    a.functionalStatus.iadlNeeds = a.scales.lawton.dependentDomains
                                    store.update(a)
                                }
                            )) {
                                ForEach(options, id: \.0) { option, _ in
                                    Text(option).tag(option)
                                }
                            }
                            .pickerStyle(.radioGroup)
                        }
                    }
                }
            }
        }
    }
}

struct PAM13ScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    private let statements = [
        "When all is said and done, I am the person who is responsible for taking care of my health.",
        "Taking an active role in my own health care is the most important thing that affects my health.",
        "I am confident I can help prevent or reduce problems associated with my health.",
        "I know what each of my prescribed medications do.",
        "I am confident that I can tell whether I need to go to the doctor or whether I can take care of a health problem myself.",
        "I am confident that I can tell a doctor concerns I have even when he or she does not ask.",
        "I am confident that I can follow through on medical treatments I may need to do at home.",
        "I understand my health problems and what causes them.",
        "I know what treatments are available for my health problems.",
        "I have been able to maintain (keep up with) lifestyle changes, like eating right or exercising.",
        "I know how to prevent problems with my health.",
        "I am confident I can figure out solutions when new problems arise with my health.",
        "I am confident that I can maintain lifestyle changes, like eating right and exercising, even during times of stress.",
    ]

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                ScaleHeader(
                    name: "Patient Activation Measure (PAM-13)",
                    description: "How much do you agree or disagree with each statement? (1=Disagree Strongly, 4=Agree Strongly)",
                    score: assessment.scales.pam13.pamScore,
                    maxScore: 100,
                    interpretation: "Level \(assessment.scales.pam13.activationLevel): \(assessment.scales.pam13.levelDescription)"
                )
                ForEach(Array(statements.enumerated()), id: \.0) { idx, stmt in
                    var a = assessment
                    FormCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(idx+1). \(stmt)").font(.callout)
                            Picker("", selection: Binding(
                                get: {
                                    guard idx < assessment.scales.pam13.scores.count else { return -1 }
                                    return assessment.scales.pam13.scores[idx] ?? -1
                                },
                                set: { val in
                                    var scores = a.scales.pam13.scores
                                    if idx < scores.count {
                                        scores[idx] = val == -1 ? nil : val
                                        a.scales.pam13 = PAM13Result(scores: scores)
                                    }
                                    a.scales.pam13Completed = true
                                    store.update(a)
                                }
                            )) {
                                Text("1 — Disagree Strongly").tag(1)
                                Text("2 — Disagree").tag(2)
                                Text("3 — Agree").tag(3)
                                Text("4 — Agree Strongly").tag(4)
                                Text("N/A").tag(-1)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }
            }
        }
    }
}

struct SDOHScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            var a = assessment
            VStack(alignment: .leading, spacing: 20) {
                ScaleHeader(
                    name: "SDOH Screening",
                    description: "Social Determinants of Health — identifies social needs requiring care plan action.",
                    score: assessment.scales.sdoh.identifiedNeeds.filter { $0 != "No immediate social needs identified" }.count,
                    maxScore: 10,
                    interpretation: "\(assessment.scales.sdoh.identifiedNeeds.count) need(s) identified"
                )

                // Housing
                FormCard {
                    Text("Housing").font(.headline)
                    FormField("Current living situation") {
                        Picker("", selection: Binding(get: { assessment.scales.sdoh.livingSituation }, set: { a.scales.sdoh.livingSituation = $0; a.scales.sdohCompleted=true; a.demographics.livingSituation=$0; store.update(a) })) {
                            ForEach(["Own home/apartment","Rent","Staying with others","Shelter","Homeless","Decline"], id: \.self) { Text($0) }
                        }
                    }
                    Toggle("Worried about losing housing", isOn: Binding(get: { assessment.scales.sdoh.worriedHousing }, set: { a.scales.sdoh.worriedHousing=$0; a.scales.sdohCompleted=true; store.update(a) }))
                }

                // Food
                FormCard {
                    Text("Food Security").font(.headline)
                    Toggle("Worried food would run out before getting money for more (past 12 months)", isOn: Binding(get: { assessment.scales.sdoh.worriedFood }, set: { a.scales.sdoh.worriedFood=$0; a.scales.sdohCompleted=true; store.update(a) }))
                    Toggle("Food bought did not last and no money to get more (past 12 months)", isOn: Binding(get: { assessment.scales.sdoh.foodNotLast }, set: { a.scales.sdoh.foodNotLast=$0; a.scales.sdohCompleted=true; store.update(a) }))
                    FormField("How often access to healthy food?") {
                        Picker("", selection: Binding(get: { assessment.scales.sdoh.healthyFoodAccess }, set: { a.scales.sdoh.healthyFoodAccess=$0; a.scales.sdohCompleted=true; store.update(a) })) {
                            ForEach(["Always","Often","Sometimes","Rarely","Never","Decline"], id: \.self) { Text($0) }
                        }
                    }
                }

                // Transportation
                FormCard {
                    Text("Transportation").font(.headline)
                    Toggle("Lack of transportation has kept patient from appointments or daily needs", isOn: Binding(get: { assessment.scales.sdoh.transportBarrier }, set: { a.scales.sdoh.transportBarrier=$0; a.scales.sdohCompleted=true; store.update(a) }))
                    FormField("Primary transportation mode") {
                        Picker("", selection: Binding(get: { assessment.scales.sdoh.transportMode }, set: { a.scales.sdoh.transportMode=$0; a.scales.sdohCompleted=true; store.update(a) })) {
                            ForEach(["Own vehicle","Public transit","Ride from others","Walk/bike","Rideshare/taxi","Paratransit","Decline"], id: \.self) { Text($0) }
                        }
                    }
                }

                // Financial
                FormCard {
                    Text("Financial").font(.headline)
                    FormField("How hard to pay for basics (food, housing, medical, heating)?") {
                        Picker("", selection: Binding(get: { assessment.scales.sdoh.payBasics }, set: { a.scales.sdoh.payBasics=$0; a.scales.sdohCompleted=true; store.update(a) })) {
                            ForEach(["Not hard at all","Somewhat hard","Hard","Very hard","Decline"], id: \.self) { Text($0) }
                        }
                    }
                    Toggle("Has had to choose between medications and other necessities", isOn: Binding(get: { assessment.scales.sdoh.medVsNecessities }, set: { a.scales.sdoh.medVsNecessities=$0; a.scales.sdohCompleted=true; store.update(a) }))
                }

                // Safety
                FormCard {
                    Text("Personal Safety").font(.headline)
                    Toggle("Has been afraid of partner or ex-partner (past 12 months)", isOn: Binding(get: { assessment.scales.sdoh.afraidPartner }, set: { a.scales.sdoh.afraidPartner=$0; a.scales.sdohCompleted=true; store.update(a) }))
                    Toggle("Has been physically hurt, threatened, or made to feel unsafe (past 12 months)", isOn: Binding(get: { assessment.scales.sdoh.physicallyHurt }, set: { a.scales.sdoh.physicallyHurt=$0; a.scales.sdohCompleted=true; store.update(a) }))
                }

                // Social
                FormCard {
                    Text("Social Support").font(.headline)
                    Toggle("Feels lonely or isolated", isOn: Binding(get: { assessment.scales.sdoh.feelsLonely }, set: { a.scales.sdoh.feelsLonely=$0; a.scales.sdohCompleted=true; store.update(a) }))
                    Toggle("Has someone they can count on for help", isOn: Binding(get: { assessment.scales.sdoh.hasSupportPerson }, set: { a.scales.sdoh.hasSupportPerson=$0; a.scales.sdohCompleted=true; store.update(a) }))
                }

                // Identified needs summary
                if assessment.scales.sdohCompleted {
                    FormCard {
                        Text("Identified Social Needs").font(.headline)
                        ForEach(assessment.scales.sdoh.identifiedNeeds, id: \.self) { need in
                            Label(need, systemImage: need.contains("No immediate") ? "checkmark.circle" : "exclamationmark.triangle.fill")
                                .foregroundColor(need.contains("No immediate") ? .green : .orange)
                        }
                    }
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Monthly Check-In
// ─────────────────────────────────────────────────────────────────────────────

struct CheckInListView: View {
    @EnvironmentObject var store: AppStore
    @State private var selectedID: UUID?

    var sorted: [MonthlyCheckIn] {
        store.monthlyCheckIns.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        NavigationSplitView {
            List(sorted, selection: $selectedID) { checkIn in
                VStack(alignment: .leading, spacing: 4) {
                    Text(checkIn.participantName.isEmpty ? "New Check-In" : checkIn.participantName)
                        .font(.headline)
                    Text(checkIn.monthName.isEmpty ? checkIn.contactDate : checkIn.monthName)
                        .font(.caption).foregroundColor(.secondary)
                }
                .tag(checkIn.id)
                .contextMenu {
                    Button("Delete", role: .destructive) { store.delete(checkIn) }
                }
            }
            .navigationTitle("Monthly Check-Ins")
            .toolbar {
                ToolbarItem {
                    Button {
                        let c = store.newCheckIn()
                        selectedID = c.id
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        } detail: {
            if let id = selectedID,
               store.monthlyCheckIns.first(where: { $0.id == id }) != nil {
                CheckInDetailView(checkInID: id)
            } else {
                ContentUnavailableView("Select or Create a Check-In", systemImage: "calendar")
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Monthly Contact Note (Redesigned)
// ─────────────────────────────────────────────────────────────────────────────

struct CheckInDetailView: View {
    @EnvironmentObject var store: AppStore
    let checkInID: UUID
    @State private var showExport = false
    @State private var showScalePicker = false
    @State private var expandedSection: String? = nil
    @State private var showStartSheet = false        // Option 4+5: start modal
    @State private var carrySourceID: UUID? = nil   // ID of check-in we carried from
    @State private var hasBeenStarted = false       // true once user picks start mode

    var currentCheckIn: MonthlyCheckIn? { store.monthlyCheckIns.first(where: { $0.id == checkInID }) }

    // Previous check-in for this participant (for carry-forward comparison)
    var previousCheckIn: MonthlyCheckIn? {
        guard let c = currentCheckIn else { return nil }
        return store.monthlyCheckIns
            .filter { $0.participantID == c.participantID && $0.id != c.id && !$0.isDeleted }
            .sorted { $0.createdAt > $1.createdAt }
            .first
    }

    // Detect if a field was carried from previous (unchanged from source)
    func isCarried(_ kp: KeyPath<MonthlyCheckIn, String>) -> Bool {
        guard let src = carrySourceID,
              let prev = store.monthlyCheckIns.first(where: { $0.id == src }) else { return false }
        let prevVal = prev[keyPath: kp]
        let curVal  = store.monthlyCheckIns.first(where: { $0.id == checkInID })?[keyPath: kp] ?? ""
        return !prevVal.isEmpty && prevVal == curVal
    }

    func b<T>(_ kp: WritableKeyPath<MonthlyCheckIn, T>) -> Binding<T> {
        Binding(
            get: { currentCheckIn?[keyPath: kp] ?? { fatalError() }() },
            set: { v in if var c = self.currentCheckIn { c[keyPath: kp] = v; DispatchQueue.main.async { self.store.update(c) } } }
        )
    }

    var completedScalesForCheckIn: [StandaloneScaleRecord] {
        guard let c = currentCheckIn else { return [] }
        return store.standaloneScales.filter {
            $0.participantID == c.participantID && $0.completedByCheckInID == c.id
        }
    }

    var labsOlderThan6Months: Bool {
        guard let c = currentCheckIn, !c.cd4Date.isEmpty else { return false }
        let df = DateFormatter(); df.dateFormat = "MM/dd/yyyy"
        guard let d = df.date(from: c.cd4Date) else { return false }
        return Calendar.current.dateComponents([.month], from: d, to: Date()).month ?? 0 >= 6
    }

    // Count how many fields are documented
    var documentedCount: Int {
        guard let c = currentCheckIn else { return 0 }
        return [c.followUpItems, c.treatmentPlanUpdates, c.upcomingAppointments,
                c.skippedDosesCount, c.financeHousingChanges, c.abuseNeglect,
                c.vouchersReceived, c.followUpNextMonth
        ].filter { !$0.isEmpty }.count + (c.recentAcuteCareEvents.isEmpty ? 0 : 1)
    }

    var body: some View {
        guard let checkIn = currentCheckIn else { return AnyView(EmptyView()) }
        return AnyView(
            VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    // ── Hero header ──────────────────────────────────────────
                    CheckInHeroHeader(checkIn: checkIn, b: b, documentedCount: documentedCount)

                    // ── Main content ─────────────────────────────────────────
                    LazyVStack(spacing: 12, pinnedViews: []) {
                        // HIV Labs
                        CheckInLabsCard(checkIn: checkIn, b: b, labsOlderThan6Months: labsOlderThan6Months)
                            .padding(.horizontal, 24)

                        // Grouped documentation sections
                        CheckInSectionGroup(
                            title: "Clinical Status",
                            icon: "stethoscope",
                            color: .blue,
                            items: [
                                CheckInItem("Medical / BH Updates", "1", icon: "cross.case", binding: b(\.treatmentPlanUpdates), fieldKey: "medical"),
                                CheckInItem("Upcoming Appointments", "2", icon: "calendar", binding: b(\.upcomingAppointments), fieldKey: "appointments"),
                            ]
                        )
                        .padding(.horizontal, 24)

                        MonthlyContactAcuteCareCard(checkInID: checkIn.id)
                            .padding(.horizontal, 24)

                        CheckInSectionGroup(
                            title: "Medication Adherence",
                            icon: "pills.fill",
                            color: .purple,
                            items: [
                                CheckInItem("Doses Skipped (past 30 days)", "6a", icon: "number", binding: b(\.skippedDosesCount), fieldKey: "skipped", singleLine: true),
                                CheckInItem("Adherence Barriers", "6b", icon: "exclamationmark.triangle", binding: b(\.adherenceBarriers), fieldKey: "barriers"),
                                CheckInItem("Self-Rated Adherence (0–10)", "6c", icon: "chart.bar", binding: b(\.adherenceSelfRating), fieldKey: "rating", singleLine: true),
                            ]
                        )
                        .padding(.horizontal, 24)

                        CheckInSectionGroup(
                            title: "Social Determinants",
                            icon: "house.fill",
                            color: .orange,
                            items: [
                                CheckInItem("Finance & Housing Changes", "7", icon: "dollarsign.circle", binding: b(\.financeHousingChanges), fieldKey: "finance"),
                                CheckInItem("Abuse, Neglect, or Coercion", "8", icon: "exclamationmark.shield", binding: b(\.abuseNeglect), fieldKey: "abuse"),
                            ]
                        )
                        .padding(.horizontal, 24)

                        MonthlyContactBenefitSupportCard(participantID: checkIn.participantID)
                            .padding(.horizontal, 24)

                        CheckInSectionGroup(
                            title: "Vouchers",
                            icon: "gift.fill",
                            color: .teal,
                            items: [
                                CheckInItem("Vouchers Received?", "9", icon: "checkmark.rectangle", binding: b(\.vouchersReceived), fieldKey: "vouchers", singleLine: true),
                                CheckInItem("Voucher Dispense Method", "9a", icon: "shippingbox", binding: b(\.voucherDispenseMethod), fieldKey: "dispense", singleLine: true),
                                CheckInItem("Nutrition Voucher Note", "9b", icon: "fork.knife", binding: b(\.nutritionVoucherNote), fieldKey: "nutrition"),
                                CheckInItem("Transportation Voucher Note", "9c", icon: "car", binding: b(\.transportVoucherNote), fieldKey: "transport"),
                            ]
                        )
                        .padding(.horizontal, 24)

                        // Outstanding Tasks / Action Items
                        MonthlyContactTasksCard(participantID: checkIn.participantID)
                            .padding(.horizontal, 24)

                        // Active Diagnoses panel
                        ActiveDiagnosisPanel(participantID: checkIn.participantID)
                            .padding(.horizontal, 24)

                        // Medications panel
                        MedicationPanel(participantID: checkIn.participantID)
                            .padding(.horizontal, 24)

                        // Goal Progress
                        GoalProgressSection(checkIn: checkIn, store: store)
                            .padding(.horizontal, 24)

                        // Next Steps
                        CheckInNextStepsCard(checkIn: checkIn, b: b)
                            .padding(.horizontal, 24)

                        // Clinical Scales
                        CheckInScalesCard(
                            completedScales: completedScalesForCheckIn,
                            showScalePicker: $showScalePicker
                        )
                        .padding(.horizontal, 24)

                        // Export button
                        Button {
                            showExport = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.up.doc.fill")
                                Text("Export Contact Note")
                                    .bold()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 32)
                    }
                    .padding(.top, 16)
                }
            }
            .background(Color.pageBackground)
            .navigationTitle("")
            .sheet(isPresented: $showExport) {
                CheckInExportView(checkIn: checkIn, store: store)
            }
            .sheet(isPresented: $showScalePicker) {
                CheckInScalePickerSheet(checkInID: checkIn.id, participantID: checkIn.participantID)
                    .environmentObject(store)
            }
            .onAppear {
                // Show start modal if check-in is completely blank (just created)
                if !hasBeenStarted, let c = currentCheckIn {
                    let isBlank = c.followUpItems.isEmpty && c.treatmentPlanUpdates.isEmpty &&
                                  c.upcomingAppointments.isEmpty && c.recentAcuteCareEvents.isEmpty
                    if isBlank { showStartSheet = true }
                    hasBeenStarted = true
                }
            }
            .sheet(isPresented: $showStartSheet) {
                CheckInStartSheet(
                    checkIn: checkIn as MonthlyCheckIn?,
                    previousCheckIn: previousCheckIn,
                    participant: store.participant(for: checkIn.participantID),
                    store: store,
                    onCarryForward: { srcID in
                        carrySourceID = srcID
                    }
                )
                .environmentObject(store)
            }


            HStack {
                Spacer()
                Button {
                    showExport = true
                } label: {
                    Label("Export Contact Note", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
            }
            .background(Color(.windowBackgroundColor))

            // ── Finalize bar ──────────────────────────────────────────────
            FinalizeBar(
                recordType: .checkIn,
                isFinalized: checkIn.isFinalized,
                finalizedAt: checkIn.finalizedAt,
                finalizedBy: checkIn.finalizedBy,
                nurseNameBinding: nil,
                onFinalize: {
                    store.finalizeCheckIn(checkIn, by: checkIn.nurseName)
                },
                onUnfinalize: {
                    store.unfinalizeCheckIn(checkIn)
                }
            )
            }   // end outer VStack
        )
    }
}

private func acuteCareSummary(_ event: Hospitalization) -> String {
    let kind = event.kind.rawValue
    let date = !(event.admissionDate.isEmpty) ? event.admissionDate : event.date
    var pieces: [String] = [kind]
    if !date.isEmpty { pieces.append(date) }
    if !event.facility.isEmpty { pieces.append("at \(event.facility)") }
    if !event.reason.isEmpty { pieces.append("for \(event.reason)") }
    if event.kind == .emergencyDepartment {
        pieces.append("Disposition: \(event.disposition.rawValue)")
    }
    if !event.dischargeDate.isEmpty { pieces.append("Discharged \(event.dischargeDate)") }
    return pieces.joined(separator: " • ")
}

private func acuteCareExportText(_ events: [Hospitalization]) -> String {
    guard !events.isEmpty else { return "No emergency department visits or hospital admissions documented since last contact." }
    return events
        .sorted {
            let l = !$0.admissionDate.isEmpty ? $0.admissionDate : $0.date
            let r = !$1.admissionDate.isEmpty ? $1.admissionDate : $1.date
            return l > r
        }
        .map { event in
            var line = "- \(acuteCareSummary(event))"
            if !event.notes.isEmpty { line += "\n  Notes: \(event.notes)" }
            return line
        }
        .joined(separator: "\n")
}

struct LabeledTextField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundColor(.secondary)
            TextField(label, text: $text)
                .textFieldStyle(.roundedBorder)
        }
    }
}

struct MonthlyContactAcuteCareCard: View {
    @EnvironmentObject var store: AppStore
    let checkInID: UUID
    @State private var expandedIDs: Set<UUID> = []

    var checkIn: MonthlyCheckIn? { store.monthlyCheckIns.first(where: { $0.id == checkInID }) }

    private func binding<T>(_ getter: @escaping (Hospitalization) -> T, _ setter: @escaping (inout Hospitalization, T) -> Void, for eventID: UUID) -> Binding<T> {
        Binding(
            get: {
                let c = store.monthlyCheckIns.first(where: { $0.id == checkInID })
                let event = c?.recentAcuteCareEvents.first(where: { $0.id == eventID }) ?? Hospitalization()
                return getter(event)
            },
            set: { value in
                guard var c = store.monthlyCheckIns.first(where: { $0.id == checkInID }),
                      let idx = c.recentAcuteCareEvents.firstIndex(where: { $0.id == eventID }) else { return }
                setter(&c.recentAcuteCareEvents[idx], value)
                if c.recentAcuteCareEvents[idx].admissionDate.isEmpty { c.recentAcuteCareEvents[idx].admissionDate = c.recentAcuteCareEvents[idx].date }
                if c.recentAcuteCareEvents[idx].date.isEmpty { c.recentAcuteCareEvents[idx].date = c.recentAcuteCareEvents[idx].admissionDate }
                DispatchQueue.main.async { store.update(c) }
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Recent ED Visits / Hospital Admissions", systemImage: "cross.case.circle")
                    .font(.headline)
                Spacer()
                Button {
                    guard var c = checkIn else { return }
                    var event = Hospitalization()
                    event.kind = .emergencyDepartment
                    c.recentAcuteCareEvents.insert(event, at: 0)
                    DispatchQueue.main.async { store.update(c) }
                    expandedIDs.insert(event.id)
                } label: {
                    Label("Add Event", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            if let c = checkIn, c.recentAcuteCareEvents.isEmpty {
                Text("No emergency department visits or hospital admissions documented since last contact.")
                    .foregroundColor(.secondary)
                    .font(.callout)
            }

            if let c = checkIn {
                ForEach(c.recentAcuteCareEvents.sorted(by: { (!$0.admissionDate.isEmpty ? $0.admissionDate : $0.date) > (!$1.admissionDate.isEmpty ? $1.admissionDate : $1.date) })) { event in
                    DisclosureGroup(isExpanded: Binding(
                        get: { expandedIDs.contains(event.id) },
                        set: { isOn in if isOn { expandedIDs.insert(event.id) } else { expandedIDs.remove(event.id) } }
                    )) {
                        VStack(alignment: .leading, spacing: 10) {
                            Picker("Event Type", selection: binding({ $0.kind }, { $0.kind = $1 }, for: event.id)) {
                                ForEach(AcuteCareEventKind.allCases) { kind in
                                    Text(kind.rawValue).tag(kind)
                                }
                            }
                            .pickerStyle(.segmented)

                            if binding({ $0.kind }, { $0.kind = $1 }, for: event.id).wrappedValue == .emergencyDepartment {
                                Picker("ED Disposition", selection: binding({ $0.disposition }, { $0.disposition = $1 }, for: event.id)) {
                                    ForEach(EDDisposition.allCases) { d in
                                        Text(d.rawValue).tag(d)
                                    }
                                }
                            }

                            HStack(alignment: .top, spacing: 12) {
                                FormField("Visit / Admit Date") {
                                    DatePickerField("", text: binding({ !$0.admissionDate.isEmpty ? $0.admissionDate : $0.date }, {
                                        $0.admissionDate = $1; $0.date = $1
                                    }, for: event.id))
                                }
                                FormField("Discharge Date") {
                                    DatePickerField("", text: binding({ $0.dischargeDate }, { $0.dischargeDate = $1 }, for: event.id))
                                }
                            }
                            LabeledTextField(label: "Facility", text: binding({ $0.facility }, { $0.facility = $1 }, for: event.id))
                            LabeledTextField(label: "Reason", text: binding({ $0.reason }, { $0.reason = $1 }, for: event.id))
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Notes").font(.caption).foregroundColor(.secondary)
                                TextEditor(text: binding({ $0.notes }, { $0.notes = $1 }, for: event.id))
                                    .frame(minHeight: 72)
                                    .padding(8)
                                    .background(Color.sectionFill)
                                    .cornerRadius(8)
                            }

                            HStack {
                                Spacer()
                                Button(role: .destructive) {
                                    guard var c = checkIn else { return }
                                    c.recentAcuteCareEvents.removeAll { $0.id == event.id }
                                    DispatchQueue.main.async { store.update(c) }
                                    expandedIDs.remove(event.id)
                                } label: {
                                    Label("Delete Event", systemImage: "trash")
                                }
                            }
                        }
                        .padding(.top, 8)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(acuteCareSummary(event))
                                .font(.subheadline.weight(.semibold))
                            if !event.notes.isEmpty {
                                Text(event.notes)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .padding(12)
                    .background(Color.cardBackground)
                    .cornerRadius(12)
                }
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

// MARK: – Start Sheet (Carry-Forward + Templates)

enum CheckInStartMode { case carryForward, template(CheckInTemplate), blank }

enum CheckInTemplate: String, CaseIterable, Identifiable {
    case stable        = "Stable / Suppressed"
    case adherence     = "Adherence Concern"
    case housing       = "Housing / Social Crisis"
    case newEnrollment = "New Enrollment"
    case transitional  = "Transitional / Unstable"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .stable:        return "checkmark.shield.fill"
        case .adherence:     return "pills.fill"
        case .housing:       return "house.trianglebadge.exclamationmark"
        case .newEnrollment: return "person.badge.plus"
        case .transitional:  return "arrow.triangle.2.circlepath"
        }
    }
    var color: Color {
        switch self {
        case .stable:        return .green
        case .adherence:     return .purple
        case .housing:       return .orange
        case .newEnrollment: return .blue
        case .transitional:  return .pink
        }
    }
    var description: String {
        switch self {
        case .stable:        return "Virally suppressed, adherent, stable housing & finances"
        case .adherence:     return "ART adherence challenges, elevated PHQ-9, or MH barriers"
        case .housing:       return "Housing instability, financial crisis, or social emergency"
        case .newEnrollment: return "First or second month of services, orientation phase"
        case .transitional:  return "Recovering from hospitalization, moving, or life transition"
        }
    }

    func fill(into c: inout MonthlyCheckIn) {
        switch self {
        case .stable:
            c.followUpItems           = "All items from last contact resolved. No outstanding follow-up items at this time."
            c.treatmentPlanUpdates    = "No medical or behavioral health updates since last contact. Participant reports stable health status. No changes to treatment plan."
            c.upcomingAppointments    = "Appointment with HIV specialist scheduled. Participant reminded to contact office with any concerns prior to next scheduled visit."
            c.labResults              = "No new lab results since last contact. CD4 and viral load reviewed — see HIV labs section above."
            c.unplannedVisits         = "No unplanned visits, ER visits, or hospitalizations since last contact. Participant denies any acute illness."
            c.medicationChanges       = "No medication changes since last contact. Participant reports all medications as currently prescribed."
            c.skippedDosesCount       = "0 — no doses skipped this month"
            c.adherenceBarriers       = "No barriers to adherence reported. Participant reports taking medications consistently as prescribed."
            c.adherenceSelfRating     = "10 — perfect adherence reported"
            c.financeHousingChanges   = "No significant changes in finance or housing since last contact. Participant reports stable housing."
            c.abuseNeglect            = "Participant denies any abuse, neglect, or coercion since last contact. Participant reports feeling safe at home and in the community."
            c.vouchersReceived        = "Yes — participant confirmed receipt of all vouchers last month."
            c.followUpNextMonth       = "Continue monitoring care plan goals. Confirm upcoming appointments next contact."
        case .adherence:
            c.followUpItems           = "Follow up on medication adherence concerns identified last contact. Review barriers and progress."
            c.treatmentPlanUpdates    = "Participant reports ongoing challenges with ART adherence. Treatment plan reviewed with participant. Adherence counseling provided."
            c.upcomingAppointments    = "Appointment with HIV specialist scheduled to review adherence and labs. Mental health appointment recommended."
            c.labResults              = "Labs pending — participant encouraged to attend scheduled lab draw. Previous results reviewed with participant."
            c.unplannedVisits         = "No unplanned visits since last contact. Participant encouraged to contact office or seek care if symptoms arise."
            c.medicationChanges       = "No medication changes at this time. ART regimen reviewed with participant. Pill box and reminder strategies discussed."
            c.skippedDosesCount       = "Participant reports skipped doses this month — see adherence barriers below."
            c.adherenceBarriers       = "Barriers to adherence identified and discussed. Intervention strategies implemented. Referrals made as appropriate."
            c.adherenceSelfRating     = "Participant self-rates adherence — see value above."
            c.financeHousingChanges   = "No significant housing changes. Financial barriers to medication access assessed and addressed."
            c.abuseNeglect            = "Participant denies any abuse, neglect, or coercion since last contact."
            c.vouchersReceived        = "Yes — participant confirmed receipt of vouchers. Importance of nutrition and transportation support reinforced."
            c.followUpNextMonth       = "Re-assess medication adherence. Follow up on referrals made this contact. Confirm lab work completed."
        case .housing:
            c.followUpItems           = "Follow up on housing and social stability concerns identified last contact."
            c.treatmentPlanUpdates    = "Participant experiencing significant social stressors impacting health and treatment engagement. Care team notified. Plan updated to reflect current situation."
            c.upcomingAppointments    = "Participant encouraged to maintain all scheduled medical appointments despite housing instability. Transportation assistance arranged."
            c.labResults              = "Labs deferred pending stabilization of social situation. Participant encouraged to attend when possible."
            c.unplannedVisits         = "Participant assessed for recent unplanned medical encounters related to social stressors."
            c.medicationChanges       = "Medication supply assessed. Emergency refills arranged as needed. Safe medication storage evaluated."
            c.skippedDosesCount       = "Adherence assessed in context of current housing instability."
            c.adherenceBarriers       = "Housing instability identified as primary adherence barrier. Social services referrals initiated. Emergency resources provided."
            c.adherenceSelfRating     = "Participant self-rates adherence in context of current situation."
            c.financeHousingChanges   = "Significant housing and/or financial changes reported. Case management intervention initiated. Referrals to community resources made. Participant safety assessed."
            c.abuseNeglect            = "Participant safety assessed in context of housing instability. Participant denies abuse or neglect at this time."
            c.vouchersReceived        = "Vouchers provided — particularly important given current financial situation. Receipt confirmed."
            c.followUpNextMonth       = "Priority follow-up on housing stability. Confirm community resource engagement. Reassess adherence and medical engagement."
        case .newEnrollment:
            c.followUpItems           = "New enrollment orientation items reviewed with participant. Program overview provided."
            c.treatmentPlanUpdates    = "Initial comprehensive nursing assessment completed or scheduled. HIV care team identified. Treatment plan being established."
            c.upcomingAppointments    = "Initial appointments with HIV specialist and primary care being established. Lab work ordered."
            c.labResults              = "Baseline labs ordered or recently completed. Results reviewed with participant and care team."
            c.unplannedVisits         = "No unplanned visits since enrollment. Participant provided with contact information for urgent needs."
            c.medicationChanges       = "Current medication regimen reviewed and documented. ART prescribed or continued. Medications reconciled."
            c.skippedDosesCount       = "Adherence baseline being established. Participant education provided on ART importance."
            c.adherenceBarriers       = "Initial adherence assessment completed. Potential barriers identified and addressed. Support systems discussed."
            c.adherenceSelfRating     = "Baseline adherence self-rating obtained."
            c.financeHousingChanges   = "Housing stability and financial situation assessed as part of enrollment. SDOH screening completed."
            c.abuseNeglect            = "Initial safety assessment completed. Participant denies any current abuse, neglect, or coercion."
            c.vouchersReceived        = "Participant enrolled in voucher program. First vouchers issued or pending. Participant educated on voucher program."
            c.followUpNextMonth       = "Complete comprehensive nursing assessment if not yet done. Establish care team and confirm all appointments. Follow up on all referrals made at enrollment."
        case .transitional:
            c.followUpItems           = "Follow up on transition plan and stabilization progress from last contact."
            c.treatmentPlanUpdates    = "Participant in active transition period. Care plan being updated to reflect current situation and new goals. Coordination with care team ongoing."
            c.upcomingAppointments    = "Appointments being re-established following transition. Transportation and logistical support provided."
            c.labResults              = "Labs ordered or pending as part of transition reassessment. Continuity of care with previous providers coordinated."
            c.unplannedVisits         = "Participant assessed for any acute care encounters during transition period."
            c.medicationChanges       = "Medication continuity assessed and ensured during transition. Refills arranged. Any changes during hospitalization or transition reviewed."
            c.skippedDosesCount       = "Medication adherence during transition period assessed."
            c.adherenceBarriers       = "Transition-related adherence barriers identified and addressed. New support systems established."
            c.adherenceSelfRating     = "Participant self-rates adherence during this transitional period."
            c.financeHousingChanges   = "Major life transition in progress — see details above. Financial and housing situation being stabilized. Resources identified and referrals made."
            c.abuseNeglect            = "Participant safety assessed in context of transition. Participant denies any current abuse, neglect, or coercion."
            c.vouchersReceived        = "Voucher services confirmed during transition. Any interruption addressed and resolved."
            c.followUpNextMonth       = "Reassess stabilization progress. Follow up on all transition-related referrals and support systems. Confirm care team re-engagement."
        }
    }
}

struct CheckInStartSheet: View {
    let checkIn: MonthlyCheckIn?
    let previousCheckIn: MonthlyCheckIn?
    let participant: Participant?
    let store: AppStore
    let onCarryForward: (UUID) -> Void
    @Environment(\.dismiss) var dismiss

    // Smart template suggestion based on participant data
    var suggestedTemplate: CheckInTemplate? {
        guard let p = participant else { return nil }
        // Check for adherence concern indicators from recent scales
        let recentScales = store.standaloneScales.filter { $0.participantID == p.id }
        if recentScales.contains(where: { $0.scales.phq9Completed && $0.scales.phq9.total >= 10 }) {
            return .adherence
        }
        // VL suppressed → stable
        let vlLower = p.viralLoad.lowercased()
        if vlLower.contains("undetect") || vlLower == "<20" || vlLower == "<50" {
            return .stable
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {

                    // Header
                    VStack(alignment: .leading, spacing: 6) {
                        Text("How would you like to start this contact note?")
                            .font(.title3.bold())
                        if let p = participant {
                            Text("For \(p.fullName)")
                                .font(.callout).foregroundColor(.secondary)
                        }
                    }

                    // ── Carry-Forward Option ───────────────────────────────
                    if let prev = previousCheckIn {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10).fill(Color.blue.opacity(0.1))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: "doc.on.doc.fill").foregroundColor(.blue).font(.title3)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text("Carry Forward Last Contact").font(.callout.bold())
                                        Text("RECOMMENDED").font(.caption2.bold())
                                            .foregroundColor(.blue)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.1)).cornerRadius(4)
                                    }
                                    Text("Pre-fill with \(prev.monthName.isEmpty ? "last month's" : prev.monthName + "'s") note. Review and mark each field as Same or Changed.")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                            }
                            .padding(16)

                            Divider().padding(.horizontal, 16)

                            // Preview of what will be carried
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Fields that will be carried forward:").font(.caption.bold()).foregroundColor(.secondary)
                                let fields: [(String, String)] = [
                                    ("Medical Updates", prev.treatmentPlanUpdates),
                                    ("Upcoming Appointments", prev.upcomingAppointments),
                                    ("Finance/Housing", prev.financeHousingChanges),
                                    ("Voucher Notes", prev.nutritionVoucherNote),
                                    ("Follow-Up Items", prev.followUpNextMonth),
                                ]
                                ForEach(fields.filter { !$0.1.isEmpty }, id: \.0) { label, value in
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: "arrow.right").font(.caption2).foregroundColor(.blue).padding(.top, 2)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(label).font(.caption2.bold()).foregroundColor(.secondary)
                                            Text(value).font(.caption2).foregroundColor(.primary).lineLimit(2)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16).padding(.bottom, 12)

                            Divider().padding(.horizontal, 16)

                            Button {
                                applyCarryForward(from: prev)
                                dismiss()
                            } label: {
                                Text("Start with Last Contact")
                                    .frame(maxWidth: .infinity)
                                    .padding(12)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                            .padding(16)
                        }
                        .background(Color.cardBackground)
                        .cornerRadius(14)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.blue.opacity(0.3), lineWidth: 1.5))
                        .shadow(color: .blue.opacity(0.08), radius: 8, x: 0, y: 2)
                    }

                    // ── Templates ──────────────────────────────────────────
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Clinical Profile Templates").font(.callout.bold())
                            Spacer()
                            if let suggested = suggestedTemplate {
                                HStack(spacing: 4) {
                                    Image(systemName: "sparkles").font(.caption)
                                    Text("Suggested: \(suggested.rawValue)").font(.caption)
                                }
                                .foregroundColor(.accentColor)
                            }
                        }
                        Text("Pre-fills all fields with language appropriate to this participant's current clinical situation.")
                            .font(.caption).foregroundColor(.secondary)

                        ForEach(CheckInTemplate.allCases) { template in
                            Button {
                                applyTemplate(template)
                                dismiss()
                            } label: {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 9).fill(template.color.opacity(0.12))
                                            .frame(width: 40, height: 40)
                                        Image(systemName: template.icon).foregroundColor(template.color).font(.callout)
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(template.rawValue).font(.callout.bold()).foregroundColor(.adaptivePrimary)
                                            if template == suggestedTemplate {
                                                Image(systemName: "sparkles").font(.caption).foregroundColor(.accentColor)
                                            }
                                        }
                                        Text(template.description).font(.caption2).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
                                }
                                .padding(14)
                                .background(template == suggestedTemplate ? template.color.opacity(0.05) : Color.cardBackground)
                                .cornerRadius(12)
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(template == suggestedTemplate ? template.color.opacity(0.4) : Color.adaptiveSeparator, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // ── Blank ──────────────────────────────────────────────
                    Button {
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "square.and.pencil").foregroundColor(.secondary)
                            Text("Start Blank").foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding(14)
                        .background(Color.cardBackground)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.adaptiveSeparator, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(24)
            }
            .background(Color.pageBackground)
            .navigationTitle("Start Contact Note")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Skip") { dismiss() }
                }
            }
        }
        .frame(minWidth: 560, minHeight: 640)
    }

    private func applyCarryForward(from prev: MonthlyCheckIn) {
        guard var c = checkIn else { return }
        // Carry text fields from previous contact
        c.followUpItems         = prev.followUpNextMonth   // last month's follow-ups → this month's carry-in
        c.treatmentPlanUpdates  = prev.treatmentPlanUpdates
        c.upcomingAppointments  = prev.upcomingAppointments
        c.labResults            = ""   // labs should always be freshly documented
        c.unplannedVisits       = prev.unplannedVisits
        c.medicationChanges     = prev.medicationChanges
        c.skippedDosesCount     = ""   // adherence always fresh
        c.adherenceBarriers     = prev.adherenceBarriers
        c.adherenceSelfRating   = ""   // fresh
        c.financeHousingChanges = prev.financeHousingChanges
        c.abuseNeglect          = prev.abuseNeglect
        c.vouchersReceived      = ""   // always confirm fresh
        c.voucherDispenseMethod = prev.voucherDispenseMethod
        c.nutritionVoucherNote  = prev.nutritionVoucherNote
        c.transportVoucherNote  = prev.transportVoucherNote
        c.nextAppointmentType   = prev.nextAppointmentType
        // Carry problem progress notes structure (cleared text, kept structure)
        c.problemProgressNotes  = [:]
        c.problemPriority      = [:]
        c.problemProgressScale = [:]
        store.update(c)
        onCarryForward(prev.id)
    }

    private func applyTemplate(_ template: CheckInTemplate) {
        guard var c = checkIn else { return }
        template.fill(into: &c)
        store.update(c)
    }
}

// MARK: – Hero Header

struct CheckInHeroHeader: View {
    let checkIn: MonthlyCheckIn
    let b: (WritableKeyPath<MonthlyCheckIn, String>) -> Binding<String>
    let documentedCount: Int

    var contactTypeColor: Color {
        switch checkIn.contactType {
        case "Face to Face": return .green
        case "Home Visit":   return .teal
        case "Telehealth (Video)": return .blue
        default:             return .purple
        }
    }

    var contactTypeIcon: String {
        switch checkIn.contactType {
        case "Face to Face": return "person.2.fill"
        case "Home Visit":   return "house.fill"
        case "Telehealth (Video)": return "video.fill"
        default:             return "phone.fill"
        }
    }


    var body: some View {
        VStack(spacing: 0) {
            // Color band at top
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: [contactTypeColor.opacity(0.85), contactTypeColor.opacity(0.5)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .frame(height: 90)

                HStack(alignment: .bottom, spacing: 16) {
                    // Contact type badge
                    HStack(spacing: 6) {
                        Image(systemName: contactTypeIcon)
                        Text(checkIn.contactType.isEmpty ? "Telephonic" : checkIn.contactType)
                            .font(.callout.bold())
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.black.opacity(0.2))
                    .cornerRadius(20)

                    Spacer()

                    // Progress ring
                    VStack(spacing: 2) {
                        ZStack {
                            Circle().stroke(Color.white.opacity(0.3), lineWidth: 3).frame(width: 40, height: 40)
                            Circle()
                                .trim(from: 0, to: CGFloat(documentedCount) / 11.0)
                                .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .frame(width: 40, height: 40)
                                .rotationEffect(.degrees(-90))
                            Text("\(documentedCount)")
                                .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        }
                        Text("of 11").font(.system(size: 9)).foregroundColor(.white.opacity(0.8))
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 14)
            }

            // Info bar
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(checkIn.participantName.isEmpty ? "Participant Name" : checkIn.participantName)
                            .font(.title2.bold())
                        HStack(spacing: 8) {
                            Label(checkIn.contactDate.isEmpty ? "Date" : checkIn.contactDate, systemImage: "calendar")
                            Text("·")
                            Label(checkIn.monthName.isEmpty ? "Month" : checkIn.monthName, systemImage: "clock")
                        }
                        .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    // Contact type picker inline
                    Menu {
                        ForEach(["Telephonic","Face to Face","Telehealth (Video)","Home Visit"], id: \.self) { type in
                            Button(type) { b(\.contactType).wrappedValue = type }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: contactTypeIcon).foregroundColor(contactTypeColor)
                            Image(systemName: "chevron.down").font(.caption2).foregroundColor(.secondary)
                        }
                        .padding(8)
                        .background(contactTypeColor.opacity(0.08))
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }

                // Editable header fields
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "person.fill").foregroundColor(.secondary).font(.caption)
                        TextField("Nurse name", text: b(\.nurseName))
                            .font(.callout).textFieldStyle(.plain)
                    }
                    .padding(8).background(Color.inputBackground).cornerRadius(8)

                    HStack(spacing: 6) {
                        Image(systemName: "calendar").foregroundColor(.secondary).font(.caption)
                        DatePickerField("", text: b(\.contactDate))
                    }
                    .padding(8).background(Color.inputBackground).cornerRadius(8)

                    HStack(spacing: 6) {
                        Image(systemName: "calendar.badge.clock").foregroundColor(.secondary).font(.caption)
                        MonthPickerField(text: b(\.monthName))
                    }
                    .padding(8).background(Color.inputBackground).cornerRadius(8)
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
            .background(Color.cardBackground)
        }
    }
}

// MARK: – Labs Card

struct CheckInLabsCard: View {
    @EnvironmentObject var store: AppStore
    let checkIn: MonthlyCheckIn
    let b: (WritableKeyPath<MonthlyCheckIn, String>) -> Binding<String>
    let labsOlderThan6Months: Bool
    @State private var expanded = false

    var haslabs: Bool { !checkIn.cd4Count.isEmpty || !checkIn.viralLoad.isEmpty }

    private var participant: Participant? { store.participant(for: checkIn.participantID) }

    private var sharedLabDateBinding: Binding<String> {
        Binding(
            get: { !checkIn.cd4Date.isEmpty ? checkIn.cd4Date : checkIn.viralLoadDate },
            set: { newValue in
                var c = checkIn
                c.cd4Date = newValue
                c.viralLoadDate = newValue
                DispatchQueue.main.async { store.update(c) }
            }
        )
    }

    private var onARTBinding: Binding<Bool> {
        Binding(
            get: { checkIn.onART },
            set: { newValue in
                var c = checkIn
                c.onART = newValue
                if !newValue {
                    c.artRegimen = ""
                } else if c.artRegimen.isEmpty, let participant {
                    c.artRegimen = participant.artSummary
                }
                DispatchQueue.main.async {
                    store.update(c)
                    if var p = participant {
                        p.onART = newValue
                        if !newValue {
                            p.artDrugs = []
                            p.artDrugsOther = ""
                            p.artRegimen = ""
                        }
                        store.update(p)
                    }
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            Button { withAnimation(.spring(response: 0.3)) { expanded.toggle() } } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(Color.red.opacity(0.1))
                            .frame(width: 34, height: 34)
                        Image(systemName: "drop.fill").foregroundColor(.red).font(.callout)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("HIV Lab Values").font(.callout.bold())
                        if haslabs {
                            HStack(spacing: 8) {
                                if !checkIn.cd4Count.isEmpty {
                                    Text("CD4: \(checkIn.cd4Count)").font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                                if !checkIn.viralLoad.isEmpty {
                                    Text("VL: \(checkIn.viralLoad)").font(.caption2)
                                        .foregroundColor(checkIn.viralLoad.lowercased().contains("undetect") ? .green : .orange)
                                }
                                if !sharedLabDateBinding.wrappedValue.isEmpty {
                                    Text(sharedLabDateBinding.wrappedValue).font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }
                        } else {
                            Text("Tap to enter lab values").font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    if labsOlderThan6Months {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange).font(.caption)
                    }
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(14)
            }
            .buttonStyle(.plain)

            if expanded {
                Divider().padding(.horizontal, 14)
                VStack(spacing: 12) {
                    if labsOlderThan6Months {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                            Text("Lab values may be older than 6 months — verify and update.")
                                .font(.caption).foregroundColor(.orange)
                        }
                        .padding(8).background(Color.orange.opacity(0.08)).cornerRadius(8)
                    }
                    HStack(spacing: 10) {
                        TextField("CD4 Count", text: b(\.cd4Count)).textFieldStyle(.roundedBorder)
                        TextField("Viral Load", text: b(\.viralLoad)).textFieldStyle(.roundedBorder)
                        DatePickerField("Lab Date", text: sharedLabDateBinding)
                    }

                    HStack(spacing: 12) {
                        Text("On ART").font(.callout)
                        Toggle("", isOn: onARTBinding).labelsHidden()
                        Spacer()
                    }

                    if checkIn.onART {
                        CheckInARTMedicationSelector(checkIn: checkIn, regimenBinding: b(\.artRegimen))
                            .environmentObject(store)
                    }
                }
                .padding(14)
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

struct CheckInARTMedicationSelector: View {
    @EnvironmentObject var store: AppStore
    let checkIn: MonthlyCheckIn
    let regimenBinding: Binding<String>

    private var participant: Participant? { store.participant(for: checkIn.participantID) }

    private func persist(drug: String, isSelected: Bool) {
        guard var p = participant else { return }
        if isSelected {
            if !p.artDrugs.contains(drug) { p.artDrugs.append(drug) }
        } else {
            p.artDrugs.removeAll { $0 == drug }
        }
        p.artRegimen = p.artSummary
        var c = checkIn
        c.artRegimen = p.artSummary
        DispatchQueue.main.async {
            store.update(p)
            store.update(c)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ART Medications").font(.subheadline).bold()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(HIV_ART_DRUGS, id: \.self) { drug in
                    HStack(spacing: 6) {
                        Toggle("", isOn: Binding(
                            get: { participant?.artDrugs.contains(drug) ?? false },
                            set: { on in persist(drug: drug, isSelected: on) }
                        )).toggleStyle(.checkbox)
                        Text(drug).font(.callout).lineLimit(2)
                        Spacer()
                    }
                }
            }
            TextField("Other ART Medications...", text: Binding(
                get: { participant?.artDrugsOther ?? "" },
                set: { newValue in
                    guard var p = participant else { return }
                    p.artDrugsOther = newValue
                    p.artRegimen = p.artSummary
                    var c = checkIn
                    c.artRegimen = p.artSummary
                    DispatchQueue.main.async {
                        store.update(p)
                        store.update(c)
                    }
                }
            ))
            .textFieldStyle(.roundedBorder)

            if let participant, !participant.artSummary.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "pills.fill").foregroundColor(.blue)
                    Text("Regimen: \(participant.artSummary)").font(.caption).foregroundColor(.secondary)
                }
                .padding(8).background(Color.blue.opacity(0.06)).cornerRadius(8)
            } else if !regimenBinding.wrappedValue.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "pills.fill").foregroundColor(.blue)
                    Text("Regimen: \(regimenBinding.wrappedValue)").font(.caption).foregroundColor(.secondary)
                }
                .padding(8).background(Color.blue.opacity(0.06)).cornerRadius(8)
            }
        }
    }
}


struct MonthlyContactBenefitSupportCard: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID

    private var participant: Participant? { store.participant(for: participantID) }

    private func binding(_ keyPath: WritableKeyPath<Participant, String>) -> Binding<String> {
        Binding(
            get: { participant?[keyPath: keyPath] ?? "" },
            set: { newValue in
                guard var p = participant else { return }
                p[keyPath: keyPath] = newValue
                DispatchQueue.main.async { store.update(p) }
            }
        )
    }

    private func parsedDate(_ raw: String) -> Date? {
        let short = DateFormatter(); short.dateFormat = "MM/dd/yyyy"
        if let d = short.date(from: raw) { return d }
        let full = DateFormatter(); full.dateStyle = .full
        return full.date(from: raw)
    }

    private var warningMessage: String? {
        guard let participant else { return nil }
        let trimmed = participant.calFreshExpireDate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let date = parsedDate(trimmed) else { return nil }
        let cal = Calendar.current
        let now = Date()
        let startOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        if date < startOfMonth { return "CalFresh appears expired." }
        if cal.isDate(date, equalTo: now, toGranularity: .month) { return "CalFresh expires this month." }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color.teal.opacity(0.12))
                        .frame(width: 34, height: 34)
                    Image(systemName: "wallet.pass.fill")
                        .foregroundColor(.teal)
                        .font(.callout)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Benefits Snapshot").font(.callout.bold())
                    Text("CalFresh, food support, and transportation support")
                        .font(.caption2).foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(14)

            Divider().padding(.horizontal, 14)

            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    FormField("CalFresh Expire Date") { DatePickerField("", text: binding(\.calFreshExpireDate)) }
                    FormField("CalFresh Award Amount") { TextField("$", text: binding(\.calFreshAwardAmount)).textFieldStyle(.roundedBorder) }
                }
                HStack(spacing: 10) {
                    FormField("Supplemental Food Card Amount") { TextField("$", text: binding(\.supplementalFoodCardAmount)).textFieldStyle(.roundedBorder) }
                    FormField("Transportation Support") {
                        Picker("", selection: binding(\.transportationSupport)) {
                            ForEach(["Gas Card", "Bus Pass", "Para Transit", "None"], id: \.self) { Text($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                if let warningMessage {
                    HStack(spacing: 8) {
                        Image(systemName: warningMessage.contains("expired") ? "exclamationmark.triangle.fill" : "calendar.badge.exclamationmark")
                            .foregroundColor(warningMessage.contains("expired") ? .red : .orange)
                        Text(warningMessage)
                            .font(.caption)
                            .foregroundColor(warningMessage.contains("expired") ? .red : .orange)
                        Spacer()
                    }
                    .padding(10)
                    .background((warningMessage.contains("expired") ? Color.red : Color.orange).opacity(0.08))
                    .cornerRadius(8)
                }
            }
            .padding(14)
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

// MARK: – Section Group (collapsible card with multiple fields)

struct CheckInItem {
    let label: String
    let number: String
    let icon: String
    let binding: Binding<String>
    let fieldKey: String
    var singleLine: Bool = false

    init(_ label: String, _ number: String, icon: String, binding: Binding<String>, fieldKey: String, singleLine: Bool = false) {
        self.label = label; self.number = number; self.icon = icon
        self.binding = binding; self.fieldKey = fieldKey; self.singleLine = singleLine
    }

    var isDocumented: Bool { !binding.wrappedValue.isEmpty }
}

struct CheckInSectionGroup: View {
    let title: String
    let icon: String
    let color: Color
    let items: [CheckInItem]
    @State private var expanded = false

    var documentedCount: Int { items.filter { $0.isDocumented }.count }
    var allDocumented: Bool { documentedCount == items.count }

    var body: some View {
        VStack(spacing: 0) {
            // Section header — tap to expand/collapse
            Button { withAnimation(.spring(response: 0.3)) { expanded.toggle() } } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.12)).frame(width: 34, height: 34)
                        Image(systemName: icon).foregroundColor(color).font(.callout)
                    }
                    Text(title).font(.callout.bold()).foregroundColor(.adaptivePrimary)
                    Spacer()

                    // Progress pills
                    HStack(spacing: 4) {
                        ForEach(items.indices, id: \.self) { i in
                            Circle()
                                .fill(items[i].isDocumented ? color : Color.adaptiveSeparator)
                                .frame(width: 7, height: 7)
                        }
                    }

                    Text("\(documentedCount)/\(items.count)")
                        .font(.caption2).foregroundColor(allDocumented ? color : .secondary)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(allDocumented ? color.opacity(0.1) : Color.adaptiveSeparator.opacity(0.5))
                        .cornerRadius(6)

                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
            }
            .buttonStyle(.plain)

            if expanded {
                Divider().padding(.horizontal, 16)
                VStack(spacing: 0) {
                    ForEach(items.indices, id: \.self) { i in
                        CheckInFieldRow(item: items[i], accentColor: color)
                        if i < items.count - 1 {
                            Divider().padding(.leading, 16)
                        }
                    }
                }
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

// MARK: – Individual Field Row

struct CheckInFieldRow: View {
    let item: CheckInItem
    let accentColor: Color
    var isCarried: Bool = false    // true = value unchanged from carry-forward
    @State private var focused = false

    var chips: [String] { chipsFor(item.fieldKey) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Field header
            HStack(spacing: 8) {
                Text(item.number)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(accentColor)
                    .frame(width: 22, height: 22)
                    .background(accentColor.opacity(0.1))
                    .cornerRadius(4)
                Image(systemName: item.icon).font(.caption).foregroundColor(accentColor)
                Text(item.label).font(.callout).foregroundColor(.adaptivePrimary)
                Spacer()
                if item.isDocumented {
                    if isCarried {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.2.circlepath").font(.system(size: 8))
                            Text("Carried").font(.system(size: 9, weight: .medium))
                        }
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.adaptiveSeparator.opacity(0.5))
                        .cornerRadius(4)
                    } else {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(accentColor).font(.caption)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 12)

            // Quick-select outcome buttons (replacing canned phrases)
            if !chips.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(chips, id: \.self) { chip in
                            Button {
                                withAnimation(.spring(response: 0.25)) {
                                    item.binding.wrappedValue = item.binding.wrappedValue == chip ? "" : chip
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    if item.binding.wrappedValue == chip {
                                        Image(systemName: "checkmark").font(.system(size: 8, weight: .bold))
                                    }
                                    Text(chip)
                                        .font(.caption2)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(item.binding.wrappedValue == chip ? accentColor : Color.adaptiveSeparator.opacity(0.4))
                                .foregroundColor(item.binding.wrappedValue == chip ? .white : .adaptivePrimary)
                                .cornerRadius(20)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
            }

            // Text input
            if item.singleLine {
                TextField("Enter value…", text: item.binding)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(focused ? accentColor.opacity(0.04) : Color.clear)
                    .onTapGesture { focused = true }
            } else {
                ZStack(alignment: .topLeading) {
                    if item.binding.wrappedValue.isEmpty {
                        Text("Document findings or select above…")
                            .font(.callout).foregroundColor(.secondary)
                            .padding(.horizontal, 16).padding(.top, 12)
                    }
                    TextEditor(text: item.binding)
                        .font(.callout)
                        .frame(minHeight: 72)
                        .padding(.horizontal, 12)
                        .scrollContentBackground(.hidden)
                        .background(Color.clear)
                }
                .padding(.top, 4)
            }
        }
        .padding(.bottom, 10)
    }
}

// MARK: – Single Card (for follow-up)

struct CheckInSingleCard: View {
    let title: String
    let icon: String
    let color: Color
    let binding: Binding<String>
    let fieldKey: String
    @State private var expanded = false

    var chips: [String] { chipsFor(fieldKey) }

    var body: some View {
        VStack(spacing: 0) {
            Button { withAnimation(.spring(response: 0.3)) { expanded.toggle() } } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.1)).frame(width: 34, height: 34)
                        Image(systemName: icon).foregroundColor(color).font(.callout)
                    }
                    Text(title).font(.callout.bold()).foregroundColor(.adaptivePrimary)
                    Spacer()
                    if !binding.wrappedValue.isEmpty {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(color).font(.caption)
                    }
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
            }
            .buttonStyle(.plain)

            if expanded {
                Divider().padding(.horizontal, 16)
                VStack(alignment: .leading, spacing: 8) {
                    if !chips.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(chips.prefix(4), id: \.self) { chip in
                                    Button {
                                        binding.wrappedValue = binding.wrappedValue == chip ? "" : chip
                                    } label: {
                                        Text(chip).font(.caption2)
                                            .padding(.horizontal, 10).padding(.vertical, 5)
                                            .background(binding.wrappedValue == chip ? color : Color.adaptiveSeparator.opacity(0.4))
                                            .foregroundColor(binding.wrappedValue == chip ? .white : .adaptivePrimary)
                                            .cornerRadius(20)
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    ZStack(alignment: .topLeading) {
                        if binding.wrappedValue.isEmpty {
                            Text("Document findings…")
                                .font(.callout).foregroundColor(.secondary).padding(.horizontal, 4)
                        }
                        TextEditor(text: binding)
                            .font(.callout).frame(minHeight: 64)
                            .scrollContentBackground(.hidden).background(Color.clear)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

// MARK: – Next Steps Card

struct CheckInNextStepsCard: View {
    let checkIn: MonthlyCheckIn
    let b: (WritableKeyPath<MonthlyCheckIn, String>) -> Binding<String>
    @State private var expanded = false

    var chips11: [String] { chipsFor("Follow-Up Next") }

    var body: some View {
        VStack(spacing: 0) {
            Button { withAnimation(.spring(response: 0.3)) { expanded.toggle() } } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(Color.indigo.opacity(0.1)).frame(width: 34, height: 34)
                        Image(systemName: "arrow.right.circle.fill").foregroundColor(.indigo).font(.callout)
                    }
                    Text("Next Steps & Follow-Up").font(.callout.bold())
                    Spacer()
                    let done = [checkIn.followUpNextMonth, checkIn.nextAppointmentType, checkIn.nextAppointmentDate]
                        .filter { !$0.isEmpty }.count
                    Text("\(done)/3").font(.caption2).foregroundColor(.secondary)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
            }
            .buttonStyle(.plain)

            if expanded {
                Divider().padding(.horizontal, 16)
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("11) Follow-Up Items for Next Month", systemImage: "list.bullet")
                            .font(.caption.bold()).foregroundColor(.secondary)
                        if !chips11.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(chips11.prefix(4), id: \.self) { chip in
                                        Button {
                                            b(\.followUpNextMonth).wrappedValue = chip
                                        } label: {
                                            Text(chip).font(.caption2)
                                                .padding(.horizontal, 10).padding(.vertical, 5)
                                                .background(Color.adaptiveSeparator.opacity(0.4))
                                                .foregroundColor(.adaptivePrimary).cornerRadius(20)
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        TextEditor(text: b(\.followUpNextMonth))
                            .font(.callout).frame(height: 60)
                            .scrollContentBackground(.hidden).background(Color.inputBackground)
                            .cornerRadius(8)
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("12) Appointment Type", systemImage: "calendar.badge.checkmark")
                                .font(.caption.bold()).foregroundColor(.secondary)
                            TextField("e.g. HIV Specialist, Primary Care", text: b(\.nextAppointmentType))
                                .textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Next Appointment Date", systemImage: "calendar")
                                .font(.caption.bold()).foregroundColor(.secondary)
                            DatePickerField("", text: b(\.nextAppointmentDate))
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

// MARK: – Scales Card

struct CheckInScalesCard: View {
    let completedScales: [StandaloneScaleRecord]
    @Binding var showScalePicker: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.1)).frame(width: 34, height: 34)
                    Image(systemName: "chart.bar.doc.horizontal").foregroundColor(.accentColor).font(.callout)
                }
                Text("Clinical Scales").font(.callout.bold())
                Spacer()
                Button {
                    showScalePicker = true
                } label: {
                    Label("Add Scale", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered).tint(.accentColor).controlSize(.small)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)

            if !completedScales.isEmpty {
                Divider().padding(.horizontal, 16)
                VStack(spacing: 0) {
                    ForEach(completedScales) { sc in
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(.green).font(.callout)
                            Text(ScaleType(rawValue: sc.scaleType)?.displayName ?? sc.scaleType)
                                .font(.callout)
                            Spacer()
                            Text(sc.completedDate).font(.caption2).foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                    }
                }
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }
}

// Helper: map fieldKey to chips
// Outcome quick-select phrases — now keyed by fieldKey for clarity
private let negativeChips: [String: [String]] = [
    "Follow-Up":     ["All items from last contact resolved", "No outstanding follow-up items"],
    "Medical":       ["No medical or BH updates since last contact", "No changes to treatment plan",
                      "Participant reports stable health status", "Seen by primary care since last contact",
                      "Seen by HIV specialist since last contact", "Reports improvement in health"],
    "Appointments":  ["No upcoming appointments in next 30 days", "PCP appointment scheduled",
                      "HIV specialist appointment scheduled", "Lab work ordered", "Appointment TBD",
                      "Dental appointment scheduled", "MH appointment scheduled"],
    "Lab":           ["No new lab results since last contact", "Labs reviewed — within acceptable range",
                      "CD4 and VL reviewed — see HIV labs section", "Results pending"],
    "Unplanned":     ["No unplanned visits, ER, or hospitalizations since last contact",
                      "One ER visit since last contact — see details", "Hospitalized since last contact",
                      "Urgent care visit since last contact"],
    "Medication":    ["No medication changes since last contact", "New medication added — see details",
                      "ART regimen modified by HIV specialist", "All medications current as prescribed",
                      "Running low on medications — refill requested"],
    "Skipped":       ["0 — no doses skipped", "1–2 doses skipped", "3 or more doses skipped",
                      "Missed doses due to side effects", "Missed doses due to supply issue"],
    "Barriers":      ["No barriers reported", "Forgetting doses", "Side effects limiting adherence",
                      "Cost / supply issues", "Mental health affecting adherence",
                      "Substance use affecting adherence", "Schedule conflicts"],
    "Rating":        ["10 — perfect adherence", "8 — near-perfect", "7", "6", "5 — moderate",
                      "4", "3 — poor", "2 — very poor", "1"],
    "Finance":       ["No significant changes in finance or housing since last contact",
                      "Participant reports stable housing", "Financial hardship — resources provided",
                      "Housing situation changed — case management initiated",
                      "Medi-Cal renewal completed", "Benefits review completed"],
    "Abuse":         ["Participant denies any abuse, neglect, or coercion since last contact",
                      "Participant reports feeling safe at home and in the community",
                      "Safety planning reviewed with participant"],
    "Vouchers":      ["Yes — all vouchers received", "No — vouchers not received — reissuing",
                      "Partial — nutrition received, transportation pending"],
    "Nutrition":     ["Participant continues to benefit from nutrition voucher in alignment with care plan goals"],
    "Transport":     ["Participant continues to benefit from transportation voucher to attend medical and psychosocial appointments"],
    "Follow-Up Next":["No new follow-up items identified", "Schedule lab work next month",
                      "Confirm upcoming specialist appointment", "Follow up on pending referral",
                      "Reassess medication adherence", "Verify receipt of next month's vouchers"],
]

private func chipsFor(_ key: String) -> [String] {
    let lower = key.lowercased()
    if lower.contains("follow") && lower.contains("last") { return negativeChips["Follow-Up"] ?? [] }
    if lower.contains("medical") || lower.contains("bh") { return negativeChips["Medical"] ?? [] }
    if lower.contains("appoint") { return negativeChips["Appointments"] ?? [] }
    if lower.contains("lab") { return negativeChips["Lab"] ?? [] }
    if lower.contains("unplanned") { return negativeChips["Unplanned"] ?? [] }
    if lower.contains("medic") { return negativeChips["Medication"] ?? [] }
    if lower.contains("skip") || lower.contains("doses") { return negativeChips["Skipped"] ?? [] }
    if lower.contains("barrier") { return negativeChips["Barriers"] ?? [] }
    if lower.contains("rating") { return negativeChips["Rating"] ?? [] }
    if lower.contains("finance") || lower.contains("housing") { return negativeChips["Finance"] ?? [] }
    if lower.contains("abuse") || lower.contains("neglect") { return negativeChips["Abuse"] ?? [] }
    if lower.contains("voucher") { return negativeChips["Vouchers"] ?? [] }
    if lower.contains("nutrition") { return negativeChips["Nutrition"] ?? [] }
    if lower.contains("transport") { return negativeChips["Transport"] ?? [] }
    if lower.contains("follow") && lower.contains("next") { return negativeChips["Follow-Up Next"] ?? [] }
    if lower.contains("followup_last") { return negativeChips["Follow-Up"] ?? [] }
    return []
}

struct GoalProgressSection: View {
    let checkIn: MonthlyCheckIn
    let store: AppStore

    // Get active care plan problems for this participant
    var activeProblems: [CarePlanProblem] {
        guard !checkIn.participantID.uuidString.isEmpty,
              let participant = store.participant(for: checkIn.participantID) else {
            return []
        }
        return store.carePlans(for: participant)
            .flatMap { $0.problems }
            .filter { $0.status == .active || $0.status == .ongoing }
    }

    var body: some View {
        FormCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("10) Progress Towards Goals", systemImage: "checklist")
                        .font(.subheadline).bold()
                    Spacer()
                    if !activeProblems.isEmpty {
                        Text("\(activeProblems.count) active problem(s)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }

                if activeProblems.isEmpty {
                    // Fallback free-text field if no care plan exists
                    VStack(alignment: .leading, spacing: 6) {
                        Text("No active care plan problems found — enter goals progress below:")
                            .font(.caption).foregroundColor(.secondary)
                        PolishableTextEditor(
                            text: Binding(
                                get: { checkIn.goalProgress },
                                set: { v in var c = checkIn; c.goalProgress = v; store.update(c) }
                            ),
                            height: 80,
                            placeholder: "Describe participant's progress towards care plan goals..."
                        )
                    }
                } else {
                    ForEach(activeProblems) { problem in
                        ProblemProgressRow(
                            problem: problem,
                            checkIn: checkIn,
                            store: store
                        )
                    }
                }
            }
        }
    }
}

struct ProblemScaleSlider: View {
    let title: String
    let levelText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let labels: [Int: String]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption).foregroundColor(.secondary)
                Spacer()
                Text(levelText).font(.caption.bold()).foregroundColor(.adaptivePrimary)
            }
            Slider(value: $value, in: range, step: 1)
            HStack {
                Text(labels[Int(range.lowerBound)] ?? "")
                Spacer()
                Text(labels[Int(range.upperBound)] ?? "")
            }
            .font(.caption2).foregroundColor(.secondary)
        }
    }
}

struct ProblemProgressRow: View {
    let problem: CarePlanProblem
    let checkIn: MonthlyCheckIn
    let store: AppStore

    var pid: String { problem.id.uuidString }

    var deferred: Bool         { checkIn.problemDeferred[pid] ?? false }
    var addressedAbove: Bool   { checkIn.problemAddressedAbove[pid] ?? false }
    var note: String           { checkIn.problemProgressNotes[pid] ?? "" }
    var priority: ProblemPriorityLevel { ProblemPriorityLevel(rawValue: checkIn.problemPriority[pid] ?? ProblemPriorityLevel.moderate.rawValue) ?? .moderate }
    var progress: ProblemProgressLevel { ProblemProgressLevel(rawValue: checkIn.problemProgressScale[pid] ?? ProblemProgressLevel.limited.rawValue) ?? .limited }

    func update(_ transform: (inout MonthlyCheckIn) -> Void) {
        var c = checkIn
        transform(&c)
        store.update(c)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Problem title + status badge
            HStack(spacing: 8) {
                Circle()
                    .fill(problem.status == .active ? Color.orange : Color.blue)
                    .frame(width: 8, height: 8)
                Text(problem.title).font(.callout).bold()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(problem.status.rawValue)
                    .font(.caption2)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.gray.opacity(0.12))
                    .cornerRadius(4)
            }

            // Checkboxes
            HStack(spacing: 20) {
                Toggle(isOn: Binding(
                    get: { deferred },
                    set: { v in update { $0.problemDeferred[pid] = v } }
                )) {
                    Text("Deferred").font(.callout)
                }
                .toggleStyle(.checkbox)

                Toggle(isOn: Binding(
                    get: { addressedAbove },
                    set: { v in update { $0.problemAddressedAbove[pid] = v } }
                )) {
                    Text("Addressed Above").font(.callout)
                }
                .toggleStyle(.checkbox)
            }

            if !deferred && !addressedAbove {
                VStack(alignment: .leading, spacing: 10) {
                    ProblemScaleSlider(
                        title: "Priority",
                        levelText: priority.label,
                        value: Binding(
                            get: { Double(priority.rawValue) },
                            set: { v in update { $0.problemPriority[pid] = Int(v.rounded()) } }
                        ),
                        range: 1...4,
                        labels: [1: "Low", 4: "Critical"]
                    )
                    ProblemScaleSlider(
                        title: "Progress",
                        levelText: progress.label,
                        value: Binding(
                            get: { Double(progress.rawValue) },
                            set: { v in update { $0.problemProgressScale[pid] = Int(v.rounded()) } }
                        ),
                        range: 0...4,
                        labels: [0: "No Progress", 4: "Maintenance Mode"]
                    )
                }

                // Progress note
                PolishableTextEditor(
                    text: Binding(
                        get: { note },
                        set: { v in update { $0.problemProgressNotes[pid] = v } }
                    ),
                    height: 72,
                    placeholder: "Describe progress on this problem since last contact..."
                )
            } else if deferred {
                Text("Deferred to next contact.")
                    .font(.caption).foregroundColor(.secondary)
                    .padding(6).background(Color.gray.opacity(0.06)).cornerRadius(6)
            } else {
                Text("Addressed in notes above.")
                    .font(.caption).foregroundColor(.secondary)
                    .padding(6).background(Color.green.opacity(0.06)).cornerRadius(6)
            }
        }
        .padding(12)
        .background(Color.gray.opacity(0.04))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.12), lineWidth: 1))
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Export Views
// ─────────────────────────────────────────────────────────────────────────────

struct ExportView: View {
    let assessment: AssessmentRecord
    @EnvironmentObject var store: AppStore
    @State private var exportText = ""
    @State private var showSavePanel = false
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Assessment Export").font(.title2).bold().padding(.horizontal)
                TextEditor(text: $exportText)
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal)
                HStack {
                    Button("Copy to Clipboard") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(exportText, forType: .string)
                    }
                    .buttonStyle(.bordered)
                    Button("Save as Text File") {
                        saveFile(text: exportText, filename: "Assessment_\(assessment.demographics.fullName.replacingOccurrences(of: " ", with: "_")).txt")
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                    Button("Done") { dismiss() }
                }
                .padding()
            }
            .padding(.top)
        }
        .frame(minWidth: 700, minHeight: 600)
        .onAppear {
            DispatchQueue.main.async {
                let participant = store.participant(for: assessment.participantID)
                let cfaV3 = store.cfaV3(for: assessment.id)
                exportText = ReportGenerator.generateAssessmentReport(assessment, participant: participant, cfaV3: cfaV3)
            }
        }
    }

    func saveFile(text: String, filename: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = filename
        panel.allowedContentTypes = [.plainText]
        let dir = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first?
            .appendingPathComponent("MCWP_Notes", isDirectory: true)
        if let dir = dir {
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                panel.directoryURL = dir
            } catch {
                NSSound.beep()
            }
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            NSSound.beep()
        }
    }
}

/// Scale picker for the monthly check-in — saves results linked to the check-in ID
struct CheckInScalePickerSheet: View {
    let checkInID: UUID
    let participantID: UUID
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var selectedScale: ScaleType? = nil
    @State private var showingAdmin = false

    let scales: [(ScaleType, String)] = [
        (.sdoh,   "Social determinants of health"),
        (.katz,   "6 basic activities of daily living"),
        (.lawton, "8 instrumental activities of daily living"),
        (.phq9,   "9-item depression screening"),
        (.gad7,   "7-item anxiety screening"),
        (.pam13,  "13-item patient activation"),
        (.sf36,   "36-item general health survey"),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "chart.bar.doc.horizontal").font(.title2).foregroundColor(.accentColor)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Add a Scale to This Contact").font(.title3).bold()
                        Text("Select a scale to administer. Results link to this check-in and appear in the export.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(20).background(Color.cardBackground)
                Divider()

                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(scales, id: \.0) { scale, desc in
                            Button {
                                selectedScale = scale
                                showingAdmin = true
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: scale.icon).font(.title3).foregroundColor(.accentColor).frame(width: 32)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(scale.displayName).font(.callout).bold().foregroundColor(.adaptivePrimary)
                                        Text(desc).font(.caption2).foregroundColor(.secondary).lineLimit(2)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
                                }
                                .padding(14)
                                .background(Color.inputBackground)
                                .cornerRadius(10)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.adaptiveSeparator, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Clinical Scales")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .frame(minWidth: 520, minHeight: 440)
        .sheet(isPresented: $showingAdmin) {
            if let scale = selectedScale {
                CheckInScaleAdminSheet(checkInID: checkInID, participantID: participantID, scale: scale)
                    .environmentObject(store)
            }
        }
    }
}

/// Administers a scale linked to a specific check-in
struct CheckInScaleAdminSheet: View {
    let checkInID: UUID
    let participantID: UUID
    let scale: ScaleType
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var tempAssessmentID = UUID()
    @State private var isReady = false
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Group {
                if isReady {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            FormCard {
                                FormField("Notes") {
                                    TextField("Optional scale notes…", text: $notes).textFieldStyle(.roundedBorder)
                                }
                            }
                            .padding(.horizontal, 24).padding(.top, 20)
                            Group {
                                switch scale {
                                case .katz:   KatzScaleView(assessmentID: tempAssessmentID)
                                case .lawton: LawtonScaleView(assessmentID: tempAssessmentID)
                                case .phq9:   PHQ9ScaleView(assessmentID: tempAssessmentID)
                                case .gad7:   GAD7ScaleView(assessmentID: tempAssessmentID)
                                case .pam13:  PAM13ScaleView(assessmentID: tempAssessmentID)
                                case .sdoh:   SDOHScaleView(assessmentID: tempAssessmentID)
                                case .sf36:   SF36ScaleView(assessmentID: tempAssessmentID)
                                }
                            }
                            .padding(24)
                        }
                    }
                } else {
                    ProgressView("Preparing scale…").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(scale.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        store.assessments.removeAll { $0.id == tempAssessmentID }; store.save(); dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save Scale") { saveAndDismiss() }.buttonStyle(.borderedProminent).disabled(!isReady)
                }
            }
        }
        .frame(minWidth: 680, minHeight: 560)
        .onAppear {
            var a = AssessmentRecord()
            a.id = tempAssessmentID; a.participantID = participantID
            let df = DateFormatter(); df.dateFormat = "MM/dd/yyyy"
            a.assessDate = df.string(from: Date())
            a.assessmentType = "Check-In Scale — \(scale.displayName)"
            store.assessments.append(a); store.save()
            isReady = true
        }
    }

    func saveAndDismiss() {
        guard let a = store.assessment(for: tempAssessmentID) else { return }
        var record = StandaloneScaleRecord()
        record.participantID = participantID
        record.scaleType = scale.rawValue
        let df = DateFormatter(); df.dateFormat = "MM/dd/yyyy"
        record.completedDate = df.string(from: Date())
        record.scales = a.scales
        record.notes = notes
        record.completedByCheckInID = checkInID
        store.standaloneScales.append(record)
        store.assessments.removeAll { $0.id == tempAssessmentID }
        store.save()
        dismiss()
    }
}

struct CheckInExportView: View {
    let checkIn: MonthlyCheckIn
    let store: AppStore
    @State private var exportText = ""
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                // Action bar
                HStack(spacing: 12) {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(exportText, forType: .string)
                    } label: {
                        Label("Copy to Clipboard", systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        saveToFile()
                    } label: {
                        Label("Save as Text File…", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()
                    Button("Done") { dismiss() }
                }
                .padding(16)
                .background(Color.cardBackground)

                Divider()

                TextEditor(text: $exportText)
                    .font(.system(.body, design: .monospaced))
                    .padding(12)
            }
        }
        .frame(minWidth: 720, minHeight: 540)
        .onAppear {
            let problemNames  = buildProblemNameMap()
            let allProblems   = buildAllActiveProblems()
            let scaleRecords  = buildCheckInScales()
            exportText = ReportGenerator.generateCheckInReport(
                checkIn,
                participant: store.participant(for: checkIn.participantID),
                problemNames:  problemNames,
                allProblems:   allProblems,
                checkInScales: scaleRecords,
                participantTasks: store.outstandingTasks(for: checkIn.participantID)
            )
            // Append medication list
            let participant = store.participant(for: checkIn.participantID)
            ReportGenerator.appendMedications(participant, to: &exportText)
        }
    }

    /// Returns ordered list of (problemID, problemTitle, [goalStrings]) for all active problems
    func buildAllActiveProblems() -> [(String, String, [String])] {
        let carePlans = store.carePlans.filter {
            $0.participantID == checkIn.participantID && !$0.isDeleted
        }
        // Use the most recently updated care plan
        guard let cp = carePlans.sorted(by: { $0.updatedAt > $1.updatedAt }).first else { return [] }
        return cp.problems
            .filter { $0.isActive }   // CarePlanProblem uses isActive (status == .active/.ongoing)
            .map { p in (p.id.uuidString, p.title, p.goals) }
    }

    /// Returns standalone scale records linked to this check-in
    func buildCheckInScales() -> [StandaloneScaleRecord] {
        store.standaloneScales.filter {
            $0.completedByCheckInID == checkIn.id
        }
    }

    func buildProblemNameMap() -> [String: String] {
        var map: [String: String] = [:]
        let participantCarePlans = store.carePlans.filter {
            $0.participantID == checkIn.participantID && !$0.isDeleted
        }
        for cp in participantCarePlans {
            for problem in cp.problems {
                map[problem.id.uuidString] = problem.title
            }
        }
        return map
    }

    func saveToFile() {
        let panel = NSSavePanel()
        let df = DateFormatter(); df.dateFormat = "yyyyMMdd"
        let name = checkIn.participantName.replacingOccurrences(of: " ", with: "_")
        panel.nameFieldStringValue = "CheckIn_\(name)_\(df.string(from: Date())).txt"
        panel.allowedContentTypes = [.plainText]
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            .first?.appendingPathComponent("MCWP_Notes", isDirectory: true)
        if let dir { try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); panel.directoryURL = dir }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? exportText.write(to: url, atomically: true, encoding: .utf8)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Report Generator
// ─────────────────────────────────────────────────────────────────────────────

struct ReportGenerator {
    static func generateAssessmentReport(_ a: AssessmentRecord, participant: Participant? = nil, cfaV3: CFAAssessmentV3? = nil) -> String {
        var lines = [String]()
        let W = String(repeating: "═", count: 72)
        let D = String(repeating: "─", count: 72)
        lines += [W, "MEDI-CAL AIDS WAIVER PROGRAM — COMPREHENSIVE NURSING ASSESSMENT",
                  "CFA Scoring Tool • HCBS 1050", W, ""]
        lines += ["Assessment Type   : \(a.assessmentType)",
                  "Date of Assessment: \(a.assessDate)",
                  "Participant Name  : \(a.demographics.fullName)",
                  "Date of Birth     : \(a.demographics.dateOfBirth)",
                  "Medi-Cal ID       : \(a.demographics.mediCalID)",
                  "Assessing Nurse   : \(a.nurseName)", ""]
        lines += [D, "HIV INFORMATION", D, ""]
        lines += ["  CD4: \(a.hivInfo.cd4Count) (\(a.hivInfo.cd4Date))",
                  "  Viral Load: \(a.hivInfo.viralLoad) (\(a.hivInfo.viralLoadDate))",
                  "  On ART: \(a.hivInfo.onART ? "Yes — \(a.hivInfo.artRegimen)" : "No")",
                  "  Virally Suppressed: \(a.hivInfo.virallySuppressed)", ""]

        // Medication list from participant
        if let p = participant {
            let meds = p.medications.filter { $0.isActive }
            if !meds.isEmpty {
                lines += [D, "CURRENT MEDICATIONS (\(meds.count))", D, ""]
                let art   = meds.filter { $0.isART }
                let other = meds.filter { !$0.isART }
                if !art.isEmpty {
                    lines.append("  ANTIRETROVIRALS (ART):")
                    for m in art {
                        var line = "    • \(m.name)"
                        if !m.dose.isEmpty      { line += " \(m.dose)" }
                        if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                        lines.append(line)
                    }
                    lines.append("")
                }
                if !other.isEmpty {
                    lines.append("  OTHER MEDICATIONS:")
                    for m in other {
                        var line = "    • \(m.name)"
                        if !m.dose.isEmpty      { line += " \(m.dose)" }
                        if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                        if !m.indication.isEmpty { line += " [for: \(m.indication)]" }
                        lines.append(line)
                    }
                    lines.append("")
                }
            }
        }

        lines += [D, "CFA SCORING SUMMARY", D, ""]

        if let v3 = cfaV3, !v3.domainResults.isEmpty {
            // ── V3 Wizard-based CFA export ────────────────────────────────
            lines.append("  CFA Assessment Tool: Wizard Edition")
            lines.append("  Completed: \(v3.validationComplete ? "Yes — Validated by Clinician" : "In Progress")")
            if v3.objectivePresentation.hasContent {
                lines += ["", "  PARTICIPANT PRESENTATION AT CONTACT", "  Contact Type: \(v3.objectivePresentation.contactType)",
                          "  " + v3.objectivePresentation.narrativeSummary, ""]
            }
            let domainOrder = ["NUTRITION","HYGIENE","EXCRETION","ACTIVITY","TREATMENT"]
            var nursingSubtotal = 0

            lines.append("  DOMAIN SCORE SUMMARY")
            for domID in domainOrder {
                guard let dr = v3.domainResults.first(where: { $0.id == domID }) else { continue }
                nursingSubtotal += dr.finalScore
                lines.append("    • \(dr.displayName): \(dr.finalScore)/11 (\(dr.interpretation))\(dr.clinicianAgreed ? "" : " [Clinician Adjusted]")")
            }
            lines.append("  Nursing CFA Subtotal (Wizard):        \(nursingSubtotal)")
            lines.append("  Psychosocial CFA Score:               \(a.psychosocialScore.map { "\($0)" } ?? "[Pending]")")
            if let total = a.totalCFAScore {
                lines.append("  TOTAL CFA SCORE:                      \(total)")
            }

            for domID in domainOrder {
                guard let dr = v3.domainResults.first(where: { $0.id == domID }) else { continue }
                let bar = String(repeating: "─", count: 50)
                lines += ["", "  \(dr.displayName.uppercased())",
                          "  Score: \(dr.finalScore)/11  (\(dr.interpretation))\(dr.clinicianAgreed ? "" : "  [Clinician Adjusted]")",
                          "  \(bar)"]

                if !dr.reasoningBullets.isEmpty {
                    lines.append("  Scoring Factors:")
                    for bullet in dr.reasoningBullets {
                        lines.append("    • \(bullet.replacingOccurrences(of: "Wizard: ", with: ""))")
                    }
                    lines.append("")
                }

                let narrative = dr.displayNarrative.trimmingCharacters(in: .whitespacesAndNewlines)
                if !narrative.isEmpty {
                    lines.append("  Narrative Justification:")
                    for para in narrative.components(separatedBy: "\n\n") where !para.trimmingCharacters(in: .whitespaces).isEmpty {
                        lines.append("    \(para.trimmingCharacters(in: .whitespaces))")
                        lines.append("")
                    }
                }
            }
        } else {
            // ── Legacy domain-based CFA export ───────────────────────────
            for domain in a.cfaDomains.sorted(by: { $0.domainNumber < $1.domainNumber }) {
                lines.append("  \(domain.domainNumber). \(domain.domainName.padding(toLength: 30, withPad: " ", startingAt: 0))  Score: \(domain.score.rawValue)  (\(domain.score.label))")
                for reason in domain.suggestedReasons { lines.append("     • \(reason)") }
                if !domain.clinicianNotes.isEmpty { lines.append("     NCM Notes: \(domain.clinicianNotes)") }
                lines.append("")
            }
            lines.append("  Nursing CFA Subtotal (1–5):           \(a.nursingCFASubtotal)")
            lines.append("  Psychosocial CFA Score:               \(a.psychosocialScore.map { "\($0)" } ?? "[Pending]")")
            if let total = a.totalCFAScore { lines.append("  TOTAL CFA SCORE:                      \(total)") }
        }
        lines += ["", D, "OVERALL SDOH & MH FINDINGS", D, ""]
        lines.append(a.overallSDOHSummary.isEmpty ? "[Not entered]" : a.overallSDOHSummary)
        lines += ["", "Document generated: \(Date())"]
        return lines.joined(separator: "\n")
    }

    static func generateCheckInReport(
        _ c: MonthlyCheckIn,
        participant: Participant? = nil,
        problemNames:  [String: String] = [:],
        allProblems:   [(String, String, [String])] = [],   // (id, title, goals)
        checkInScales: [StandaloneScaleRecord] = [],
        participantTasks: [ParticipantTask] = []
    ) -> String {
        var lines = [String]()
        let W = String(repeating: "═", count: 72)
        let D = String(repeating: "─", count: 72)
        let contactType = c.contactType.isEmpty ? "Telephonic" : c.contactType
        lines += [W,
                  "\(c.contactDate) — \(contactType) \(c.monthName) Monthly Contact",
                  "Participant: \(c.participantName)   |   Nurse: \(c.nurseName)", W, ""]

        // HIV Labs section
        if !c.cd4Count.isEmpty || !c.viralLoad.isEmpty {
            let sharedLabDate = !c.cd4Date.isEmpty ? c.cd4Date : c.viralLoadDate
            lines += ["HIV LAB VALUES:", ""]
            if !sharedLabDate.isEmpty {
                lines.append("   Lab Date: \(sharedLabDate)")
            }
            if !c.cd4Count.isEmpty {
                lines.append("   CD4 Count: \(c.cd4Count)")
            }
            if !c.viralLoad.isEmpty {
                lines.append("   Viral Load: \(c.viralLoad)")
            }
            lines.append("   On ART: \(c.onART ? (c.artRegimen.isEmpty ? "Yes" : "Yes — \(c.artRegimen)") : "No")")
            lines.append("")
        }

        lines += ["BENEFITS SNAPSHOT:", ""]
        let calFreshDate = (participant?.calFreshExpireDate ?? "").isEmpty ? c.calFreshExpireDate : (participant?.calFreshExpireDate ?? "")
        let calFreshAward = (participant?.calFreshAwardAmount ?? "").isEmpty ? c.calFreshAwardAmount : (participant?.calFreshAwardAmount ?? "")
        let supplementalFood = (participant?.supplementalFoodCardAmount ?? "").isEmpty ? c.supplementalFoodCardAmount : (participant?.supplementalFoodCardAmount ?? "")
        let transportSupport = (participant?.transportationSupport ?? "").isEmpty ? c.transportationSupport : (participant?.transportationSupport ?? "")
        lines.append("   CalFresh Expire Date: \(calFreshDate.isEmpty ? "[Not documented]" : calFreshDate)")
        lines.append("   CalFresh Award Amount: \(calFreshAward.isEmpty ? "[Not documented]" : calFreshAward)")
        lines.append("   Supplemental Food Card Amount: \(supplementalFood.isEmpty ? "[Not documented]" : supplementalFood)")
        lines.append("   Transportation Support: \(transportSupport.isEmpty ? "[Not documented]" : transportSupport)")
        lines.append("")

        func item(_ label: String, _ value: String) {
            lines += ["\(label):", "   \(value.isEmpty ? "[Not documented]" : value)", ""]
        }
        lines += ["Outstanding Tasks / Action Items:", ""]
        let outstanding = participantTasks.filter { $0.status != .completed }
        if outstanding.isEmpty {
            lines.append("   [No outstanding tasks documented]")
            lines.append("")
        } else {
            for task in outstanding {
                lines.append("   • \(task.title.isEmpty ? "Untitled Task" : task.title) — \(task.assignedTo.label) — Due \(task.dueDate) — \(task.status.rawValue)")
                if !task.detail.isEmpty { lines.append("     \(task.detail)") }
                lines.append("")
            }
        }
        item("1) Medical / Behavioral Health / Treatment Plan Updates", c.treatmentPlanUpdates)
        item("2) Upcoming Medical Appointments (Next 30 Days)", c.upcomingAppointments)
        item("3) Recent Emergency Department Visits / Hospital Admissions", c.recentAcuteCareEvents.isEmpty ? c.unplannedVisits : acuteCareExportText(c.recentAcuteCareEvents))
        item("6a) Skipped Doses (past 30 days)", c.skippedDosesCount)
        item("6b) Adherence Barriers", c.adherenceBarriers)
        item("6c) Self-Rated Adherence (0-10)", c.adherenceSelfRating)
        item("7) Finance and Housing Changes Since Last Contact", c.financeHousingChanges)
        item("8) Abuse, Neglect, or Coercion Since Last Contact", c.abuseNeglect)
        item("9) Received Last Month's Vouchers", c.vouchersReceived)
        item("9a) Voucher Dispense Method", c.voucherDispenseMethod)
        item("9b) Nutrition Voucher", c.nutritionVoucherNote)
        item("9c) Transportation Voucher", c.transportVoucherNote)

        // ── 10) Progress Towards Goals — ALL active problems listed ──────────
        lines += ["10) Progress Towards Goals:", ""]
        if allProblems.isEmpty {
            // Fallback: only show documented notes (old behaviour)
            if c.problemProgressNotes.isEmpty && c.goalProgress.isEmpty {
                lines.append("   [Not documented]")
            } else {
                if !c.goalProgress.isEmpty { lines.append("   \(c.goalProgress)") }
                for (pid, note) in c.problemProgressNotes.sorted(by: { $0.key < $1.key }) where !note.isEmpty {
                    let name = problemNames[pid] ?? "Problem"
                    var tag = ""
                    if c.problemDeferred[pid] == true        { tag = " [DEFERRED]" }
                    if c.problemAddressedAbove[pid] == true  { tag = " [ADDRESSED ABOVE]" }
                    lines += ["   \(name)\(tag):", "   \(note)", ""]
                }
            }
        } else {
            // Show ALL active problems, with notes if documented or "[Not documented]" if not
            if !c.goalProgress.isEmpty { lines.append("   \(c.goalProgress)"); lines.append("") }
            for (pid, title, goals) in allProblems {
                var tag = ""
                if c.problemDeferred[pid] == true        { tag = " [DEFERRED]" }
                if c.problemAddressedAbove[pid] == true  { tag = " [ADDRESSED ABOVE]" }
                lines.append("   ▸ \(title)\(tag)")
                // List goals
                for goal in goals where !goal.isEmpty {
                    lines.append("     Goal: \(goal)")
                }
                // Progress note
                let note = c.problemProgressNotes[pid] ?? ""
                let pLevel = ProblemPriorityLevel(rawValue: c.problemPriority[pid] ?? ProblemPriorityLevel.moderate.rawValue)?.label ?? "Moderate"
                let progLevel = ProblemProgressLevel(rawValue: c.problemProgressScale[pid] ?? ProblemProgressLevel.limited.rawValue)?.label ?? "Limited Progress"
                lines.append("     Priority: \(pLevel)  •  Progress Scale: \(progLevel)")
                if note.isEmpty {
                    lines.append("     Progress Note: [Not documented this contact]")
                } else {
                    lines.append("     Progress Note: \(note)")
                }
                lines.append("")
            }
        }
        lines.append("")

        item("11) Follow-Up Items for Next Month", c.followUpNextMonth)
        item("12) Next Month's Appointment Type", c.nextAppointmentType)
        if !c.nextAppointmentDate.isEmpty {
            lines.append("Next Month's Appointment Date: \(c.nextAppointmentDate)")
            lines.append("")
        }

        // ── Clinical Scales completed during this contact ────────────────────
        if !checkInScales.isEmpty {
            lines += [D, "CLINICAL SCALES ADMINISTERED THIS CONTACT", D, ""]
            for scale in checkInScales {
                let scaleName = ScaleType(rawValue: scale.scaleType)?.displayName ?? scale.scaleType
                lines.append("Scale: \(scaleName)   Date: \(scale.completedDate)")
                // Extract score based on scale type
                switch scale.scaleType {
                case "phq9":
                    let s = scale.scales.phq9
                    if scale.scales.phq9Completed {
                        lines.append("  Score: \(s.total)/27 — \(s.interpretation)")
                    }
                case "gad7":
                    let s = scale.scales.gad7
                    if scale.scales.gad7Completed {
                        lines.append("  Score: \(s.total)/21 — \(s.interpretation)")
                    }
                case "katz":
                    let s = scale.scales.katz
                    if scale.scales.katzCompleted {
                        lines.append("  Score: \(s.total)/6 — \(s.interpretation)")
                    }
                case "lawton":
                    let s = scale.scales.lawton
                    if scale.scales.lawtonCompleted {
                        lines.append("  Score: \(s.total)/8 — \(s.interpretation)")
                    }
                case "pam13":
                    let s = scale.scales.pam13
                    if scale.scales.pam13Completed {
                        lines.append("  Score: \(s.pamScore)/100 — Level \(s.activationLevel)")
                    }
                case "sdoh":
                    if scale.scales.sdohCompleted {
                        let needs = scale.scales.sdoh.identifiedNeeds
                        lines.append("  Identified needs: \(needs.isEmpty ? "None identified" : needs.joined(separator: ", "))")
                    }
                case "sf36":
                    let s = scale.scales.sf36
                    if scale.scales.sf36Completed {
                        lines.append("  PCS: \(s.pcs >= 0 ? "\(s.pcs)" : "—")   MCS: \(s.mcs >= 0 ? "\(s.mcs)" : "—")   (\(s.interpretation))")
                        lines.append("  PF:\(s.pf >= 0 ? "\(s.pf)" : "—") RP:\(s.rp >= 0 ? "\(s.rp)" : "—") RE:\(s.re >= 0 ? "\(s.re)" : "—") BP:\(s.bp >= 0 ? "\(s.bp)" : "—") GH:\(s.gh >= 0 ? "\(s.gh)" : "—") VT:\(s.vt >= 0 ? "\(s.vt)" : "—") SF:\(s.sf >= 0 ? "\(s.sf)" : "—") MH:\(s.mh >= 0 ? "\(s.mh)" : "—")")
                    }
                default:
                    break
                }
                if !scale.notes.isEmpty { lines.append("  Notes: \(scale.notes)") }
                lines.append("")
            }
        }

        lines += [D, "Document generated: \(Date())"]

        // ── Medication List ────────────────────────────────────────────────
        // (injected via participant param if available — see callers)

        return lines.joined(separator: "\n")
    }

    /// Append medication list to a check-in report string
    static func appendMedications(_ participant: Participant?, to report: inout String) {
        guard let p = participant else { return }
        let active = p.medications.filter { $0.isActive }
        guard !active.isEmpty else { return }
        let D = String(repeating: "─", count: 72)
        var lines = ["\n" + D, "CURRENT MEDICATION LIST", D, ""]
        let art   = active.filter { $0.isART }
        let other = active.filter { !$0.isART }
        if !art.isEmpty {
            lines.append("ANTIRETROVIRALS (ART):")
            for m in art {
                var line = "  • \(m.name)"
                if !m.dose.isEmpty      { line += " \(m.dose)" }
                if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                if !m.route.isEmpty     { line += " (\(m.route))" }
                lines.append(line)
            }
            lines.append("")
        }
        if !other.isEmpty {
            lines.append("OTHER MEDICATIONS:")
            for m in other {
                var line = "  • \(m.name)"
                if !m.dose.isEmpty      { line += " \(m.dose)" }
                if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                if !m.route.isEmpty     { line += " (\(m.route))" }
                if !m.indication.isEmpty { line += " [for: \(m.indication)]" }
                lines.append(line)
            }
        }
        report += lines.joined(separator: "\n")
    }
    // ─────────────────────────────────────────────────────────────────────────

    static func generateParticipantSummary(
        participant: Participant,
        assessments: [AssessmentRecord],
        checkIns: [MonthlyCheckIn],
        carePlans: [CarePlan],
        cfaV3Lookup: ((UUID) -> CFAAssessmentV3?)? = nil
    ) -> String {
        var lines = [String]()
        let W  = String(repeating: "═", count: 76)
        let D  = String(repeating: "─", count: 76)
        let d2 = String(repeating: "· ", count: 38)
        let now = DateFormatter.localizedString(from: Date(), dateStyle: .long, timeStyle: .short)

        func h1(_ t: String) { lines += ["", W, "  \(t)", W, ""] }
        func h2(_ t: String) { lines += ["", D, "  \(t)", D, ""] }
        func h3(_ t: String) { lines += ["", d2, "  \(t)", d2, ""] }
        func row(_ label: String, _ value: String) {
            guard !value.isEmpty else { return }
            let pad = String(repeating: " ", count: max(0, 28 - label.count))
            lines.append("  \(label):\(pad)\(value)")
        }
        func blank() { lines.append("") }

        // ── Cover ─────────────────────────────────────────────────────────
        h1("MEDI-CAL AIDS WAIVER PROGRAM")
        lines += ["  COMPREHENSIVE PARTICIPANT SUMMARY REPORT",
                  "  For Use by Licensed Nursing Professionals Only", "",
                  "  Generated:    \(now)",
                  "  Participant:  \(participant.displayName)",
                  "  Medi-Cal ID:  \(participant.mediCalID.isEmpty ? "—" : participant.mediCalID)",
                  "", W]

        // ── Participant Profile ────────────────────────────────────────────
        h1("SECTION 1: PARTICIPANT PROFILE")
        h2("Identity & Contact")
        row("Full Name",         participant.fullName)
        row("Preferred Name",    participant.preferredName)
        row("Date of Birth",     participant.dateOfBirth)
        row("Medi-Cal ID",       participant.mediCalID)
        row("Primary Phone",     participant.primaryPhone)
        row("Email",             participant.email)
        row("Living Situation",  participant.livingSituation)
        blank()

        h2("HIV Summary")
        row("HIV Dx Date",       participant.hivDxDate)
        row("Most Recent CD4",   participant.cd4)
        row("Viral Load",        participant.viralLoad)
        row("On ART",            participant.onART ? "Yes" : "No")
        if participant.onART {
            row("ART Regimen",   participant.artSummary)
        }
        row("Virally Suppressed",participant.virallySuppressed)
        blank()

        if participant.ihssProvider.isEmpty == false {
            h2("In-Home Supportive Services (IHSS)")
            row("Provider / Agency",  participant.ihssProvider)
            row("Hours Per Month",    participant.ihssHoursPerMonth)
            row("Provider Phone",     participant.ihssPhone)
            row("IHSS Start Date",    participant.ihssStartDate)
            blank()
        }

        h2("Functional Status (from Most Recent Scales)")
        if let katz = participant.lastKatzTotal {
            row("Katz ADL Score",         "\(katz)/6 — \(participant.lastKatzInterpretation)")
        } else {
            lines.append("  Katz ADL:  Not yet completed")
        }
        if let lawton = participant.lastLawtonTotal {
            row("Lawton IADL Score",      "\(lawton)/8 — \(participant.lastLawtonInterpretation)")
        } else {
            lines.append("  Lawton IADL:  Not yet completed")
        }
        if !participant.lastScalesDate.isEmpty {
            row("Last Scales Date",       participant.lastScalesDate)
        }
        blank()

        h2("Care Team")
        row("Primary RN Case Manager",   participant.primaryNurseName)
        row("HIV Specialist",            participant.hivSpecialistName)
        blank()

        // ── Medication List ────────────────────────────────────────────────
        let activeMeds = participant.medications.filter { $0.isActive }
        let discMeds   = participant.medications.filter { !$0.isActive }
        if !activeMeds.isEmpty {
            h2("CURRENT MEDICATION LIST (\(activeMeds.count) active)")
            let artMeds   = activeMeds.filter { $0.isART }
            let otherMeds = activeMeds.filter { !$0.isART }
            if !artMeds.isEmpty {
                lines.append("  ANTIRETROVIRALS (ART):")
                for m in artMeds {
                    var line = "    • \(m.name)"
                    if !m.dose.isEmpty      { line += " \(m.dose)" }
                    if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                    if !m.route.isEmpty     { line += " (\(m.route))" }
                    lines.append(line)
                }
                blank()
            }
            if !otherMeds.isEmpty {
                lines.append("  OTHER MEDICATIONS:")
                for m in otherMeds {
                    var line = "    • \(m.name)"
                    if !m.dose.isEmpty      { line += " \(m.dose)" }
                    if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                    if !m.route.isEmpty     { line += " (\(m.route))" }
                    if !m.indication.isEmpty { line += " [for: \(m.indication)]" }
                    if !m.prescriber.isEmpty { line += " (Rx: \(m.prescriber))" }
                    lines.append(line)
                }
            }
            if !discMeds.isEmpty {
                blank()
                lines.append("  DISCONTINUED (\(discMeds.count)):")
                for m in discMeds {
                    lines.append("    ⊘ \(m.name)\(m.discontinuedDate.isEmpty ? "" : " — D/C \(m.discontinuedDate)")")
                }
            }
            blank()
        }

        // ── Assessments ───────────────────────────────────────────────────
        h1("SECTION 2: NURSING ASSESSMENTS (\(assessments.count) total)")

        for (idx, a) in assessments.enumerated() {
            h2("Assessment \(idx + 1) of \(assessments.count): \(a.assessmentType)")
            row("Assessment Date",     a.assessDate)
            row("Assessing Nurse",     "\(a.nurseName)")
            row("Status",              a.status.rawValue)
            blank()

            // HIV info snapshot
            lines.append("  HIV STATUS AT TIME OF ASSESSMENT:")
            row("  CD4",              "\(a.hivInfo.cd4Count) (\(a.hivInfo.cd4Date))")
            row("  Viral Load",       "\(a.hivInfo.viralLoad) (\(a.hivInfo.viralLoadDate))")
            row("  On ART",           a.hivInfo.onART ? "Yes — \(a.hivInfo.artRegimen)" : "No")
            row("  Virally Suppressed", a.hivInfo.virallySuppressed)
            blank()

            // Functional status
            lines.append("  FUNCTIONAL STATUS:")
            row("  Mobility",         a.functionalStatus.mobilityStatus)
            if !a.functionalStatus.adlNeeds.isEmpty {
                row("  ADL Assistance",  a.functionalStatus.adlNeeds.joined(separator: ", "))
            }
            if !a.functionalStatus.iadlNeeds.isEmpty {
                row("  IADL Assistance", a.functionalStatus.iadlNeeds.joined(separator: ", "))
            }
            blank()

            // Clinical scales
            let sc = a.scales
            if sc.katzCompleted || sc.lawtonCompleted || sc.phq9Completed ||
               sc.gad7Completed || sc.pam13Completed || sc.sdohCompleted || sc.sf36Completed {
                lines.append("  CLINICAL SCALE RESULTS:")
                if sc.katzCompleted  { row("  Katz ADL",    "\(sc.katz.total)/6 — \(sc.katz.interpretation)") }
                if sc.lawtonCompleted{ row("  Lawton IADL", "\(sc.lawton.total)/8 — \(sc.lawton.interpretation)") }
                if sc.phq9Completed  {
                    var phq = "Score \(sc.phq9.total)/27 — \(sc.phq9.interpretation)"
                    if sc.phq9.suicideFlag { phq += " ⚠ Q9 POSITIVE" }
                    row("  PHQ-9",       phq)
                }
                if sc.gad7Completed  { row("  GAD-7",       "Score \(sc.gad7.total)/21 — \(sc.gad7.interpretation)") }
                if sc.pam13Completed { row("  PAM-13",      "Score \(sc.pam13.pamScore)/100 — Level \(sc.pam13.activationLevel): \(sc.pam13.levelDescription)") }
                if sc.sf36Completed  {
                    let sf = sc.sf36
                    let domainStr = "PF:\(sf.pf >= 0 ? "\(sf.pf)" : "—") RP:\(sf.rp >= 0 ? "\(sf.rp)" : "—") RE:\(sf.re >= 0 ? "\(sf.re)" : "—") BP:\(sf.bp >= 0 ? "\(sf.bp)" : "—") GH:\(sf.gh >= 0 ? "\(sf.gh)" : "—") VT:\(sf.vt >= 0 ? "\(sf.vt)" : "—") SF:\(sf.sf >= 0 ? "\(sf.sf)" : "—") MH:\(sf.mh >= 0 ? "\(sf.mh)" : "—")"
                    row("  SF-36 (RAND 36-Item)", "PCS:\(sf.pcs >= 0 ? "\(sf.pcs)" : "—") MCS:\(sf.mcs >= 0 ? "\(sf.mcs)" : "—") | \(sf.interpretation)")
                    row("  SF-36 Domains",  domainStr)
                }
                if sc.sdohCompleted  { row("  SDOH Needs",  sc.sdoh.identifiedNeeds.joined(separator: "; ")) }
                blank()
            }

            // CFA scores
            if let v3 = cfaV3Lookup?(a.id), !v3.domainResults.isEmpty {
                lines.append("  CFA DOMAIN SCORES (Wizard Edition):")
                let domainOrder = ["NUTRITION","HYGIENE","EXCRETION","ACTIVITY","TREATMENT"]
                var sub = 0
                for domID in domainOrder {
                    guard let dr = v3.domainResults.first(where: { $0.id == domID }) else { continue }
                    sub += dr.finalScore
                    row("  \(dr.displayName)", "\(dr.finalScore)/11 — \(dr.interpretation)\(dr.clinicianAgreed ? "" : " [Adjusted]")")
                    let narrative = dr.displayNarrative
                    if !narrative.isEmpty {
                        let first = narrative.components(separatedBy: "\n\n").first ?? ""
                        lines.append("     \(first.trimmingCharacters(in: .whitespaces))")
                    }
                }
                lines.append("  Nursing CFA Subtotal (Wizard):   \(sub)")
                if let ps = a.psychosocialScore { lines.append("  Psychosocial CFA Score:         \(ps)") }
                if let total = a.totalCFAScore  { lines.append("  TOTAL CFA SCORE:                \(total)") }
                blank()
            } else if !a.cfaDomains.isEmpty {
                lines.append("  CFA DOMAIN SCORES:")
                for d in a.cfaDomains.sorted(by: { $0.domainNumber < $1.domainNumber }) {
                    row("  \(d.domainNumber). \(d.domainName)", "\(d.score.rawValue) — \(d.score.label)")
                    if !d.clinicianNotes.isEmpty { lines.append("     NCM Notes: \(d.clinicianNotes)") }
                }
                lines.append("  Nursing CFA Subtotal (1–5):      \(a.nursingCFASubtotal)")
                if let ps = a.psychosocialScore { lines.append("  Psychosocial CFA Score:         \(ps)") }
                if let total = a.totalCFAScore  { lines.append("  TOTAL CFA SCORE:                \(total)") }
                blank()
            }

            // Medical history highlights (active diagnoses only)
            let activeDx = a.medicalHistory.systems.flatMap { sys in
                sys.diagnoses
                    .filter { $0.status == "Active" || $0.status == "Active & Historical" }
                    .map { "[\(sys.systemName)] \($0.name)\($0.comments.isEmpty ? "" : " — \($0.comments)")" }
            }
            if !activeDx.isEmpty {
                lines.append("  ACTIVE DIAGNOSES:")
                for dx in activeDx { lines.append("    • \(dx)") }
                blank()
            }

            if !a.overallSDOHSummary.isEmpty {
                lines.append("  OVERALL SDOH & MH SUMMARY:")
                for line in a.overallSDOHSummary.split(separator: "\n") {
                    lines.append("    \(line)")
                }
                blank()
            }

            lines.append(D)
        }

        if assessments.isEmpty {
            lines.append("  No assessments on record.")
            blank()
        }

        // ── Monthly Check-Ins ─────────────────────────────────────────────
        h1("SECTION 3: MONTHLY CHECK-INS (\(checkIns.count) total)")

        for (idx, c) in checkIns.enumerated() {
            h2("Check-In \(idx + 1) of \(checkIns.count): \(c.monthName.isEmpty ? c.contactDate : c.monthName)")
            row("Contact Date",           c.contactDate)
            row("Nurse Case Manager",     c.nurseName)
            blank()

            func ci(_ label: String, _ val: String) {
                if !val.isEmpty {
                    lines.append("  \(label):")
                    for line in val.split(separator: "\n") { lines.append("    \(line)") }
                    blank()
                }
            }

            ci("1) Medical/BH Updates",          c.treatmentPlanUpdates)
            ci("2) Upcoming Appointments",        c.upcomingAppointments)
            ci("3) Recent ED Visits / Hospital Admissions", c.recentAcuteCareEvents.isEmpty ? c.unplannedVisits : acuteCareExportText(c.recentAcuteCareEvents))
            ci("6a) Skipped Doses",               c.skippedDosesCount)
            ci("6b) Adherence Barriers",          c.adherenceBarriers)
            ci("6c) Self-Rated Adherence",        c.adherenceSelfRating)
            ci("7) Finance/Housing Changes",      c.financeHousingChanges)
            ci("8) Abuse/Neglect/Coercion",       c.abuseNeglect)
            let exp = participant.calFreshExpireDate.isEmpty ? c.calFreshExpireDate : participant.calFreshExpireDate
            let award = participant.calFreshAwardAmount.isEmpty ? c.calFreshAwardAmount : participant.calFreshAwardAmount
            let food = participant.supplementalFoodCardAmount.isEmpty ? c.supplementalFoodCardAmount : participant.supplementalFoodCardAmount
            let transport = participant.transportationSupport.isEmpty ? c.transportationSupport : participant.transportationSupport
            ci("Benefits Snapshot", """
CalFresh Expire Date: \(exp.isEmpty ? "[Not documented]" : exp)
CalFresh Award Amount: \(award.isEmpty ? "[Not documented]" : award)
Supplemental Food Card Amount: \(food.isEmpty ? "[Not documented]" : food)
Transportation Support: \(transport.isEmpty ? "[Not documented]" : transport)
""")
            ci("9) Vouchers Received",            c.vouchersReceived)
            ci("9a) Voucher Dispense Method",     c.voucherDispenseMethod)
            ci("9b) Nutrition Voucher",           c.nutritionVoucherNote)
            ci("9c) Transportation Voucher",      c.transportVoucherNote)

            // Goal progress — include per-problem notes if present
            if !c.problemProgressNotes.isEmpty {
                lines.append("  10) Progress Towards Goals:")
                if !c.goalProgress.isEmpty { lines.append("    \(c.goalProgress)") }
                for (pid, note) in c.problemProgressNotes where !note.isEmpty {
                    let deferred       = c.problemDeferred[pid] == true
                    let addressedAbove = c.problemAddressedAbove[pid] == true
                    var tag = ""
                    if deferred        { tag = " [DEFERRED]" }
                    if addressedAbove  { tag = " [ADDRESSED ABOVE]" }
                    let pLevel = ProblemPriorityLevel(rawValue: c.problemPriority[pid] ?? ProblemPriorityLevel.moderate.rawValue)?.label ?? "Moderate"
                    let progLevel = ProblemProgressLevel(rawValue: c.problemProgressScale[pid] ?? ProblemProgressLevel.limited.rawValue)?.label ?? "Limited Progress"
                    lines += ["    ▸\(tag) Priority: \(pLevel)  •  Progress: \(progLevel)", "    \(note)", ""]
                }
                blank()
            } else {
                ci("10) Goal Progress", c.goalProgress)
            }

            ci("11) Follow-Up Next Month",        c.followUpNextMonth)
            ci("12) Next Appointment Type",       c.nextAppointmentType)
            if !c.nextAppointmentDate.isEmpty { row("Next Appointment Date", c.nextAppointmentDate); blank() }

            lines.append(D)
        }

        if checkIns.isEmpty {
            lines.append("  No monthly check-ins on record.")
            blank()
        }

        // ── Care Plans ────────────────────────────────────────────────────
        h1("SECTION 4: COMPREHENSIVE SERVICE PLAN(S) (\(carePlans.count) total)")

        for (idx, cp) in carePlans.enumerated() {
            h2("Care Plan \(idx + 1) of \(carePlans.count)")
            row("Series #",         cp.seriesNumber)
            row("Plan Start Date",  cp.planStartDate)
            row("Plan End Date",    cp.planEndDate)
            row("RN Case Manager",  cp.rnCaseManager)
            row("SW Case Manager",  cp.swCaseManager)
            blank()
            lines.append("  LONG TERM GOALS:")
            lines.append("    • Remain at home in lieu of institutionalization")
            lines.append("    • Receive assistance accessing necessary resources")
            lines.append("    • Be knowledgeable re: illness, treatments, and reporting")
            blank()

            let active = cp.problems.filter { $0.status != .notApplicable }
            lines.append("  ACTIVE / ONGOING PROBLEMS (\(active.count)):")
            for prob in active {
                lines.append("")
                lines.append("  [\(prob.status.rawValue)] \(prob.title.uppercased())")
                if !prob.dateIdentified.isEmpty { lines.append("  Identified: \(prob.dateIdentified)") }
                if !prob.goals.isEmpty {
                    lines.append("  Goals:")
                    for g in prob.goals { lines.append("    • \(g)") }
                    if !prob.customGoal.isEmpty { lines.append("    • \(prob.customGoal)") }
                }
                if !prob.interventions.isEmpty {
                    lines.append("  Interventions:")
                    for i in prob.interventions {
                        var iLine = "    [\(i.evalCode == .none ? "—" : String(i.evalCode.rawValue.prefix(1)))] \(i.text)"
                        if !i.startDate.isEmpty { iLine += "  (Start: \(i.startDate))" }
                        if !i.notes.isEmpty     { iLine += "  — \(i.notes)" }
                        lines.append(iLine)
                    }
                }
                if !prob.comments.isEmpty { lines.append("  Comments: \(prob.comments)") }
            }
            blank()
            if cp.planDiscussed {
                lines.append("  Plan discussed with participant: Yes — \(cp.discussedDate)")
            }
            if !cp.additionalNotes.isEmpty {
                lines.append("  Additional Notes: \(cp.additionalNotes)")
            }
            lines.append(D)
        }

        if carePlans.isEmpty {
            lines.append("  No care plans on record.")
            blank()
        }

        // ── Footer ────────────────────────────────────────────────────────
        lines += ["", W,
                  "  END OF PARTICIPANT SUMMARY REPORT",
                  "  Document generated: \(now)",
                  "  MCWP Nursing Documentation Tool",
                  "  For use by licensed nursing professionals only.",
                  W]

        return lines.joined(separator: "\n")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Full Participant Summary Export View
// ─────────────────────────────────────────────────────────────────────────────

struct FullSummaryExportView: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @State private var exportText = ""
    @State private var isGenerating = true
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isGenerating {
                    VStack(spacing: 16) {
                        ProgressView()
                        Text("Generating summary report...")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    TextEditor(text: $exportText)
                        .font(.system(.body, design: .monospaced))
                        .padding(8)
                }

                Divider()

                HStack(spacing: 12) {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(exportText, forType: .string)
                    } label: {
                        Label("Copy to Clipboard", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .disabled(isGenerating)

                    Button {
                        saveFile()
                    } label: {
                        Label("Save as Text File", systemImage: "arrow.down.doc")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isGenerating)

                    Spacer()

                    Button("Done") { dismiss() }
                }
                .padding()
            }
            .navigationTitle("Participant Summary Report")
        }
        .frame(minWidth: 800, minHeight: 640)
        .onAppear { generate() }
    }

    func generate() {
        isGenerating = true
        guard let p = store.participant(for: participantID) else {
            exportText = "Participant not found."
            isGenerating = false
            return
        }
        let assessments = store.assessments(for: p)
        let checkIns    = store.checkIns(for: p)
        let carePlans   = store.carePlans(for: p)

        DispatchQueue.global(qos: .userInitiated).async {
            let text = ReportGenerator.generateParticipantSummary(
                participant: p,
                assessments: assessments,
                checkIns: checkIns,
                carePlans: carePlans,
                cfaV3Lookup: { id in store.cfaV3(for: id) }
            )
            DispatchQueue.main.async {
                exportText  = text
                isGenerating = false
            }
        }
    }

    func saveFile() {
        guard let p = store.participant(for: participantID) else { return }
        let panel = NSSavePanel()
        let safeName = p.fullName.replacingOccurrences(of: " ", with: "_")
        let dateStr  = DateFormatter().apply { $0.dateFormat = "yyyyMMdd" }.string(from: Date())
        panel.nameFieldStringValue = "Summary_\(safeName)_\(dateStr).txt"
        panel.allowedContentTypes = [.plainText]
        let dir = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)
            .first?.appendingPathComponent("MCWP_Notes", isDirectory: true)
        if let dir = dir {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            panel.directoryURL = dir
        }
        if panel.runModal() == .OK, let url = panel.url {
            try? exportText.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

// DateFormatter convenience extension used by FullSummaryExportView
extension DateFormatter {
    func apply(_ configure: (DateFormatter) -> Void) -> DateFormatter {
        configure(self)
        return self
    }
}

// Shared UI components (SectionHeader, FormCard, FormField, CheckboxGrid,
// ScaleHeader, StatusBadge, ChecklistRow) are defined in AssessmentViews.swift.

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Body System Data
// ─────────────────────────────────────────────────────────────────────────────

struct BodySystemData {
    struct System {
        let name: String
        let diagnoses: [String]
        let procedures: [String]
    }

    static let allSystems: [System] = [
        System(name: "CARDIOVASCULAR",
               diagnoses: ["Hypertension (HTN)","Coronary Artery Disease (CAD)","Myocardial Infarction (MI)","Congestive Heart Failure (CHF)","Atrial Fibrillation","Atrial Flutter","Ventricular Tachycardia","Heart Valve Disease","Cardiomyopathy","Peripheral Artery Disease (PAD)","Deep Vein Thrombosis (DVT)","Pulmonary Embolism (PE)","Hyperlipidemia/Dyslipidemia","Aortic Aneurysm","Pericarditis","Endocarditis","Congenital Heart Defect"],
               procedures: ["Coronary Artery Bypass Graft (CABG)","Cardiac Catheterization/Angioplasty","Stent Placement","Pacemaker Insertion","ICD Implant","Heart Valve Repair/Replacement","Ablation Procedure","Aortic Aneurysm Repair","AV Fistula Creation"]),
        System(name: "RESPIRATORY",
               diagnoses: ["Asthma","COPD/Emphysema","Chronic Bronchitis","Pneumonia (Recurrent)","Tuberculosis (TB)","Pneumocystis Pneumonia (PCP)","Pulmonary Fibrosis","Pulmonary Hypertension","Sleep Apnea","Lung Cancer","Pleural Effusion","Bronchiectasis","Allergic Rhinitis","Chronic Sinusitis"],
               procedures: ["Lobectomy","Pneumonectomy","Lung Biopsy","Thoracentesis","Chest Tube Placement","Tracheostomy","Bronchoscopy with Biopsy","Pleurodesis","Sinus Surgery/FESS"]),
        System(name: "GASTROINTESTINAL",
               diagnoses: ["GERD/Acid Reflux","Peptic Ulcer Disease","Gastritis","Irritable Bowel Syndrome (IBS)","Crohn's Disease","Ulcerative Colitis","Diverticulitis/Diverticulosis","Celiac Disease","Hepatitis A","Hepatitis B","Hepatitis C","Cirrhosis","Fatty Liver Disease (NAFLD)","Pancreatitis","Gallstones/Cholecystitis","GI Bleeding","Esophageal Varices"],
               procedures: ["Cholecystectomy","Appendectomy","Hernia Repair","Colonoscopy with Polypectomy","EGD/Upper Endoscopy","Bowel Resection","Colostomy/Ileostomy","Liver Biopsy","TIPS Procedure","Liver Transplant"]),
        System(name: "NEUROLOGICAL",
               diagnoses: ["Stroke/CVA","Transient Ischemic Attack (TIA)","Seizure Disorder/Epilepsy","Migraine Headaches","Peripheral Neuropathy","HIV-Associated Neurocognitive Disorder","Dementia/Alzheimer's","Parkinson's Disease","Multiple Sclerosis","Meningitis (History)","Brain Tumor","Traumatic Brain Injury","Chronic Pain Syndrome","Neuropathic Pain"],
               procedures: ["Craniotomy","VP Shunt Placement","Deep Brain Stimulation (DBS)","Carotid Endarterectomy","Brain Biopsy","Aneurysm Clipping/Coiling","Spinal Cord Stimulator Implant","Lumbar Puncture","Carpal Tunnel Release"]),
        System(name: "ENDOCRINE/METABOLIC",
               diagnoses: ["Diabetes Mellitus Type 1","Diabetes Mellitus Type 2","Prediabetes","Hyperthyroidism","Hypothyroidism","Thyroid Nodules","Thyroid Cancer","Adrenal Insufficiency","Cushing's Syndrome","Metabolic Syndrome","Obesity (BMI ≥30)","Hypoglycemia","Osteoporosis","Vitamin D Deficiency","Hypogonadism","Lipodystrophy"],
               procedures: ["Thyroidectomy","Parathyroidectomy","Adrenalectomy","Bariatric Surgery (Gastric Bypass)","Bariatric Surgery (Sleeve Gastrectomy)","Insulin Pump Placement","Continuous Glucose Monitor","Pancreas Transplant"]),
        System(name: "RENAL/UROLOGICAL",
               diagnoses: ["Chronic Kidney Disease (CKD)","Acute Kidney Injury (History)","End-Stage Renal Disease (ESRD)","Dialysis (Hemo or Peritoneal)","Kidney Transplant Recipient","Nephrolithiasis (Kidney Stones)","Urinary Tract Infections (Recurrent)","Pyelonephritis","Benign Prostatic Hyperplasia (BPH)","Prostate Cancer","Bladder Cancer","Urinary Incontinence","Neurogenic Bladder","HIV-Associated Nephropathy"],
               procedures: ["Kidney Transplant","Nephrectomy","AV Fistula/Graft Creation","Dialysis Catheter Placement","Lithotripsy (ESWL)","TURP (Prostate Resection)","Prostatectomy","Cystectomy","Bladder Sling Procedure"]),
        System(name: "MUSCULOSKELETAL",
               diagnoses: ["Osteoarthritis","Rheumatoid Arthritis","Psoriatic Arthritis","Gout","Fibromyalgia","Osteoporosis","Osteopenia","Degenerative Disc Disease","Herniated Disc","Spinal Stenosis","Scoliosis","Chronic Low Back Pain","Chronic Neck Pain","Tendinitis/Bursitis","Fracture History","Lupus (SLE)","Avascular Necrosis"],
               procedures: ["Total Hip Replacement","Total Knee Replacement","Shoulder Replacement","Spinal Fusion","Laminectomy","Discectomy","Rotator Cuff Repair","ACL/Meniscus Repair","Fracture Repair (ORIF)","Joint Arthroscopy"]),
        System(name: "HEMATOLOGIC/ONCOLOGIC",
               diagnoses: ["Anemia (Iron Deficiency)","Anemia (Chronic Disease)","Anemia (B12/Folate Deficiency)","Thrombocytopenia","Neutropenia","Leukopenia","HIV-Related Lymphoma","Kaposi's Sarcoma","Non-Hodgkin Lymphoma","Hodgkin Lymphoma","Leukemia","Multiple Myeloma","Breast Cancer","Cervical Cancer","Anal Cancer","Melanoma/Skin Cancer","Other Malignancy"],
               procedures: ["Bone Marrow Biopsy","Stem Cell Transplant","Splenectomy","Lymph Node Biopsy/Dissection","Port-a-Cath Placement","Mastectomy","Lumpectomy","Tumor Resection","MOHS Surgery"]),
        System(name: "INFECTIOUS DISEASE",
               diagnoses: ["HIV/AIDS (Primary Diagnosis)","Opportunistic Infections (General)","Cytomegalovirus (CMV)","Toxoplasmosis","Cryptococcosis","Mycobacterium Avium Complex (MAC)","Histoplasmosis","Candidiasis (Systemic/Esophageal)","Herpes Simplex (HSV)","Herpes Zoster (Shingles)","Human Papillomavirus (HPV)","Syphilis","Gonorrhea/Chlamydia (History)","Hepatitis Co-infection","MRSA Infection","C. difficile Infection"],
               procedures: ["I&D (Abscess)","Debridement","PICC Line Placement","Central Line Placement","Wound VAC Placement","Amputation (Infection-Related)"]),
        System(name: "PSYCHIATRIC/MENTAL HEALTH",
               diagnoses: ["Major Depressive Disorder","Persistent Depressive Disorder","Generalized Anxiety Disorder","Panic Disorder","Social Anxiety Disorder","Post-Traumatic Stress Disorder (PTSD)","Bipolar Disorder","Schizophrenia","Schizoaffective Disorder","OCD","ADD/ADHD","Eating Disorder","Substance Use Disorder","Alcohol Use Disorder","Opioid Use Disorder","Insomnia/Sleep Disorder","Personality Disorder"],
               procedures: ["ECT (Electroconvulsive Therapy)","TMS (Transcranial Magnetic Stimulation)","Vagus Nerve Stimulator Implant","Psychiatric Hospitalization","Detox/Inpatient Rehab"]),
        System(name: "DERMATOLOGIC",
               diagnoses: ["Psoriasis","Eczema/Dermatitis","Seborrheic Dermatitis","Rosacea","Skin Infections (Recurrent)","Cellulitis (History)","Fungal Skin Infections","Herpes Simplex (Cutaneous)","Herpes Zoster (Cutaneous)","Molluscum Contagiosum","Kaposi's Sarcoma (Cutaneous)","Drug Eruption/Rash","Stevens-Johnson Syndrome (History)","Chronic Wound/Ulcer","Lipodystrophy"],
               procedures: ["Skin Biopsy","Excision of Lesion","MOHS Micrographic Surgery","Skin Graft","Cryotherapy","I&D of Skin Abscess","Debridement","Wound VAC Therapy"]),
        System(name: "OPHTHALMOLOGIC",
               diagnoses: ["CMV Retinitis","Cataracts","Glaucoma","Macular Degeneration","Diabetic Retinopathy","Uveitis","Dry Eye Syndrome","Optic Neuritis","Retinal Detachment","Visual Impairment/Low Vision","Legal Blindness","HIV Retinopathy","Toxoplasma Chorioretinitis"],
               procedures: ["Cataract Surgery (IOL)","LASIK/Refractive Surgery","Glaucoma Surgery","Vitrectomy","Retinal Detachment Repair","Intravitreal Injection","Corneal Transplant"]),
        System(name: "ENT",
               diagnoses: ["Hearing Loss","Tinnitus","Vertigo/Vestibular Disorder","Chronic Otitis Media","Chronic Sinusitis","Allergic Rhinitis","Nasal Polyps","Deviated Septum","Oral Candidiasis (Thrush)","Oral Hairy Leukoplakia","Periodontal Disease","Dysphagia","Head/Neck Cancer"],
               procedures: ["Tonsillectomy/Adenoidectomy","Myringotomy (Ear Tubes)","Cochlear Implant","Sinus Surgery (FESS)","Septoplasty","Laryngoscopy","Neck Dissection","Dental Extraction (Multiple)"]),
        System(name: "GYNECOLOGIC",
               diagnoses: ["Cervical Dysplasia/CIN","Cervical Cancer","Abnormal Pap Smear History","HPV (High-Risk)","Endometriosis","Uterine Fibroids","Ovarian Cysts","Ovarian Cancer","Pelvic Inflammatory Disease (PID)","Menstrual Irregularities","Menopause/Perimenopause","PCOS","Breast Disease (Benign)","Vulvovaginal Candidiasis (Recurrent)"],
               procedures: ["Hysterectomy","Oophorectomy","Tubal Ligation","LEEP/Cone Biopsy","Colposcopy with Biopsy","D&C","Myomectomy","Ovarian Cystectomy","Laparoscopy","Cesarean Section","Mastectomy","Breast Biopsy"]),
    ]
}


struct MonthlyContactTasksCard: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @State private var draftTask: ParticipantTask? = nil

    var outstanding: [ParticipantTask] { store.outstandingTasks(for: participantID) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Outstanding Tasks / Action Items", systemImage: "checklist")
                    .font(.headline)
                Spacer()
                Button {
                    draftTask = store.addTask(for: participantID, assignedTo: .staff)
                } label: {
                    Label("Add Task", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            if outstanding.isEmpty {
                Text("No outstanding tasks. Completed tasks remain available from the participant landing page.")
                    .foregroundColor(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.sectionFill)
                    .cornerRadius(10)
            } else {
                ForEach(outstanding) { task in
                    ParticipantTaskRow(task: task)
                }
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(12)
        .sheet(item: $draftTask) { task in
            ParticipantTaskEditorSheet(participantID: participantID, taskID: task.id)
                .environmentObject(store)
        }
    }
}
