// AssessmentViews.swift
// Section content views called by AssessmentDashboardView.
// No wizard shell — each section is accessed freely from the dashboard.

import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Assessment Info Section
// ─────────────────────────────────────────────────────────────────────────────

struct AssessmentInfoStep: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID
    var onNavigate: ((String) -> Void)? = nil   // panel rawValue to navigate to

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            var a = assessment
            VStack(alignment: .leading, spacing: 24) {
                SectionHeader(title: "Assessment Information", icon: "info.circle.fill")

                FormCard {
                    FormField("Assessment Type") {
                        Picker("", selection: Binding(
                            get: { assessment.assessmentType },
                            set: { a.assessmentType = $0; store.update(a) }
                        )) {
                            Text("Initial Assessment").tag("Initial Assessment")
                            Text("Annual Reassessment").tag("Annual Reassessment")
                        }
                        .pickerStyle(.segmented)
                    }
                    HStack(spacing: 16) {
                        FormField("Assessment Date") {
                            DatePickerField("", text: Binding(
                                get: { assessment.assessDate },
                                set: { a.assessDate = $0; store.update(a) }
                            ))
                        }
                        FormField("Assessing Nurse (RN)") {
                            TextField("Full name", text: Binding(
                                get: { assessment.nurseName },
                                set: { a.nurseName = $0; store.update(a) }
                            )).textFieldStyle(.roundedBorder)
                        }
                    }
                }

                // ── Completeness overview ─────────────────────────────────
                // Map each checklist item to a panel it should navigate to
                let checks: [(String, Bool, String?)] = [
                    ("Nurse name entered",           !assessment.nurseName.isEmpty,               nil),
                    ("Assessment date entered",      !assessment.assessDate.isEmpty,              nil),
                    ("Participant demographics",     !assessment.demographics.firstName.isEmpty,  "Patient Intake"),
                    ("HIV information",              !assessment.hivInfo.diagnosisDate.isEmpty,   "Patient Intake"),
                    ("Medical history reviewed",     !assessment.medicalHistory.systems.isEmpty,  "Medical History"),
                    ("All 5 CFA domains scored",     assessment.cfaDomains.count >= 5,            "CFA Domains"),
                    ("Assessment marked complete",   assessment.status == .complete,              nil),
                ]
                let completedCount = checks.filter { $0.1 }.count
                let allDone = completedCount == checks.count

                SectionHeader(title: "Completeness Overview", icon: "checklist")
                FormCard {
                    HStack {
                        Text("\(completedCount) of \(checks.count) sections complete")
                            .font(.callout).foregroundColor(.secondary)
                        Spacer()
                        Text(allDone ? "Complete" : "In Progress")
                            .font(.caption).bold()
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(allDone ? Color.green.opacity(0.12) : Color.orange.opacity(0.12))
                            .foregroundColor(allDone ? .green : .orange)
                            .cornerRadius(8)
                    }
                    .padding(.bottom, 4)

                    ForEach(checks, id: \.0) { label, done, destination in
                        if let dest = destination, let nav = onNavigate {
                            Button {
                                nav(dest)
                            } label: {
                                HStack {
                                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(done ? .green : .secondary)
                                    Text(label)
                                    Spacer()
                                    if !done {
                                        Label("Go to \(dest)", systemImage: "arrow.right.circle")
                                            .font(.caption).foregroundColor(.accentColor)
                                    } else {
                                        Text("✓").font(.caption).foregroundColor(.green)
                                    }
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        } else {
                            ChecklistRow(label: label, done: done)
                        }
                    }

                    // Mark complete toggle
                    Divider()
                    Toggle("Mark this assessment as complete", isOn: Binding(
                        get: { assessment.status == .complete },
                        set: { v in a.status = v ? .complete : .inProgress; store.update(a) }
                    ))
                    .font(.callout)
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Patient Intake Section
// ─────────────────────────────────────────────────────────────────────────────

struct IntakeFormStep: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    var participant: Participant? {
        guard let a = store.assessment(for: assessmentID) else { return nil }
        return store.participant(for: a.participantID)
    }

    var body: some View {
        if let p = participant {
            VStack(alignment: .leading, spacing: 16) {
                // Banner explaining unification
                HStack(spacing: 10) {
                    Image(systemName: "arrow.triangle.merge").foregroundColor(.accentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Patient Intake = Participant Profile")
                            .font(.callout).bold()
                        Text("All profile data is shared across assessments. Changes here update the participant's master record.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(12)
                .background(Color.accentColor.opacity(0.07))
                .cornerRadius(10)

                // Inline editable profile — same fields as Edit Profile sheet
                ParticipantProfileEditor(participant: p)
            }
        } else {
            ContentUnavailableView("Participant not linked", systemImage: "person.circle",
                description: Text("This assessment is not linked to a participant profile."))
        }
    }
}

// MARK: – Medical History Section
// ─────────────────────────────────────────────────────────────────────────────

struct MedicalHistoryStep: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID
    @State private var searchText = ""
    @State private var showReviewedOnly = false

    // All diagnoses across all systems for global search
    var matchingSystems: [BodySystemData.System] {
        guard !searchText.isEmpty else { return BodySystemData.allSystems }
        return BodySystemData.allSystems.filter { system in
            system.name.localizedCaseInsensitiveContains(searchText) ||
            system.diagnoses.contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        if let _ = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                SectionHeader(title: "Medical & Surgical History", icon: "stethoscope")

                // ── Search bar ────────────────────────────────────────────
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search diagnoses, procedures, or body systems…", text: $searchText)
                        .textFieldStyle(.plain)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(10)
                .background(Color(.textBackgroundColor))
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.2), lineWidth: 1))

                // ── Quick-add by search ───────────────────────────────────
                if !searchText.isEmpty {
                    QuickDiagnosisAdder(searchText: searchText, assessmentID: assessmentID)
                }

                if searchText.isEmpty {
                    Text("For each body system, mark applicable diagnoses as Active or Historical. Use the ✓ button to mark a section as reviewed without expanding it.")
                        .font(.callout).foregroundColor(.secondary)
                }

                ForEach(matchingSystems, id: \.name) { system in
                    BodySystemSection(system: system, assessmentID: assessmentID,
                                      highlightText: searchText)
                }

                if matchingSystems.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").font(.title).foregroundColor(.secondary)
                        Text("No matching systems for \"\(searchText)\"")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(40)
                }

                SectionHeader(title: "Recent Hospitalizations (Past 2 Years)", icon: "building.2.fill")
                HospitalizationSection(assessmentID: assessmentID)
            }
        }
    }
}

