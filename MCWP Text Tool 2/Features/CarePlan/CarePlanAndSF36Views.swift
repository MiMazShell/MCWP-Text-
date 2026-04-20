import SwiftUI
import Charts
import UniformTypeIdentifiers

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – SF-36 Scale View (RAND 36-Item Full Instrument)
// ─────────────────────────────────────────────────────────────────────────────

private let pfOptions   = ["Yes, limited a lot", "Yes, limited a little", "No, not limited at all"]
private let ynOptions   = ["Yes", "No"]
private let extentOpts  = ["Not at all","Slightly","Moderately","Quite a bit","Extremely"]
private let painSevOpts = ["None","Very mild","Mild","Moderate","Severe","Very severe"]
private let painIntOpts = ["Not at all","A little bit","Moderately","Quite a bit","Extremely"]
private let timeOpts6   = ["All of the time","Most of the time","A good bit of the time",
                            "Some of the time","A little of the time","None of the time"]
private let sfTimeOpts  = ["All of the time","Most of the time","Some of the time",
                            "A little of the time","None of the time"]
private let tfOptions   = ["Definitely true","Mostly true","Don't know","Mostly false","Definitely false"]
private let ghQ1Opts    = ["Excellent","Very good","Good","Fair","Poor"]
private let hcOpts      = ["Much better now than one year ago","Somewhat better now than one year ago",
                            "About the same","Somewhat worse now than one year ago",
                            "Much worse now than one year ago"]