// Body system and hospitalization sections — identical to previous version
// Quick diagnosis adder shown when searching
struct QuickDiagnosisAdder: View {
    let searchText: String
    let assessmentID: UUID
    @EnvironmentObject var store: AppStore

    // Find which systems have matching diagnoses
    var matches: [(BodySystemData.System, String)] {
        var result: [(BodySystemData.System, String)] = []
        for system in BodySystemData.allSystems {
            for dx in system.diagnoses where dx.localizedCaseInsensitiveContains(searchText) {
                result.append((system, dx))
            }
        }
        return result.prefix(8).map { $0 }
    }

    func isDxActive(_ dx: String, system: BodySystemData.System) -> Bool {
        guard let a = store.assessment(for: assessmentID),
              let r = a.medicalHistory.systems.first(where: { $0.systemName == system.name })
        else { return false }
        return r.diagnoses.contains(where: { $0.name == dx && ($0.status == "Active" || $0.status == "Active & Historical") })
    }

    func toggleDx(_ dx: String, system: BodySystemData.System) {
        guard var a = store.assessment(for: assessmentID) else { return }
        var adding = false
        if let sIdx = a.medicalHistory.systems.firstIndex(where: { $0.systemName == system.name }) {
            if let dIdx = a.medicalHistory.systems[sIdx].diagnoses.firstIndex(where: { $0.name == dx }) {
                a.medicalHistory.systems[sIdx].diagnoses.remove(at: dIdx)
            } else {
                a.medicalHistory.systems[sIdx].diagnoses.append(DiagnosisEntry(name: dx, status: "Active"))
                adding = true
            }
        } else {
            var r = BodySystemRecord()
            r.systemName = system.name
            r.diagnoses.append(DiagnosisEntry(name: dx, status: "Active"))
            a.medicalHistory.systems.append(r)
            adding = true
        }
        store.update(a)
        // Sync to participant's standalone medical history
        if adding {
            store.addDiagnosis(dx, status: "Active", toSystem: system.name, participantID: a.participantID)
        }
    }

    var body: some View {
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Quick add matching diagnoses:").font(.caption).foregroundColor(.secondary)
                ForEach(matches, id: \.1) { system, dx in
                    HStack(spacing: 10) {
                        Button {
                            toggleDx(dx, system: system)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: isDxActive(dx, system: system) ? "checkmark.circle.fill" : "plus.circle")
                                    .foregroundColor(isDxActive(dx, system: system) ? .green : .accentColor)
                                Text(dx).font(.callout)
                                Spacer()
                                Text(system.name).font(.caption2).foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(isDxActive(dx, system: system) ? Color.green.opacity(0.08) : Color(.textBackgroundColor))
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12)
            .background(Color.accentColor.opacity(0.05))
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor.opacity(0.2), lineWidth: 1))
        }
    }
}

struct BodySystemSection: View {
    let system: BodySystemData.System
    let assessmentID: UUID
    var highlightText: String = ""
    @EnvironmentObject var store: AppStore
    @State private var isExpanded = false

    var systemRecord: BodySystemRecord? {
        store.assessment(for: assessmentID)?.medicalHistory.systems.first { $0.systemName == system.name }
    }

    var isReviewed: Bool {
        guard let r = systemRecord else { return false }
        return r.deniedAll || !r.diagnoses.isEmpty || !r.notes.isEmpty
    }

    var statusSummary: String {
        guard let r = systemRecord else { return highlightText.isEmpty ? "Not reviewed" : "Tap to review" }
        if r.deniedAll { return "Denied" }
        if r.diagnoses.isEmpty { return "Reviewed — no diagnoses" }
        let active = r.diagnoses.filter { $0.status == "Active" || $0.status == "Active & Historical" }.count
        return "\(r.diagnoses.count) dx (\(active) active)"
    }

    var statusColor: Color {
        guard let r = systemRecord else { return .secondary }
        if r.deniedAll { return .secondary }
        let hasActive = r.diagnoses.contains { $0.status == "Active" || $0.status == "Active & Historical" }
        return hasActive ? .orange : .green
    }

    func markReviewed() {
        guard var a = store.assessment(for: assessmentID) else { return }
        if let idx = a.medicalHistory.systems.firstIndex(where: { $0.systemName == system.name }) {
            // Already has a record — mark deniedAll if empty
            if a.medicalHistory.systems[idx].diagnoses.isEmpty {
                a.medicalHistory.systems[idx].deniedAll = true
            }
        } else {
            var r = BodySystemRecord(systemName: system.name)
            r.deniedAll = true
            a.medicalHistory.systems.append(r)
        }
        store.update(a)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                // Main expand/collapse button
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                } label: {
                    HStack {
                        Text(system.name).font(.headline)
                            .foregroundColor(.primary)
                        Spacer()
                        Text(statusSummary)
                            .font(.caption).foregroundColor(statusColor)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .foregroundColor(.secondary).padding(.leading, 4)
                    }
                    .padding(.leading, 14).padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                // Mark Reviewed quick button
                if !isReviewed {
                    Button {
                        markReviewed()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                            Text("Mark Reviewed")
                        }
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.7))
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 14)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(statusColor)
                        .padding(.trailing, 14)
                }
            }
            .background(Color(.textBackgroundColor))
            .cornerRadius(isExpanded ? 0 : 10)

            if isExpanded {
                BodySystemEditor(system: system, assessmentID: assessmentID)
                    .padding(14)
                    .background(Color(.windowBackgroundColor).opacity(0.6))
                    .cornerRadius(10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.18), lineWidth: 1))
    }
}