struct SF36ScaleView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    func bind(_ kp: WritableKeyPath<SF36Result, String>, assessment: AssessmentRecord) -> Binding<String> {
        Binding(
            get: { assessment.scales.sf36[keyPath: kp] },
            set: { v in
                var a = assessment
                a.scales.sf36[keyPath: kp] = v
                a.scales.sf36Completed = a.scales.sf36.answeredCount >= 20
                DispatchQueue.main.async { store.update(a) }
            }
        )
    }

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            let sf = assessment.scales.sf36
            VStack(alignment: .leading, spacing: 20) {

                // Admin header
                FormCard {
                    HStack(spacing: 12) {
                        FormField("Administered By") {
                            TextField("Name", text: bind(\.assessedBy, assessment: assessment))
                                .textFieldStyle(.roundedBorder)
                        }
                        FormField("Date") {
                            DatePickerField("", text: bind(\.assessDate, assessment: assessment))
                        }
                        FormField("Assessment Type") {
                            Picker("", selection: bind(\.assessType, assessment: assessment)) {
                                ForEach(["Initial","Follow-up","Annual","PRN"], id: \.self) { Text($0) }
                            }
                        }
                    }
                }

                // Score summary
                SF36ScoreSummary(sf36: sf)

                // ── Q1–Q2 ─────────────────────────────────────────────────
                SF36SectionHeader(title: "1. General Health")
                SF36QuestionRow(number: 1, question: "In general, would you say your health is:",
                    options: ghQ1Opts, selection: bind(\.q1, assessment: assessment))
                SF36SectionHeader(title: "Health Change")
                SF36QuestionRow(number: 2, question: "Compared to one year ago, how would you rate your health in general now?",
                    options: hcOpts, selection: bind(\.q2, assessment: assessment))

                // ── Q3–Q12 Physical Functioning ───────────────────────────
                SF36SectionHeader(title: "2. Physical Functioning — Does your health now limit you in these activities?")
                Text("Yes, limited a lot  /  Yes, limited a little  /  No, not limited at all")
                    .font(.caption).foregroundColor(.secondary)

                ForEach([
                    (3,  \.q3,  "Vigorous activities (running, lifting heavy objects, strenuous sports)"),
                    (4,  \.q4,  "Moderate activities (moving a table, pushing a vacuum, bowling, golf)"),
                    (5,  \.q5,  "Lifting or carrying groceries"),
                    (6,  \.q6,  "Climbing several flights of stairs"),
                    (7,  \.q7,  "Climbing one flight of stairs"),
                    (8,  \.q8,  "Bending, kneeling, or stooping"),
                    (9,  \.q9,  "Walking more than a mile"),
                    (10, \.q10, "Walking several blocks"),
                    (11, \.q11, "Walking one block"),
                    (12, \.q12, "Bathing or dressing yourself"),
                ] as [(Int, WritableKeyPath<SF36Result, String>, String)], id: \.0) { num, kp, q in
                    SF36QuestionRow(number: num, question: q, options: pfOptions,
                        selection: bind(kp, assessment: assessment))
                }

                // ── Q13–Q16 Role-Physical ─────────────────────────────────
                SF36SectionHeader(title: "3. Role Limitations — Physical Health")
                Text("During the past 4 weeks, have you had any of the following problems with your work or other regular daily activities as a result of your PHYSICAL HEALTH?")
                    .font(.caption).foregroundColor(.secondary)

                ForEach([
                    (13, \.q13, "Cut down the amount of time you spent on work or other activities"),
                    (14, \.q14, "Accomplished less than you would like"),
                    (15, \.q15, "Were limited in the kind of work or other activities"),
                    (16, \.q16, "Had difficulty performing the work or other activities (took extra effort)"),
                ] as [(Int, WritableKeyPath<SF36Result, String>, String)], id: \.0) { num, kp, q in
                    SF36QuestionRow(number: num, question: q, options: ynOptions,
                        selection: bind(kp, assessment: assessment))
                }

                // ── Q17–Q19 Role-Emotional ────────────────────────────────
                SF36SectionHeader(title: "4. Role Limitations — Emotional Problems")
                Text("During the past 4 weeks, have you had any of the following problems with your work or other regular daily activities as a result of any EMOTIONAL PROBLEMS (such as feeling depressed or anxious)?")
                    .font(.caption).foregroundColor(.secondary)

                ForEach([
                    (17, \.q17, "Cut down the amount of time you spent on work or other activities"),
                    (18, \.q18, "Accomplished less than you would like"),
                    (19, \.q19, "Didn't do work or other activities as carefully as usual"),
                ] as [(Int, WritableKeyPath<SF36Result, String>, String)], id: \.0) { num, kp, q in
                    SF36QuestionRow(number: num, question: q, options: ynOptions,
                        selection: bind(kp, assessment: assessment))
                }

                // ── Q20 Social Functioning ────────────────────────────────
                SF36SectionHeader(title: "5. Social Functioning")
                SF36QuestionRow(number: 20,
                    question: "During the past 4 weeks, to what extent has your physical health or emotional problems interfered with your normal social activities with family, friends, neighbors, or groups?",
                    options: extentOpts, selection: bind(\.q20, assessment: assessment))

                // ── Q21–Q22 Bodily Pain ───────────────────────────────────
                SF36SectionHeader(title: "6. Bodily Pain")
                SF36QuestionRow(number: 21,
                    question: "How much bodily pain have you had during the past 4 weeks?",
                    options: painSevOpts, selection: bind(\.q21, assessment: assessment))
                SF36QuestionRow(number: 22,
                    question: "During the past 4 weeks, how much did pain interfere with your normal work (including both work outside the home and housework)?",
                    options: painIntOpts, selection: bind(\.q22, assessment: assessment))

                // ── Q23–Q31 Vitality + Mental Health ─────────────────────
                SF36SectionHeader(title: "7. Energy / Feelings — How much of the time during the past 4 weeks...")
                Text("All of the time  /  Most of the time  /  A good bit of the time  /  Some of the time  /  A little of the time  /  None of the time")
                    .font(.caption).foregroundColor(.secondary)

                ForEach([
                    (23, \.q23, "Did you feel full of pep?"),
                    (24, \.q24, "Have you been a very nervous person?"),
                    (25, \.q25, "Have you felt so down in the dumps that nothing could cheer you up?"),
                    (26, \.q26, "Have you felt calm and peaceful?"),
                    (27, \.q27, "Did you have a lot of energy?"),
                    (28, \.q28, "Have you felt downhearted and blue?"),
                    (29, \.q29, "Did you feel worn out?"),
                    (30, \.q30, "Have you been a happy person?"),
                    (31, \.q31, "Did you feel tired?"),
                ] as [(Int, WritableKeyPath<SF36Result, String>, String)], id: \.0) { num, kp, q in
                    SF36QuestionRow(number: num, question: q, options: timeOpts6,
                        selection: bind(kp, assessment: assessment))
                }

                // ── Q32 Social Functioning (time) ─────────────────────────
                SF36QuestionRow(number: 32,
                    question: "During the past 4 weeks, how much of the time has your physical health or emotional problems interfered with your social activities (like visiting with friends, relatives, etc.)?",
                    options: sfTimeOpts, selection: bind(\.q32, assessment: assessment))

                // ── Q33–Q36 General Health Perceptions ───────────────────
                SF36SectionHeader(title: "8. General Health — How TRUE or FALSE is each statement for you?")
                Text("Definitely true  /  Mostly true  /  Don't know  /  Mostly false  /  Definitely false")
                    .font(.caption).foregroundColor(.secondary)

                ForEach([
                    (33, \.q33, "I seem to get sick a little easier than other people"),
                    (34, \.q34, "I am as healthy as anybody I know"),
                    (35, \.q35, "I expect my health to get worse"),
                    (36, \.q36, "My health is excellent"),
                ] as [(Int, WritableKeyPath<SF36Result, String>, String)], id: \.0) { num, kp, q in
                    SF36QuestionRow(number: num, question: q, options: tfOptions,
                        selection: bind(kp, assessment: assessment))
                }

                // Clinical notes
                FormCard {
                    FormField("Clinical Notes") {
                        PolishableTextEditor(text: bind(\.clinicalNotes, assessment: assessment),
                            height: 100, placeholder: "Clinical observations or follow-up notes...")
                    }
                }

                // Progress
                FormCard {
                    HStack {
                        Text("\(sf.answeredCount) / 36 questions answered")
                            .font(.callout).foregroundColor(.secondary)
                        Spacer()
                        if sf.isComplete {
                            Label("Complete", systemImage: "checkmark.circle.fill").foregroundColor(.green)
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

// ── Domain Score Summary ──────────────────────────────────────────────────────

struct SF36ScoreSummary: View {
    let sf36: SF36Result

    var domains: [(String, Int, Color)] {[
        ("PF", sf36.pf, .blue),
        ("RP", sf36.rp, .cyan),
        ("RE", sf36.re, .teal),
        ("BP", sf36.bp, .orange),
        ("GH", sf36.gh, .green),
        ("VT", sf36.vt, .yellow),
        ("SF", sf36.sf, .pink),
        ("MH", sf36.mh, .purple),
    ]}

    var domainFull: [(String, Int, Color)] {[
        ("Physical Functioning",    sf36.pf, .blue),
        ("Role — Physical",         sf36.rp, .cyan),
        ("Role — Emotional",        sf36.re, .teal),
        ("Bodily Pain",             sf36.bp, .orange),
        ("General Health",          sf36.gh, .green),
        ("Vitality",                sf36.vt, .yellow),
        ("Social Functioning",      sf36.sf, .pink),
        ("Mental Health",           sf36.mh, .purple),
    ]}

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("RAND SF-36 Score Summary").font(.headline)
                    Text("\(sf36.answeredCount)/36 answered  •  \(sf36.interpretation)")
                        .font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("PCS: \(sf36.pcs >= 0 ? "\(sf36.pcs)" : "—")")
                        .font(.callout.bold()).foregroundColor(.blue)
                    Text("MCS: \(sf36.mcs >= 0 ? "\(sf36.mcs)" : "—")")
                        .font(.callout.bold()).foregroundColor(.purple)
                }
            }

            // 8-domain bars
            VStack(spacing: 5) {
                ForEach(domainFull.filter { $0.1 >= 0 }, id: \.0) { name, score, color in
                    HStack(spacing: 8) {
                        Text(name).font(.caption2).foregroundColor(.secondary)
                            .frame(width: 130, alignment: .trailing)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3).fill(Color.adaptiveSeparator).frame(height: 10)
                                RoundedRectangle(cornerRadius: 3).fill(color)
                                    .frame(width: geo.size.width * CGFloat(score)/100, height: 10)
                            }
                        }
                        .frame(height: 10)
                        Text("\(score)").font(.caption2.monospacedDigit())
                            .foregroundColor(color).frame(width: 28, alignment: .trailing)
                    }
                }
            }
            .padding(12)
            .background(Color.cardBackground).cornerRadius(10)
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 1)
    }
}