struct BodySystemEditor: View {
    let system: BodySystemData.System
    let assessmentID: UUID
    @EnvironmentObject var store: AppStore

    func getOrCreate(in assessment: AssessmentRecord) -> BodySystemRecord {
        assessment.medicalHistory.systems.first { $0.systemName == system.name }
            ?? BodySystemRecord()
    }

    func save(_ record: BodySystemRecord, into assessment: AssessmentRecord) {
        var a = assessment
        if let idx = a.medicalHistory.systems.firstIndex(where: { $0.systemName == system.name }) {
            a.medicalHistory.systems[idx] = record
        } else {
            var r = record; r.systemName = system.name
            a.medicalHistory.systems.append(r)
        }
        store.update(a)
        // Sync each active diagnosis to participant's standalone medicalHistory
        for entry in record.diagnoses where entry.status == "Active" || entry.status == "Active & Historical" {
            store.addDiagnosis(entry.name, status: entry.status, toSystem: system.name, participantID: a.participantID)
        }
    }

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            var record = getOrCreate(in: assessment)

            VStack(alignment: .leading, spacing: 10) {
                Toggle("Deny all significant \(system.name) history", isOn: Binding(
                    get: { record.deniedAll },
                    set: { record.deniedAll = $0; save(record, into: assessment) }
                ))

                if !record.deniedAll {
                    Text("Diagnoses").font(.subheadline).bold().padding(.top, 4)
                    ForEach(system.diagnoses, id: \.self) { dx in
                        DiagnosisRow(diagnosisName: dx, record: record) { updated in
                            record = updated; save(record, into: assessment)
                        }
                    }

                    if !system.procedures.isEmpty {
                        Text("Procedures").font(.subheadline).bold().padding(.top, 8)
                        ForEach(system.procedures, id: \.self) { proc in
                            ProcedureRow(procedureName: proc, record: record) { updated in
                                record = updated; save(record, into: assessment)
                            }
                        }
                    }

                    FormField("Section Notes") {
                        TextField("Additional notes...", text: Binding(
                            get: { record.notes },
                            set: { record.notes = $0; save(record, into: assessment) }
                        )).textFieldStyle(.roundedBorder)
                    }
                    .padding(.top, 4)

                    // ── Custom diagnosis entry (always visible) ────────────
                    Divider().padding(.vertical, 4)
                    Text("Add Custom Diagnosis").font(.caption.bold()).foregroundColor(.secondary)
                    DiagnosisSearchField(record: record, systemName: system.name, participantID: assessment.participantID) { updated in
                        record = updated; save(record, into: assessment)
                    }
                }
            }
        }
    }
}

struct DiagnosisSearchField: View {
    @EnvironmentObject var store: AppStore
    var record: BodySystemRecord
    var systemName: String = ""
    var participantID: UUID = UUID()
    var onUpdate: (BodySystemRecord) -> Void
    @State private var query = ""
    @State private var customComment = ""
    @State private var showSuggestions = false

    // A broad list of common diagnoses that can be typed to search
    static let commonDiagnoses: [String] = [
        "Hypertension","Type 2 Diabetes Mellitus","Type 1 Diabetes Mellitus",
        "Hyperlipidemia","Coronary Artery Disease","Atrial Fibrillation",
        "Heart Failure","COPD","Asthma","Chronic Kidney Disease",
        "End Stage Renal Disease","Liver Cirrhosis","Hepatitis C","Hepatitis B",
        "HIV","AIDS","Opportunistic Infection","Peripheral Neuropathy",
        "Major Depressive Disorder","Bipolar Disorder","Schizophrenia",
        "Anxiety Disorder","PTSD","Substance Use Disorder","Opioid Use Disorder",
        "Alcohol Use Disorder","Chronic Pain","Fibromyalgia","Arthritis",
        "Osteoporosis","Hypothyroidism","Hyperthyroidism","Anemia",
        "Thrombocytopenia","Neutropenia","Obesity","Malnutrition","Dysphagia",
        "GERD","Peptic Ulcer Disease","Inflammatory Bowel Disease","Colitis",
        "Seizure Disorder / Epilepsy","Stroke / CVA","TBI","Dementia",
        "Parkinson's Disease","Multiple Sclerosis","Neuropathy",
        "Pneumonia","Tuberculosis","CMV Retinitis","PCP Pneumonia",
        "Toxoplasmosis","Cryptococcal Meningitis","MAC","Kaposi's Sarcoma",
        "Non-Hodgkin's Lymphoma","Cervical Cancer","Anal Cancer",
        "Insomnia","Peripheral Arterial Disease","Deep Vein Thrombosis",
        "Pulmonary Embolism","Pressure Ulcer","Cellulitis","Wound Infection"
    ]

    var suggestions: [String] {
        guard query.count >= 2 else { return [] }
        let lower = query.lowercased()
        let existing = Set(record.diagnoses.map { $0.name.lowercased() })
        return Self.commonDiagnoses
            .filter { $0.lowercased().contains(lower) && !existing.contains($0.lowercased()) }
            .prefix(8)
            .map { $0 }
    }

    func addDiagnosis(_ name: String, comment: String = "") {
        var updated = record
        if !updated.diagnoses.contains(where: { $0.name.lowercased() == name.lowercased() }) {
            var entry = DiagnosisEntry()
            entry.name = name
            entry.comments = comment
            entry.status = "Active"
            updated.diagnoses.append(entry)
        }
        onUpdate(updated)
        // Sync to participant's standalone medical history
        if !systemName.isEmpty {
            store.addDiagnosis(name, status: "Active", toSystem: systemName, participantID: participantID)
        }
        query = ""
        customComment = ""
        showSuggestions = false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("Search or type a diagnosis to add...", text: $query)
                    .textFieldStyle(.plain)
                    .onChange(of: query) { showSuggestions = !suggestions.isEmpty || query.count >= 3 }
                if !query.isEmpty {
                    Button { query = ""; showSuggestions = false } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }.buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(Color(.textBackgroundColor))
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor.opacity(0.3), lineWidth: 1))

            // Suggestion dropdown
            if showSuggestions {
                VStack(alignment: .leading, spacing: 0) {
                    if !suggestions.isEmpty {
                        ForEach(suggestions, id: \.self) { suggestion in
                            Button {
                                query = suggestion
                                showSuggestions = false
                            } label: {
                                HStack {
                                    Text(suggestion).font(.callout)
                                    Spacer()
                                    Image(systemName: "plus.circle").foregroundColor(.accentColor).font(.caption)
                                }
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .background(Color.cardBackground)
                            Divider()
                        }
                    }

                    // Custom entry option
                    if query.count >= 2 {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add custom: \"\(query)\"").font(.callout).bold()
                                TextField("Optional comment...", text: $customComment)
                                    .textFieldStyle(.roundedBorder).font(.caption)
                            }
                            Spacer()
                            Button("Add") {
                                addDiagnosis(query, comment: customComment)
                            }
                            .buttonStyle(.borderedProminent).controlSize(.small)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Color.accentColor.opacity(0.06))
                    }
                }
                .background(Color.cardBackground)
                .cornerRadius(8)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)

                // Quick add if exact match selected
                if suggestions.contains(query) || (!suggestions.isEmpty && query.count >= 2) {
                    if let first = suggestions.first {
                        Button("Add \"\(query.isEmpty ? first : query)\" as Active Diagnosis") {
                            addDiagnosis(query.isEmpty ? first : query, comment: customComment)
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
        }
        .padding(.top, 8)
    }
}

struct DiagnosisRow: View {
    let diagnosisName: String
    var record: BodySystemRecord
    let onUpdate: (BodySystemRecord) -> Void

    var existing: DiagnosisEntry? { record.diagnoses.first { $0.name == diagnosisName } }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Toggle("", isOn: Binding(
                    get: { existing != nil },
                    set: { checked in
                        var r = record
                        if checked { r.diagnoses.append(DiagnosisEntry(name: diagnosisName)) }
                        else        { r.diagnoses.removeAll { $0.name == diagnosisName } }
                        onUpdate(r)
                    }
                )).toggleStyle(.checkbox)
                Text(diagnosisName).font(.callout)
                if existing != nil {
                    Spacer()
                    Picker("", selection: Binding(
                        get: { existing?.status ?? "Active" },
                        set: { s in
                            var r = record
                            if let i = r.diagnoses.firstIndex(where: { $0.name == diagnosisName }) { r.diagnoses[i].status = s }
                            onUpdate(r)
                        }
                    )) {
                        Text("Active").tag("Active")
                        Text("Historical").tag("Historical")
                        Text("Both").tag("Active & Historical")
                    }
                    .pickerStyle(.menu).frame(width: 130)
                }
            }
            if existing != nil {
                TextField("Comments / onset / severity / treatment...", text: Binding(
                    get: { existing?.comments ?? "" },
                    set: { c in
                        var r = record
                        if let i = r.diagnoses.firstIndex(where: { $0.name == diagnosisName }) { r.diagnoses[i].comments = c }
                        onUpdate(r)
                    }
                ))
                .textFieldStyle(.roundedBorder).font(.callout).padding(.leading, 24)
            }
        }
        .padding(.vertical, 2)
    }
}

struct ProcedureRow: View {
    let procedureName: String
    var record: BodySystemRecord
    let onUpdate: (BodySystemRecord) -> Void

    var existing: ProcedureEntry? { record.procedures.first { $0.name == procedureName } }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Toggle("", isOn: Binding(
                    get: { existing != nil },
                    set: { checked in
                        var r = record
                        if checked { r.procedures.append(ProcedureEntry(name: procedureName)) }
                        else        { r.procedures.removeAll { $0.name == procedureName } }
                        onUpdate(r)
                    }
                )).toggleStyle(.checkbox)
                Text(procedureName).font(.callout)
            }
            if existing != nil {
                HStack(spacing: 8) {
                    DatePickerField("", text: Binding(
                        get: { existing?.date ?? "" },
                        set: { d in var r = record; if let i = r.procedures.firstIndex(where: { $0.name == procedureName }) { r.procedures[i].date = d }; onUpdate(r) }
                    ))
                    TextField("Complications / notes", text: Binding(
                        get: { existing?.complications ?? "" },
                        set: { c in var r = record; if let i = r.procedures.firstIndex(where: { $0.name == procedureName }) { r.procedures[i].complications = c }; onUpdate(r) }
                    )).textFieldStyle(.roundedBorder)
                }.padding(.leading, 24).font(.callout)
            }
        }.padding(.vertical, 2)
    }
}