// ── Section Header & Question Row ─────────────────────────────────────────────

struct SF36SectionHeader: View {
    let title: String
    var body: some View {
        Text(title).font(.headline).foregroundColor(.adaptivePrimary).padding(.top, 4)
    }
}

struct SF36QuestionRow: View {
    let number: Int
    let question: String
    let options: [String]
    @Binding var selection: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Q\(number). \(question)")
                .font(.callout).foregroundColor(.adaptivePrimary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(options, id: \.self) { opt in
                        Button { selection = opt } label: {
                            Text(opt).font(.callout)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(selection == opt ? Color.accentColor : Color.inputBackground)
                                .foregroundColor(selection == opt ? .white : .adaptivePrimary)
                                .cornerRadius(18)
                                .overlay(RoundedRectangle(cornerRadius: 18)
                                    .stroke(selection == opt ? Color.accentColor : Color.adaptiveSeparator, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(12)
        .background(Color.cardBackground)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(selection.isEmpty ? Color.adaptiveSeparator : Color.accentColor.opacity(0.3), lineWidth: 1))
    }
}

// Legacy aliases
typealias SF36Section    = SF36SectionHeader
typealias SF36SegmentedQ = SF36QuestionRow
typealias SF36PickerQ    = SF36QuestionRow
typealias SF36YesNoQ     = SF36QuestionRow
typealias SF36Header     = SF36ScoreSummary

struct CarePlanView: View {
    @EnvironmentObject var store: AppStore
    let carePlanID: UUID

    @State private var searchText        = ""
    @State private var showOnlyActive    = false
    @State private var showExport        = false
    @State private var showWizard        = false
    @State private var expandedProblemID: UUID? = nil

    var carePlan: CarePlan? { store.carePlans.first { $0.id == carePlanID } }

    var filteredProblems: [CarePlanProblem] {
        guard let cp = carePlan else { return [] }
        return cp.problems.filter { problem in
            let matchesSearch = searchText.isEmpty ||
                problem.title.localizedCaseInsensitiveContains(searchText)
            let matchesFilter = !showOnlyActive || problem.isActive
            return matchesSearch && matchesFilter
        }
    }

    var body: some View {
        if let cp = carePlan {
            var a = cp
            VStack(spacing: 0) {
                // ── Top bar ───────────────────────────────────────────────
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Comprehensive Service Plan")
                            .font(.title2).bold()
                        Text("\(cp.planStartDate)  •  RN: \(cp.rnCaseManager.isEmpty ? "—" : cp.rnCaseManager)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Label("\(cp.activeProblems.count) active", systemImage: "exclamationmark.circle.fill")
                        .font(.caption).bold()
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(cp.activeProblems.isEmpty ? Color.gray.opacity(0.1) : Color.orange.opacity(0.12))
                        .foregroundColor(cp.activeProblems.isEmpty ? .secondary : .orange)
                        .cornerRadius(8)
                    Button { showWizard = true } label: {
                        Label("Wizard", systemImage: "wand.and.stars")
                    }.buttonStyle(.borderedProminent)
                    Button { showExport = true } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }.buttonStyle(.bordered)
                }
                .padding(.horizontal, 24).padding(.vertical, 14)
                .background(Color(.windowBackgroundColor))

                Divider()

                // ── Plan header fields ────────────────────────────────────
                HStack(spacing: 12) {
                    FormField("Plan Start Date") {
                        DatePickerField("", text: Binding(
                            get: { cp.planStartDate },
                            set: { a.planStartDate = $0; store.update(a) }
                        ))
                    }
                    FormField("Plan End Date") {
                        DatePickerField("", text: Binding(
                            get: { cp.planEndDate },
                            set: { a.planEndDate = $0; store.update(a) }
                        ))
                    }
                    FormField("RN Case Manager") {
                        TextField("RN Name", text: Binding(
                            get: { cp.rnCaseManager },
                            set: { a.rnCaseManager = $0; store.update(a) }
                        )).textFieldStyle(.roundedBorder)
                    }
                    FormField("SW Case Manager") {
                        TextField("SW Name", text: Binding(
                            get: { cp.swCaseManager },
                            set: { a.swCaseManager = $0; store.update(a) }
                        )).textFieldStyle(.roundedBorder)
                    }
                }
                .padding(.horizontal, 24).padding(.vertical, 10)
                .background(Color(.windowBackgroundColor).opacity(0.7))

                Divider()

                // ── Search + filter toolbar ───────────────────────────────
                HStack(spacing: 12) {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("Search problems...", text: $searchText)
                            .textFieldStyle(.plain)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(8)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(8)

                    Toggle("Active Only", isOn: $showOnlyActive)
                        .toggleStyle(.checkbox)
                        .font(.callout)

                    Text("\(filteredProblems.count) problems")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 24).padding(.vertical, 10)
                .background(Color(.windowBackgroundColor).opacity(0.5))

                Divider()

                // ── Problem list ──────────────────────────────────────────
                ScrollView {
                    LazyVStack(spacing: 8, pinnedViews: []) {
                        ForEach(filteredProblems) { problem in
                            if let idx = cp.problems.firstIndex(where: { $0.id == problem.id }) {
                                CarePlanProblemCard(
                                    problem: Binding(
                                        get: { cp.problems[idx] },
                                        set: { a.problems[idx] = $0; store.update(a) }
                                    ),
                                    participantID: cp.participantID,
                                    isExpanded: expandedProblemID == problem.id,
                                    onToggle: {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            expandedProblemID = expandedProblemID == problem.id ? nil : problem.id
                                        }
                                    }
                                )
                            }
                        }

                        // ── Add custom problem button ──────────────────────
                        Button {
                            var newProblem = CarePlanProblem()
                            newProblem.title = "New Problem"
                            newProblem.isCustom = true
                            newProblem.status = .active
                            // Add a default intervention row
                            newProblem.interventions.append(CarePlanIntervention(isCustom: true))
                            a.problems.append(newProblem)
                            store.update(a)
                            expandedProblemID = newProblem.id
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.circle.fill").foregroundColor(.accentColor)
                                Text("Add Custom Problem")
                                    .font(.callout).bold().foregroundColor(.accentColor)
                                Spacer()
                                Text("Add a problem not in the standard list →")
                                    .font(.caption2).foregroundColor(.secondary)
                            }
                            .padding(14)
                            .background(Color.accentColor.opacity(0.06))
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor.opacity(0.2), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)

                        // Plan notes (no signatures)
                        CarePlanNotesSection(carePlan: cp, onUpdate: { store.update($0) })
                            .padding(.top, 8)
                    }
                    .padding(16)
                }
                .background(Color(.underPageBackgroundColor))
            }
            .sheet(isPresented: $showExport) {
                CarePlanExportView(carePlan: cp)
            }
            .sheet(isPresented: $showWizard) {
                CarePlanWizardView(carePlanID: carePlanID)
                    .environmentObject(store)
            }
            .navigationTitle("")
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Problem Card
// ─────────────────────────────────────────────────────────────────────────────

struct CarePlanProblemCard: View {
    @Binding var problem: CarePlanProblem
    let participantID: UUID
    let isExpanded: Bool
    let onToggle: () -> Void

    var statusColor: Color {
        switch problem.status {
        case .active:        return .orange
        case .ongoing:       return .blue
        case .resolved:      return .green
        case .onHold:        return .gray
        case .notApplicable: return .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Collapsed header ──────────────────────────────────────────
            // For custom problems: editable title sits above the toggle button
            if problem.isCustom {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(statusColor)
                        .frame(width: 4, height: 28)
                    TextField("Problem title...", text: $problem.title)
                        .font(.headline)
                        .textFieldStyle(.roundedBorder)
                    Label("Custom", systemImage: "pencil.circle")
                        .font(.caption2).foregroundColor(.accentColor)
                }
                .padding(.horizontal, 14).padding(.top, 10)
            }

            Button(action: onToggle) {
                HStack(spacing: 12) {
                    // Status indicator bar
                    if !problem.isCustom {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(statusColor)
                            .frame(width: 4, height: 44)
                    } else {
                        Color.clear.frame(width: 4, height: 20)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        if !problem.isCustom {
                            Text(problem.title).font(.headline)
                        }
                        if !problem.dateIdentified.isEmpty {
                            Text("Identified: \(problem.dateIdentified)")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    // Status picker (always visible)
                    Picker("", selection: $problem.status) {
                        ForEach(ProblemStatus.allCases, id: \.self) { s in
                            Text(s.rawValue).tag(s)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 130)

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary).font(.caption)
                }
                .padding(.vertical, 10).padding(.horizontal, 14)
                .background(problem.status == .notApplicable ? Color(.windowBackgroundColor).opacity(0.5) : Color(.windowBackgroundColor))
            }
            .buttonStyle(.plain)

            // ── Expanded content ──────────────────────────────────────────
            if isExpanded {
                Divider()
                VStack(alignment: .leading, spacing: 16) {

                    // Date identified
                    HStack {
                        FormField("Date Identified") {
                            DatePickerField("", text: $problem.dateIdentified)
                                .textFieldStyle(.roundedBorder).frame(width: 130)
                        }
                        Spacer()
                    }

                    // Goals
                    VStack(alignment: .leading, spacing: 8) {
                        Text("GOALS").font(.subheadline).bold()
                        ForEach(problem.goals.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "checkmark.circle")
                                    .foregroundColor(.green).font(.caption).padding(.top, 2)
                                Text(problem.goals[i]).font(.callout)
                            }
                        }
                        if !problem.customGoal.isEmpty || problem.goals.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "plus.circle")
                                    .foregroundColor(.accentColor).font(.caption).padding(.top, 2)
                                TextField("Additional goal...", text: $problem.customGoal)
                                    .textFieldStyle(.roundedBorder)
                            }
                        }
                        Button("+ Add Custom Goal") {
                            problem.customGoal = ""
                        }
                        .font(.caption).buttonStyle(.plain).foregroundColor(.accentColor)
                    }

                    // Interventions
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("INTERVENTIONS").font(.subheadline).bold()
                            Spacer()
                            Button("+ Add") {
                                problem.interventions.append(CarePlanIntervention(isCustom: true))
                            }
                            .font(.caption).buttonStyle(.bordered).controlSize(.mini)
                        }

                        ForEach($problem.interventions) { $intervention in
                            VStack(alignment: .leading, spacing: 6) {
                                // Row 1: intervention text + delete
                                HStack(alignment: .top, spacing: 8) {
                                    if intervention.isCustom {
                                        TextField("Describe intervention...", text: $intervention.text)
                                            .textFieldStyle(.roundedBorder).font(.callout)
                                    } else {
                                        Text(intervention.text).font(.callout)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    if intervention.isCustom {
                                        Button(role: .destructive) {
                                            problem.interventions.removeAll { $0.id == intervention.id }
                                        } label: {
                                            Image(systemName: "minus.circle.fill").foregroundColor(.red)
                                        }.buttonStyle(.plain)
                                    }
                                }

                                // Row 2: PSC, Start Date, Eval Code
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("PSC Code").font(.caption2).foregroundColor(.secondary)
                                        Picker("", selection: $intervention.pscCode) {
                                            ForEach(PSCCode.allCases, id: \.self) { code in
                                                Text(code.rawValue).tag(code)
                                            }
                                        }
                                        .frame(minWidth: 200)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Start Date").font(.caption2).foregroundColor(.secondary)
                                        DatePickerField("", text: $intervention.startDate)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Eval Code").font(.caption2).foregroundColor(.secondary)
                                        Picker("", selection: $intervention.evalCode) {
                                            ForEach(EvalCode.allCases, id: \.self) { code in
                                                Text(code.rawValue).tag(code)
                                            }
                                        }
                                        .frame(minWidth: 200)
                                    }
                                }

                                // Row 3: Notes (multiline with Polish)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Notes").font(.caption2).foregroundColor(.secondary)
                                    PolishableTextEditor(
                                        text: $intervention.notes,
                                        height: 60,
                                        placeholder: "Add notes, observations, or outcomes for this intervention..."
                                    )
                                }
                            }
                            .padding(10)
                            .background(intervention.isCustom ? Color.accentColor.opacity(0.04) : Color.gray.opacity(0.03))
                            .cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.12), lineWidth: 1))
                        }
                    }

                    // Progress history thread
                    ProblemProgressThread(
                        problemID: problem.id,
                        participantID: participantID,
                        problemTitle: problem.title
                    )

                    // Comments
                    FormField("Comments") {
                        PolishableTextEditor(
                            text: $problem.comments,
                            height: 72,
                            placeholder: "Clinical notes, observations, or care plan comments..."
                        )
                    }
                }
                .padding(16)
                .background(Color(.windowBackgroundColor).opacity(0.6))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(problem.isActive ? statusColor.opacity(0.4) : Color.gray.opacity(0.15), lineWidth: 1)
        )
        .opacity(problem.status == .notApplicable ? 0.6 : 1.0)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Signature Section