struct HospitalizationSection: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID
    @State private var expandedIDs: Set<UUID> = []

    private func binding<T>(_ getter: @escaping (Hospitalization) -> T,
                            _ setter: @escaping (inout Hospitalization, T) -> Void,
                            for eventID: UUID) -> Binding<T> {
        Binding(
            get: {
                let assessment = store.assessment(for: assessmentID)
                let event = assessment?.medicalHistory.hospitalizations.first(where: { $0.id == eventID }) ?? Hospitalization()
                return getter(event)
            },
            set: { value in
                guard var assessment = store.assessment(for: assessmentID),
                      let idx = assessment.medicalHistory.hospitalizations.firstIndex(where: { $0.id == eventID }) else { return }
                setter(&assessment.medicalHistory.hospitalizations[idx], value)
                if assessment.medicalHistory.hospitalizations[idx].admissionDate.isEmpty {
                    assessment.medicalHistory.hospitalizations[idx].admissionDate = assessment.medicalHistory.hospitalizations[idx].date
                }
                if assessment.medicalHistory.hospitalizations[idx].date.isEmpty {
                    assessment.medicalHistory.hospitalizations[idx].date = assessment.medicalHistory.hospitalizations[idx].admissionDate
                }
                store.update(assessment)
            }
        )
    }

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            FormCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Hospitalizations / ED Visits", systemImage: "cross.case.circle")
                            .font(.headline)
                        Spacer()
                        Button {
                            var updated = assessment
                            var event = Hospitalization()
                            event.kind = .emergencyDepartment
                            updated.medicalHistory.hospitalizations.insert(event, at: 0)
                            store.update(updated)
                            expandedIDs.insert(event.id)
                        } label: {
                            Label("Add Event", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if assessment.medicalHistory.hospitalizations.isEmpty {
                        Text("No emergency department visits or hospital admissions entered.")
                            .foregroundColor(.secondary)
                            .font(.callout)
                    }

                    ForEach(assessment.medicalHistory.hospitalizations.sorted(by: {
                        (!$0.admissionDate.isEmpty ? $0.admissionDate : $0.date) > (!$1.admissionDate.isEmpty ? $1.admissionDate : $1.date)
                    })) { event in
                        DisclosureGroup(isExpanded: Binding(
                            get: { expandedIDs.contains(event.id) },
                            set: { isOn in
                                if isOn { expandedIDs.insert(event.id) } else { expandedIDs.remove(event.id) }
                            }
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
                                        ForEach(EDDisposition.allCases) { disposition in
                                            Text(disposition.rawValue).tag(disposition)
                                        }
                                    }
                                }

                                HStack(alignment: .top, spacing: 12) {
                                    FormField("Visit / Admit Date") {
                                        DatePickerField("", text: binding({ !$0.admissionDate.isEmpty ? $0.admissionDate : $0.date }, {
                                            $0.admissionDate = $1
                                            $0.date = $1
                                        }, for: event.id))
                                    }
                                    FormField("Discharge Date") {
                                        DatePickerField("", text: binding({ $0.dischargeDate }, { $0.dischargeDate = $1 }, for: event.id))
                                    }
                                }

                                LabeledTextField(label: "Facility", text: binding({ $0.facility }, { $0.facility = $1 }, for: event.id))
                                LabeledTextField(label: "Reason", text: binding({ $0.reason }, { $0.reason = $1 }, for: event.id))

                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Notes")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    TextEditor(text: binding({ $0.notes }, { $0.notes = $1 }, for: event.id))
                                        .frame(minHeight: 72)
                                        .padding(8)
                                        .background(Color.sectionFill)
                                        .cornerRadius(8)
                                }

                                HStack {
                                    Spacer()
                                    Button(role: .destructive) {
                                        guard var updated = store.assessment(for: assessmentID) else { return }
                                        updated.medicalHistory.hospitalizations.removeAll { $0.id == event.id }
                                        store.update(updated)
                                        expandedIDs.remove(event.id)
                                    } label: {
                                        Label("Delete Event", systemImage: "trash")
                                    }
                                }
                            }
                            .padding(.top, 8)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.reason.isEmpty ? event.kind.rawValue : event.reason)
                                    .font(.subheadline.weight(.semibold))
                                Text([
                                    event.kind.rawValue,
                                    (!event.admissionDate.isEmpty ? event.admissionDate : event.date),
                                    event.facility
                                ].filter { !$0.isEmpty }.joined(separator: " • "))
                                .font(.caption)
                                .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – CFA Domains Section
// ─────────────────────────────────────────────────────────────────────────────

struct CFADomainsStep: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID

    private let domains = [
        ("NUTRITION",  1, "Meal planning, shopping, preparation, and physiological nutritional status"),
        ("HYGIENE",    2, "Personal hygiene, grooming, dressing, and environmental hygiene"),
        ("EXCRETION",  3, "Bladder and bowel management, continence, and perineal hygiene"),
        ("ACTIVITY",   4, "Mobility, ambulation, transfers, and instrumental activities of daily living"),
        ("TREATMENT",  5, "Medication management, treatment adherence, and HIV care engagement"),
    ]

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            var a = assessment
            VStack(alignment: .leading, spacing: 24) {
                SectionHeader(title: "CFA Domain Assessment", icon: "chart.xyaxis.line")

                // Score banner
                HStack(spacing: 0) {
                    ForEach(domains, id: \.0) { name, _, _ in
                        let result = assessment.cfaDomains.first { $0.domainName == name }
                        let (suggested, _) = store.suggestCFAScore(domain: name, assessment: assessment)
                        VStack(spacing: 4) {
                            Text(String(name.prefix(4))).font(.caption2).foregroundColor(.secondary)
                            Text(result.map { "\($0.score.rawValue)" } ?? "\(suggested.rawValue)")
                                .font(.title2).bold()
                                .foregroundColor(result == nil ? .blue.opacity(0.6) : .primary)
                            if result == nil {
                                Text("est.").font(.system(size: 9)).foregroundColor(.blue)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(10)
                        .background(result == nil ? Color.blue.opacity(0.05) : Color(.windowBackgroundColor))
                        if name != "TREATMENT" { Divider() }
                    }
                    Divider()
                    VStack(spacing: 4) {
                        Text("TOTAL").font(.caption2).foregroundColor(.secondary)
                        Text("\(assessment.nursingCFASubtotal)")
                            .font(.title2).bold().foregroundColor(.accentColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(10)
                    .background(Color.accentColor.opacity(0.08))
                }
                .background(Color.cardBackground)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.15), lineWidth: 1))

                // Domain cards
                ForEach(domains, id: \.0) { name, num, desc in
                    CFADomainCard(domainNumber: num, domainName: name,
                                  domainDescription: desc, assessmentID: assessmentID)
                }

                // Psychosocial score
                SectionHeader(title: "Psychosocial CFA Score", icon: "person.2.fill")
                FormCard {
                    HStack(spacing: 16) {
                        FormField("Score (from Social Worker — leave blank if pending)") {
                            TextField("Score", value: Binding(
                                get: { assessment.psychosocialScore ?? 0 },
                                set: { a.psychosocialScore = $0 == 0 ? nil : $0; store.update(a) }
                            ), format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                        }
                        if let total = assessment.totalCFAScore {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Total CFA Score").font(.caption).foregroundColor(.secondary)
                                Text("\(total)").font(.largeTitle).bold().foregroundColor(.green)
                            }
                        }
                    }
                }

                // Overall SDOH summary
                SectionHeader(title: "Overall SDOH & Mental Health Findings", icon: "person.3.fill")
                FormCard {
                    if assessment.scales.sdohCompleted && !assessment.scales.sdoh.identifiedNeeds.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SDOH Needs (from screening scale):").font(.subheadline).bold()
                            ForEach(assessment.scales.sdoh.identifiedNeeds, id: \.self) { need in
                                Label(need, systemImage: need.contains("No immediate") ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                    .foregroundColor(need.contains("No immediate") ? .green : .orange)
                                    .font(.callout)
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    FormField("Overall SDOH & MH Findings Requiring Care Plan Action") {
                        PolishableTextEditor(
                            text: Binding(
                                get: { assessment.overallSDOHSummary },
                                set: { a.overallSDOHSummary = $0; store.update(a) }
                            ),
                            height: 120,
                            placeholder: "Summarize cross-domain SDOH barriers and MH concerns..."
                        )
                    }
                }
            }
        }
    }
}

struct CFADomainCard: View {
    @EnvironmentObject var store: AppStore
    let domainNumber: Int
    let domainName: String
    let domainDescription: String
    let assessmentID: UUID
    @State private var isExpanded = false

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            var a = assessment
            let existing = assessment.cfaDomains.first { $0.domainName == domainName }
            let (suggested, reasons) = store.suggestCFAScore(domain: domainName, assessment: assessment)
            let displayScore = existing?.score ?? suggested
            let isOverride = existing != nil && existing?.score != suggested