// ─────────────────────────────────────────────────────────────────────────────

struct CarePlanNotesSection: View {
    let carePlan: CarePlan
    let onUpdate: (CarePlan) -> Void

    var body: some View {
        FormCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("PLAN NOTES & LONG-TERM GOALS").font(.headline)

                HStack(spacing: 16) {
                    Toggle("Service plan discussed with participant", isOn: Binding(
                        get: { carePlan.planDiscussed },
                        set: { var cp = carePlan; cp.planDiscussed = $0; onUpdate(cp) }
                    ))
                    FormField("Date Discussed") {
                        DatePickerField("", text: Binding(
                            get: { carePlan.discussedDate },
                            set: { var cp = carePlan; cp.discussedDate = $0; onUpdate(cp) }
                        ))
                    }
                }

                FormField("Additional Notes") {
                    PolishableTextEditor(
                        text: Binding(
                            get: { carePlan.additionalNotes },
                            set: { var cp = carePlan; cp.additionalNotes = $0; onUpdate(cp) }
                        ),
                        height: 80,
                        placeholder: "Additional plan notes, barriers, or follow-up items..."
                    )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("LONG-TERM GOALS:").font(.caption).bold().foregroundColor(.secondary)
                    Text("• Remain at home in lieu of institutionalization")
                    Text("• Receive assistance accessing necessary resources")
                    Text("• Be knowledgeable re: illness, treatments, and reporting")
                }
                .font(.callout)
                .padding(10)
                .background(Color.blue.opacity(0.05))
                .cornerRadius(8)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Export View
// ─────────────────────────────────────────────────────────────────────────────

struct CarePlanExportView: View {
    let carePlan: CarePlan
    @State private var exportText = ""
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Care Plan Export").font(.title2).bold().padding(.horizontal)
                TextEditor(text: $exportText)
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal)
                HStack {
                    Button("Copy to Clipboard") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(exportText, forType: .string)
                    }.buttonStyle(.bordered)
                    Button("Save as Text File") {
                        saveFile()
                    }.buttonStyle(.borderedProminent)
                    Spacer()
                    Button("Done") { dismiss() }
                }.padding()
            }.padding(.top)
        }
        .frame(minWidth: 700, minHeight: 600)
        .onAppear { exportText = generateExport() }
    }

    func generateExport() -> String {
        var lines = [String]()
        let W = String(repeating: "═", count: 72)
        let D = String(repeating: "─", count: 72)
        lines += [W, "MEDI-CAL WAIVER — COMPREHENSIVE SERVICE PLAN", W, ""]
        lines += [
            "Plan Period    : \(carePlan.planStartDate) – \(carePlan.planEndDate)",
            "Plan Start Date: \(carePlan.planStartDate)",
            "Plan End Date  : \(carePlan.planEndDate)",
            "RN Case Manager: \(carePlan.rnCaseManager)",
            "SW Case Manager: \(carePlan.swCaseManager)",
            ""
        ]
        lines += ["LONG TERM GOALS:",
                  "  • Remain at home in lieu of institutionalization",
                  "  • Receive assistance accessing necessary resources",
                  "  • Be knowledgeable re: illness, treatments, and reporting", ""]
        lines += [D, "EVALUATION CODES: A=Referral Initiated  B=Referral Refused  C=Services Refused",
                  "D=Services Initiated  E=Services Continued  F=Continued w/Changes",
                  "G=Discontinued  H=Not Delivered  I=Goal Achieved", D, ""]

        for problem in carePlan.problems where problem.status != .notApplicable {
            lines += ["", "\(problem.title.uppercased())  —  Status: \(problem.status.rawValue)"]
            if !problem.dateIdentified.isEmpty { lines.append("  Identified: \(problem.dateIdentified)") }
            lines.append("  GOALS:")
            for g in problem.goals { lines.append("    • \(g)") }
            if !problem.customGoal.isEmpty { lines.append("    • \(problem.customGoal)") }
            lines.append("  INTERVENTIONS:")
            for i in problem.interventions {
                var line = "    [\(i.evalCode.rawValue.prefix(1))] [PSC:\(i.pscCode.shortLabel)] \(i.text)"
                if !i.startDate.isEmpty { line += "  (Start: \(i.startDate))" }
                if !i.notes.isEmpty     { line += "  — \(i.notes)" }
                lines.append(line)
            }
            if !problem.comments.isEmpty { lines += ["  Comments:", "    \(problem.comments)"] }
            lines.append(D)
        }

        lines += ["", "END OF CARE PLAN", ""]
        if !carePlan.additionalNotes.isEmpty { lines += ["Additional Notes:", carePlan.additionalNotes] }
        lines += ["", "Document generated: \(Date())"]
        return lines.joined(separator: "\n")
    }

    func saveFile() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "CarePlan_\(carePlan.planStartDate.replacingOccurrences(of:"/",with:"-")).txt"
        panel.allowedContentTypes = [.plainText]
        let dir = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first?
            .appendingPathComponent("MCWP_Notes", isDirectory: true)
        if let dir = dir {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            panel.directoryURL = dir
        }
        if panel.runModal() == .OK, let url = panel.url {
            try? exportText.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Wizard View
// ─────────────────────────────────────────────────────────────────────────────

struct CarePlanWizardView: View {
    @EnvironmentObject var store: AppStore
    let carePlanID: UUID
    @Environment(\.dismiss) private var dismiss

    enum WizardMode { case template, guided }
    @State private var mode: WizardMode = .template
    @State private var answers          = CarePlanWizardAnswers()
    @State private var selectedTemplate: CarePlanTemplate? = nil
    @State private var reviewStep       = false   // final confirmation step
    @State private var selectedTitles   = Set<String>()

    var carePlan: CarePlan? { store.carePlans.first { $0.id == carePlanID } }

    // Titles already active in the care plan (don't re-activate)
    var alreadyActiveTitles: Set<String> {
        Set(carePlan?.problems.filter { $0.isActive }.map { $0.title } ?? [])
    }

    var body: some View {
        NavigationStack {
            Group {
                if reviewStep {
                    wizardReviewStep
                } else {
                    VStack(spacing: 0) {
                        // Mode selector
                        Picker("Mode", selection: $mode) {
                            Text("Start from a Template").tag(WizardMode.template)
                            Text("Answer Questions").tag(WizardMode.guided)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, 24).padding(.top, 16)

                        Divider().padding(.top, 12)

                        if mode == .template {
                            templatePickerBody
                        } else {
                            guidedQuestionsBody
                        }
                    }
                }
            }
            .navigationTitle("Care Plan Wizard")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if !reviewStep {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Review Suggestions →") {
                            if mode == .template, let t = selectedTemplate {
                                selectedTitles = Set(t.problemTitles)
                            } else {
                                selectedTitles = Set(answers.suggestedProblemTitles)
                            }
                            reviewStep = true
                        }
                        .disabled(mode == .template && selectedTemplate == nil)
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
        .frame(minWidth: 720, minHeight: 580)
    }

    // ── Template Picker ───────────────────────────────────────────────────────

    private var templatePickerBody: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                ForEach(CarePlanTemplate.all) { template in
                    Button {
                        selectedTemplate = template
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                Image(systemName: template.icon)
                                    .font(.title2).foregroundColor(template.color)
                                    .frame(width: 36)
                                Text(template.name)
                                    .font(.headline).foregroundColor(.primary)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                                if selectedTemplate?.id == template.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(template.color)
                                }
                            }
                            Text(template.description)
                                .font(.callout).foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                            Text("\(template.problemTitles.count) problems")
                                .font(.caption2).foregroundColor(template.color)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(template.color.opacity(0.1))
                                .cornerRadius(6)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(selectedTemplate?.id == template.id
                            ? template.color.opacity(0.08) : Color.cardBackground)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .stroke(selectedTemplate?.id == template.id
                                ? template.color.opacity(0.6) : Color.adaptiveSeparator,
                                lineWidth: selectedTemplate?.id == template.id ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
        }
    }

    // ── Guided Questions ──────────────────────────────────────────────────────

    private var guidedQuestionsBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                wizardSection("HIV Status & Engagement", icon: "cross.vial.fill", color: .red) {
                    WizardToggle("Newly diagnosed (< 3 months)", $answers.newlyDiagnosed)
                    WizardToggle("Recently out of HIV care (> 6 months gap)", $answers.recentlyOutOfCare)
                    WizardToggle("Currently on ART", $answers.onART)
                    WizardToggle("Virally suppressed", $answers.isVirallySuppressed)
                    WizardToggle("CD4 < 200", $answers.cd4Below200)
                    WizardToggle("Poor engagement / missed appointments", $answers.poorEngagement)
                }

                wizardSection("Medical Conditions", icon: "stethoscope", color: .blue) {
                    WizardToggle("Diabetes Mellitus", $answers.hasDiabetes)
                    WizardToggle("Hypertension", $answers.hasHypertension)
                    WizardToggle("Cardiovascular Disease", $answers.hasCardiovascular)
                    WizardToggle("Chronic Kidney Disease", $answers.hasCKD)
                    WizardToggle("Hepatitis C Co-infection", $answers.hasHepatitisC)
                    WizardToggle("Chronic Liver Disease", $answers.hasLiverDisease)
                    WizardToggle("Respiratory / Asthma / COPD", $answers.hasRespiratoryDisease)
                    WizardToggle("Chronic Pain", $answers.hasChronicPain)
                    WizardToggle("Peripheral Neuropathy", $answers.hasNeuropathy)
                    WizardToggle("HIV Wasting / Unintentional Weight Loss", $answers.hasHIVWasting)
                    WizardToggle("Obesity", $answers.isObese)
                    WizardToggle("Cognitive Impairment / HAND", $answers.hasCognitiveImpairment)
                }

                wizardSection("Mental Health & Substance Use", icon: "brain.head.profile", color: .indigo) {
                    WizardToggle("Depression", $answers.hasDepression)
                    WizardToggle("Anxiety", $answers.hasAnxiety)
                    WizardToggle("PTSD / Trauma History", $answers.hasPTSD)
                    WizardToggle("Substance Use Disorder", $answers.hasSUD)
                    WizardToggle("Alcohol Use Disorder", $answers.hasAlcoholUse)
                    WizardToggle("Tobacco / Nicotine Use", $answers.hasTobaccoUse)
                }

                wizardSection("Functional Status", icon: "figure.walk", color: .orange) {
                    WizardToggle("ADL Deficits (bathing, dressing, toileting)", $answers.hasADLDeficits)
                    WizardToggle("Mobility Impairment", $answers.hasMobilityImpairment)
                    WizardToggle("Fall Risk", $answers.hasFallRisk)
                    WizardToggle("Needs Skilled Nursing / Complex Care", $answers.needsSkilledNursing)
                }

                wizardSection("Social Determinants & Support", icon: "house.fill", color: .teal) {
                    WizardToggle("Housing Instability / Homelessness", $answers.hasHousingInstability)
                    WizardToggle("Food Insecurity", $answers.hasFoodInsecurity)
                    WizardToggle("Transportation Barriers", $answers.hasTransportationBarrier)
                    WizardToggle("Financial Instability", $answers.hasFinancialInstability)
                    WizardToggle("Insurance Gap / Benefits Needed", $answers.hasInsuranceGap)
                    WizardToggle("Social Isolation", $answers.isSociallyIsolated)
                    WizardToggle("Legal Issues", $answers.hasLegalIssues)
                    WizardToggle("Dental Care Needed", $answers.needsDentalCare)
                    WizardToggle("Vision Care Needed", $answers.needsVisionCare)
                    WizardToggle("Pet Care Concerns", $answers.hasPetCare)
                    WizardToggle("Dependent Care / Family Needs", $answers.hasDependentCare)
                }

                wizardSection("Safety & Other", icon: "shield.fill", color: .gray) {
                    WizardToggle("Trauma History", $answers.hasTraumaHistory)
                    WizardToggle("Safety Risk / Abuse / Neglect", $answers.hasSafetyRisk)
                    WizardToggle("Low Health Literacy", $answers.hasLowHealthLiteracy)
                    WizardToggle("End-of-Life / Palliative Care", $answers.atEndOfLife)
                }
            }
            .padding(24)
        }
    }

    @ViewBuilder
    private func wizardSection<Content: View>(_ title: String, icon: String, color: Color,
                                               @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundColor(color)
                Text(title).font(.headline)
            }
            VStack(alignment: .leading, spacing: 4) {
                content()
            }
            .padding(12)
            .background(Color.cardBackground)
            .cornerRadius(10)
        }
    }

    // ── Review & Confirm Step ─────────────────────────────────────────────────

    private var wizardReviewStep: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Review Suggested Problems")
                    .font(.title2).bold()
                Text("Uncheck any problems you don't want to activate. Already-active problems are hidden.")
                    .font(.callout).foregroundColor(.secondary)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(selectedTitles.sorted(), id: \.self) { title in
                        let isAlreadyActive = alreadyActiveTitles.contains(title)
                        HStack(spacing: 12) {
                            if !isAlreadyActive {
                                Image(systemName: "checkmark.square.fill")
                                    .foregroundColor(.accentColor)
                                    .onTapGesture { selectedTitles.remove(title) }
                            } else {
                                Image(systemName: "checkmark.circle")
                                    .foregroundColor(.secondary)
                            }
                            Text(title)
                                .font(.callout)
                                .foregroundColor(isAlreadyActive ? .secondary : .primary)
                            Spacer()
                            if isAlreadyActive {
                                Text("Already Active")
                                    .font(.caption2).foregroundColor(.secondary)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.gray.opacity(0.1))
                                    .cornerRadius(4)
                            }
                        }
                        .padding(.horizontal, 24).padding(.vertical, 6)
                    }

                    // Deselected items
                    let allSuggested = (mode == .template ? selectedTemplate?.problemTitles ?? [] : answers.suggestedProblemTitles)
                    let deselected = allSuggested.filter { !selectedTitles.contains($0) && !alreadyActiveTitles.contains($0) }
                    if !deselected.isEmpty {
                        Divider().padding(.horizontal, 24).padding(.top, 8)
                        Text("Not Selected")
                            .font(.caption).foregroundColor(.secondary)
                            .padding(.horizontal, 24).padding(.top, 4)
                        ForEach(deselected, id: \.self) { title in
                            HStack(spacing: 12) {
                                Image(systemName: "square")
                                    .foregroundColor(.secondary)
                                    .onTapGesture { selectedTitles.insert(title) }
                                Text(title)
                                    .font(.callout).foregroundColor(.secondary)
                                Spacer()
                            }
                            .padding(.horizontal, 24).padding(.vertical, 4)
                        }
                    }
                }
                .padding(.vertical, 12)
            }

            Divider()
            HStack {
                Button("← Back") { reviewStep = false }
                    .buttonStyle(.bordered)
                Spacer()
                let newCount = selectedTitles.filter { !alreadyActiveTitles.contains($0) }.count
                Text("\(newCount) problem\(newCount == 1 ? "" : "s") will be activated")
                    .font(.callout).foregroundColor(.secondary)
                Button("Apply to Care Plan") {
                    applySelections()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedTitles.filter { !alreadyActiveTitles.contains($0) }.isEmpty)
            }
            .padding(16)
        }
    }

    private func applySelections() {
        guard var cp = carePlan else { return }
        let titlesToActivate = selectedTitles.filter { !alreadyActiveTitles.contains($0) }
        for idx in cp.problems.indices {
            if titlesToActivate.contains(cp.problems[idx].title) {
                if !cp.problems[idx].isActive {
                    cp.problems[idx].status = .active
                    if cp.problems[idx].dateIdentified.isEmpty {
                        cp.problems[idx].dateIdentified = formattedToday()
                    }
                }
            }
        }
        store.update(cp)
    }

    private func formattedToday() -> String {
        let df = DateFormatter(); df.dateFormat = "MM/dd/yyyy"; return df.string(from: Date())
    }
}