            VStack(alignment: .leading, spacing: 0) {
                // Always-visible header
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 12) {
                        // Score badge
                        VStack(spacing: 2) {
                            Text("\(displayScore.rawValue)")
                                .font(.title2).bold()
                                .foregroundColor(existing == nil ? .blue : .primary)
                            Text(existing == nil ? "est." : "set")
                                .font(.system(size: 9))
                                .foregroundColor(existing == nil ? .blue : .green)
                        }
                        .frame(width: 44)
                        .padding(.vertical, 8)
                        .background(existing == nil ? Color.blue.opacity(0.08) : Color.green.opacity(0.08))
                        .cornerRadius(8)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("Domain \(domainNumber): \(domainName)")
                                    .font(.headline)
                                if isOverride {
                                    Text("Override").font(.caption2).padding(.horizontal, 5).padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.15)).foregroundColor(.orange).cornerRadius(4)
                                }
                            }
                            Text(domainDescription)
                                .font(.caption).foregroundColor(.secondary)
                            Text(displayScore.label)
                                .font(.caption).bold()
                                .foregroundColor(existing == nil ? .blue : .primary)
                        }

                        Spacer()
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .foregroundColor(.secondary)
                    }
                    .padding(14)
                    .background(Color.cardBackground)
                    .cornerRadius(isExpanded ? 0 : 12)
                }
                .buttonStyle(.plain)

                if isExpanded {
                    Divider()
                    VStack(alignment: .leading, spacing: 18) {

                        // Suggested score box
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Score Suggestion — \(suggested.rawValue) (\(suggested.label))", systemImage: "lightbulb.fill")
                                .font(.subheadline).bold().foregroundColor(.blue)

                            // Full scoring reference table
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Scoring criteria for \(domainName):")
                                    .font(.caption).foregroundColor(.secondary)
                                ForEach(CFAScore.allCases.sorted { $0.rawValue > $1.rawValue }) { sc in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("\(sc.rawValue)")
                                            .font(.headline).frame(width: 22, alignment: .trailing)
                                            .foregroundColor(sc == suggested ? .blue : .primary)
                                        VStack(alignment: .leading, spacing: 1) {
                                            HStack {
                                                Text(sc.label)
                                                    .font(.callout)
                                                    .fontWeight(sc == suggested ? .bold : .regular)
                                                    .foregroundColor(sc == suggested ? .blue : .primary)
                                                if sc == suggested {
                                                    Text("← Suggested")
                                                        .font(.caption2).foregroundColor(.blue)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(10)
                            .background(Color.blue.opacity(0.04))
                            .cornerRadius(8)

                            // Evidence bullets
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Evidence supporting this suggestion:")
                                    .font(.caption).foregroundColor(.secondary)
                                ForEach(reasons, id: \.self) { reason in
                                    HStack(alignment: .top, spacing: 6) {
                                        Text("•").foregroundColor(.blue)
                                        Text(reason).font(.callout)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.blue.opacity(0.04))
                        .cornerRadius(10)

                        // Score picker
                        HStack(alignment: .center, spacing: 16) {
                            Text("Assigned Score:").font(.headline)
                            Picker("", selection: Binding(
                                get: { existing?.score ?? suggested },
                                set: { newScore in
                                    var result = existing ?? CFADomainResult(
                                        domainNumber: domainNumber,
                                        domainName: domainName,
                                        suggestedScore: suggested,
                                        suggestedReasons: reasons
                                    )
                                    result.score = newScore
                                    result.suggestedScore = suggested
                                    result.suggestedReasons = reasons
                                    if let idx = a.cfaDomains.firstIndex(where: { $0.domainName == domainName }) {
                                        a.cfaDomains[idx] = result
                                    } else {
                                        a.cfaDomains.append(result)
                                    }
                                    store.update(a)
                                }
                            )) {
                                ForEach(CFAScore.allCases.sorted { $0.rawValue > $1.rawValue }) { sc in
                                    Text("\(sc.rawValue) — \(sc.label)").tag(sc)
                                }
                            }
                            .frame(width: 300)

                            if existing?.score == suggested || existing == nil {
                                Label("Matches suggestion", systemImage: "checkmark.circle.fill")
                                    .font(.caption).foregroundColor(.green)
                            } else {
                                Label("Override", systemImage: "exclamationmark.triangle")
                                    .font(.caption).foregroundColor(.orange)
                            }
                        }

                        // Accept suggestion quick button
                        if existing == nil {
                            Button("Accept Suggested Score (\(suggested.rawValue) — \(suggested.label))") {
                                var result = CFADomainResult(
                                    domainNumber: domainNumber,
                                    domainName: domainName,
                                    suggestedScore: suggested,
                                    suggestedReasons: reasons
                                )
                                result.score = suggested
                                a.cfaDomains.append(result)
                                store.update(a)
                                withAnimation { isExpanded = false }
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        // Clinician notes
                        FormField("Clinician Justification / Override Notes") {
                            PolishableTextEditor(
                                text: Binding(
                                    get: { existing?.clinicianNotes ?? "" },
                                    set: { notes in
                                        var result = existing ?? CFADomainResult(
                                            domainNumber: domainNumber,
                                            domainName: domainName,
                                            suggestedScore: suggested,
                                            suggestedReasons: reasons
                                        )
                                        result.clinicianNotes = notes
                                        if let idx = a.cfaDomains.firstIndex(where: { $0.domainName == domainName }) {
                                            a.cfaDomains[idx] = result
                                        } else {
                                            a.cfaDomains.append(result)
                                        }
                                        store.update(a)
                                    }
                                ),
                                height: 80,
                                placeholder: "Justify score or note SDOH/MH factors that influenced the decision..."
                            )
                        }
                    }
                    .padding(16)
                    .background(Color(.windowBackgroundColor).opacity(0.6))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        existing != nil ? Color.green.opacity(0.35) : Color.gray.opacity(0.18),
                        lineWidth: 1
                    )
            )
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Shared UI components (used across sections)
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Polishable Text Editor (Writing Tools button + TextEditor)
// ─────────────────────────────────────────────────────────────────────────────

/// A TextEditor with a "✦ Polish" toolbar button that triggers macOS Writing Tools.
/// Works via NSText's system service integration on macOS 15+.
/// On older macOS it still shows the button with a helpful instruction.
struct PolishableTextEditor: View {
    @Binding var text: String
    var height: CGFloat = 88
    var placeholder: String = "Enter clinical notes..."
    @State private var showPolishTip = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            // Polish button row
            HStack {
                Spacer()
                Button {
                    if #available(macOS 15.0, *) {
                        // Select all text in the focused TextEditor, then
                        // trigger Writing Tools via the system service
                        NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil)
                        // Small delay so selection registers before Writing Tools opens
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            let sel = NSSelectorFromString("showWritingTools:")
                            NSApp.sendAction(sel, to: nil, from: nil)
                        }
                    } else {
                        showPolishTip = true
                    }
                } label: {
                    Label("Polish", systemImage: "sparkles")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .tint(.purple)
                .help("Select text, then use Writing Tools to rewrite in professional nursing language")
                .popover(isPresented: $showPolishTip) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Writing Tools requires macOS 15+", systemImage: "info.circle")
                            .font(.headline)
                        Text("On this Mac, select your text and right-click → Writing Tools → Rewrite or Professional to polish the language.")
                            .font(.callout)
                            .frame(maxWidth: 280)
                    }
                    .padding()
                }
            }

            // The text editor itself — padding(4) fixes the SwiftUI top-clipping bug
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                    .frame(height: height)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )

                if text.isEmpty {
                    Text(placeholder)
                        .font(.callout)
                        .foregroundColor(.secondary.opacity(0.5))
                        .padding(.horizontal, 10)
                        .padding(.top, 10)
                        .allowsHitTesting(false)
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Date Picker Field
// A compact date picker that shows the date as a button and opens a calendar
// popover. Stores dates as "MM/dd/yyyy" strings for compatibility with all
// existing model fields.
// ─────────────────────────────────────────────────────────────────────────────

struct DatePickerField: View {
    let label: String
    @Binding var text: String
    var allowFuture: Bool = true
    var allowPast:   Bool = true
    @State private var showPicker = false
    @State private var editingText = false
    @State private var rawInput = ""
    @FocusState private var isFocused: Bool

    init(_ label: String = "", text: Binding<String>, allowFuture: Bool = true, allowPast: Bool = true) {
        self.label = label
        self._text = text
        self.allowFuture = allowFuture
        self.allowPast = allowPast
    }

    private static let df: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "MM/dd/yyyy"; return f
    }()

    private var parsedDate: Date? { Self.df.date(from: text) }

    var body: some View {
        HStack(spacing: 4) {
            // Manual text input
            TextField("MM/DD/YYYY", text: Binding(
                get: { editingText ? rawInput : text },
                set: { v in
                    rawInput = v
                    // Accept if it parses as a valid date
                    if Self.df.date(from: v) != nil { text = v }
                }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.callout)
            .frame(minWidth: 100)
            .focused($isFocused)
            .onChange(of: isFocused) { _, focused in
                if focused  { rawInput = text; editingText = true }
                else        { editingText = false; rawInput = "" }
            }

            // Calendar button
            Button {
                showPicker = true
            } label: {
                Image(systemName: "calendar")
                    .foregroundColor(.accentColor)
                    .font(.callout)
                    .padding(6)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showPicker, arrowEdge: .bottom) {
                VStack(spacing: 0) {
                    DatePicker(
                        label,
                        selection: Binding(
                            get: { parsedDate ?? Date() },
                            set: { text = Self.df.string(from: $0) }
                        ),
                        in: dateRange,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding(12)
                    Divider()
                    HStack {
                        Button("Clear") { text = ""; showPicker = false }
                            .buttonStyle(.plain).foregroundColor(.secondary)
                        Spacer()
                        Button("Today") { text = Self.df.string(from: Date()); showPicker = false }
                            .buttonStyle(.bordered)
                        Button("Done") { showPicker = false }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(12)
                }
                .frame(width: 320)
            }
        }
    }

    private var dateRange: ClosedRange<Date> {
        (allowPast ? Date.distantPast : Date())...(allowFuture ? Date.distantFuture : Date())
    }
}

// Month picker for the Monthly Check-In "Month of Contact" field
// Shows month + year (e.g. "April 2026") stored as a display string
struct MonthPickerField: View {
    @Binding var text: String     // stored as "MMMM yyyy" e.g. "April 2026"
    @State private var showPicker = false
    @State private var selectedDate = Date()

    private static let df: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    var body: some View {
        Button { showPicker = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock").foregroundColor(.accentColor).font(.callout)
                Text(text.isEmpty ? "Select month" : text)
                    .foregroundColor(text.isEmpty ? .secondary : .primary).font(.callout)
                Spacer()
                Image(systemName: "chevron.down").font(.caption2).foregroundColor(.secondary)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(Color(.textBackgroundColor)).cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showPicker, arrowEdge: .bottom) {
            VStack(spacing: 0) {
                DatePicker("Month", selection: $selectedDate, displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding(12)
                Divider()
                HStack {
                    Button("Today") {
                        selectedDate = Date()
                        text = Self.df.string(from: Date())
                        showPicker = false
                    }.buttonStyle(.bordered)
                    Spacer()
                    Button("Select") {
                        text = Self.df.string(from: selectedDate)
                        showPicker = false
                    }.buttonStyle(.borderedProminent)
                }.padding(12)
            }
            .frame(width: 320)
        }
        .onAppear {
            if let d = Self.df.date(from: text) { selectedDate = d }
        }
    }
}

struct SectionHeader: View {
    let title: String
    let icon: String
    var body: some View {
        Label(title, systemImage: icon).font(.title2).bold()
    }
}

struct FormCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .background(Color.cardBackground)
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.07), radius: 5, x: 0, y: 2)
    }
}

struct FormField<Content: View>: View {
    let label: String
    let content: Content
    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label; self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundColor(.secondary)
            content
        }
    }
}

struct CheckboxGrid: View {
    let options: [String]
    @Binding var selected: [String]
    let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(options, id: \.self) { option in
                Toggle(option, isOn: Binding(
                    get: { selected.contains(option) },
                    set: { on in
                        if on { if !selected.contains(option) { selected.append(option) } }
                        else  { selected.removeAll { $0 == option } }
                    }
                )).toggleStyle(.checkbox)
            }
        }
    }
}

struct ChecklistRow: View {
    let label: String
    let done: Bool
    var body: some View {
        HStack {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundColor(done ? .green : .secondary)
            Text(label)
            Spacer()
            Text(done ? "✓" : "–").font(.caption).foregroundColor(done ? .green : .secondary)
        }
        .padding(.vertical, 2)
    }
}

struct AssessmentStatusBadge: View {
    let status: AssessmentStatus
    var body: some View {
        Text(status.rawValue)
            .font(.caption)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(status == .finalized ? Color.green.opacity(0.15) :
                        status == .complete  ? Color.blue.opacity(0.15)  : Color.orange.opacity(0.15))
            .foregroundColor(status == .finalized ? .green :
                             status == .complete  ? .blue  : .orange)
            .cornerRadius(6)
    }
}

struct ScaleHeader: View {
    let name: String
    let description: String
    let score: Int
    let maxScore: Int
    let interpretation: String
    var body: some View {
        FormCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(name).font(.title2).bold()
                Text(description).font(.callout).foregroundColor(.secondary)
                HStack(spacing: 24) {
                    VStack {
                        Text("\(score)")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                        Text("of \(maxScore)").font(.caption).foregroundColor(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Interpretation").font(.caption).foregroundColor(.secondary)
                        Text(interpretation).font(.headline)
                    }
                    Spacer()
                }
            }
        }
    }
}