struct WizardToggle: View {
    let label: String
    @Binding var value: Bool
    init(_ label: String, _ value: Binding<Bool>) {
        self.label = label; _value = value
    }
    var body: some View {
        Toggle(label, isOn: $value)
            .toggleStyle(.checkbox)
            .font(.callout)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Problem Progress Thread (serial documentation)
// ─────────────────────────────────────────────────────────────────────────────

struct ProblemProgressThread: View {
    @EnvironmentObject var store: AppStore
    let problemID: UUID
    let participantID: UUID
    let problemTitle: String

    var history: [AppStore.ProblemProgressEntry] {
        store.problemProgressHistory(problemID: problemID, participantID: participantID)
    }

    private func statusColor(_ status: String) -> Color {
        switch status {
        case "Active":   return .orange
        case "Ongoing":  return .blue
        case "Resolved": return .green
        case "On Hold":  return .gray
        default:         return .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundColor(.secondary).font(.caption)
                Text("PROGRESS HISTORY (\(history.count))")
                    .font(.caption).bold().foregroundColor(.secondary)
                Spacer()
                if !history.isEmpty {
                    ProblemHistorySparkline(history: history)
                }
            }
            .padding(.bottom, 8)

            if history.isEmpty {
                Text("No progress notes documented yet for this problem.")
                    .font(.caption).foregroundColor(.secondary)
                    .padding(.vertical, 4)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(history) { entry in
                        HStack(alignment: .top, spacing: 0) {
                            // Timeline spine
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(entry.source == "Check-In" ? Color.purple : Color.teal)
                                    .frame(width: 9, height: 9)
                                    .padding(.top, 4)
                                if entry.id != history.last?.id {
                                    Rectangle()
                                        .fill(Color.adaptiveSeparator)
                                        .frame(width: 1)
                                        .frame(maxHeight: .infinity)
                                }
                            }
                            .frame(width: 20)

                            // Entry content
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(entry.date.isEmpty ? "—" : entry.date)
                                        .font(.caption2.monospacedDigit()).bold()
                                    Text(entry.source)
                                        .font(.caption2)
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(entry.source == "Check-In"
                                            ? Color.purple.opacity(0.1) : Color.teal.opacity(0.1))
                                        .foregroundColor(entry.source == "Check-In" ? .purple : .teal)
                                        .cornerRadius(4)
                                    if !entry.status.isEmpty {
                                        Text(entry.status)
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(statusColor(entry.status).opacity(0.1))
                                            .foregroundColor(statusColor(entry.status))
                                            .cornerRadius(4)
                                    }
                                    if let priority = entry.priority, let level = ProblemPriorityLevel(rawValue: priority) {
                                        Text("Priority: \(level.label)")
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.orange.opacity(0.1))
                                            .foregroundColor(.orange)
                                            .cornerRadius(4)
                                    }
                                    if let progress = entry.progress, let level = ProblemProgressLevel(rawValue: progress) {
                                        Text(level.label)
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.1))
                                            .foregroundColor(.blue)
                                            .cornerRadius(4)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteProblemProgressEntry(entry)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.plain)
                                }

                                if entry.deferred {
                                    Label("Deferred", systemImage: "pause.circle")
                                        .font(.caption2).foregroundColor(.orange)
                                } else if entry.addressedAbove {
                                    Label("Addressed above", systemImage: "checkmark")
                                        .font(.caption2).foregroundColor(.secondary)
                                } else if !entry.note.isEmpty {
                                    Text(entry.note)
                                        .font(.callout).foregroundColor(.adaptivePrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.leading, 8)
                            .padding(.bottom, 14)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(Color.sectionFill)
        .cornerRadius(8)
    }

}

struct ProblemHistorySparkline: View {
    let history: [AppStore.ProblemProgressEntry]

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(history.enumerated()), id: \.offset) { _, entry in
                VStack(spacing: 2) {
                    Capsule()
                        .fill(Color.orange.opacity(0.8))
                        .frame(width: 4, height: CGFloat((entry.priority ?? 1) * 6))
                    Capsule()
                        .fill(Color.blue.opacity(0.8))
                        .frame(width: 4, height: CGFloat(((entry.progress ?? 0) + 1) * 5))
                }
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(Color.adaptiveSeparator.opacity(0.15))
        .cornerRadius(6)
        .help("Orange = priority, Blue = progress over time")
    }

}
