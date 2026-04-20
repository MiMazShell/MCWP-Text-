// TrendsReportsAndReview.swift
// Participant trends, population-level reports, and care plan progress review.

import SwiftUI
import Charts

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Trends View
// ─────────────────────────────────────────────────────────────────────────────

struct ParticipantTrendsView: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID

    var participant: Participant? { store.participant(for: participantID) }

    // Build time-series data from all assessments for this participant
    var assessments: [AssessmentRecord] {
        guard let p = participant else { return [] }
        return store.assessments(for: p).sorted { $0.assessDate < $1.assessDate }
    }

    // Standalone scale records for this participant
    var standaloneScales: [StandaloneScaleRecord] {
        guard let p = participant else { return [] }
        return store.standaloneScales(for: p)
    }

    // Data point helpers
    struct DataPoint: Identifiable {
        let id = UUID()
        let label: String      // date
        let value: Double
        var source: String = ""  // "assessment" or "standalone"
    }

    func points(for keyPath: (AssessmentRecord) -> Double?, label: String = "") -> [DataPoint] {
        assessments.compactMap { a in
            guard let v = keyPath(a), v >= 0 else { return nil }
            return DataPoint(label: a.assessDate.isEmpty ? "?" : a.assessDate, value: v, source: "assessment")
        }
    }

    // Merge assessment points with standalone scale points, sorted by date
    func mergedPoints(assessment: (AssessmentRecord) -> Double?,
                      standalone: (StandaloneScaleRecord) -> Double?) -> [DataPoint] {
        var pts: [DataPoint] = []
        for a in assessments {
            if let v = assessment(a), v >= 0 {
                pts.append(DataPoint(label: a.assessDate.isEmpty ? "?" : a.assessDate, value: v, source: "assessment"))
            }
        }
        for s in standaloneScales {
            if let v = standalone(s), v >= 0 {
                pts.append(DataPoint(label: s.completedDate.isEmpty ? "?" : s.completedDate, value: v, source: "standalone"))
            }
        }
        // Sort by date, deduplicate same-date same-source
        return pts.sorted { $0.label < $1.label }
    }

    var cd4Points: [DataPoint] {
        var pts = assessments.compactMap { a -> DataPoint? in
            guard !a.hivInfo.cd4Count.isEmpty,
                  let v = Double(a.hivInfo.cd4Count.filter { $0.isNumber || $0 == "." }) else { return nil }
            return DataPoint(label: a.assessDate, value: v)
        }
        // Also pull from check-ins which now have cd4 fields
        let ciPts = store.monthlyCheckIns
            .filter { $0.participantID == participantID && !$0.cd4Count.isEmpty }
            .compactMap { c -> DataPoint? in
                guard let v = Double(c.cd4Count.filter { $0.isNumber || $0 == "." }) else { return nil }
                return DataPoint(label: c.contactDate, value: v, source: "checkin")
            }
        pts.append(contentsOf: ciPts)
        return pts.sorted { $0.label < $1.label }
    }

    var vlPoints: [DataPoint] {
        assessments.compactMap { a in
            let vl = a.hivInfo.viralLoad.lowercased()
            if vl == "undetectable" || vl == "<20" || vl == "<40" || vl == "<50" {
                return DataPoint(label: a.assessDate, value: 0)
            }
            guard !a.hivInfo.viralLoad.isEmpty,
                  let v = Double(a.hivInfo.viralLoad.filter { $0.isNumber || $0 == "." }) else { return nil }
            return DataPoint(label: a.assessDate, value: v)
        }
    }

    // Scale trend points — merged from both assessments and standalone records
    var katzPoints: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.katzCompleted ? Double(a.scales.katz.total) : nil },
            standalone: { s in s.scales.katzCompleted ? Double(s.scales.katz.total) : nil }
        )
    }
    var lawtonPoints: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.lawtonCompleted ? Double(a.scales.lawton.total) : nil },
            standalone: { s in s.scales.lawtonCompleted ? Double(s.scales.lawton.total) : nil }
        )
    }
    var phq9Points: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.phq9Completed ? Double(a.scales.phq9.total) : nil },
            standalone: { s in s.scales.phq9Completed ? Double(s.scales.phq9.total) : nil }
        )
    }
    var gad7Points: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.gad7Completed ? Double(a.scales.gad7.total) : nil },
            standalone: { s in s.scales.gad7Completed ? Double(s.scales.gad7.total) : nil }
        )
    }
    var pam13Points: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.pam13Completed ? Double(a.scales.pam13.pamScore) : nil },
            standalone: { s in s.scales.pam13Completed ? Double(s.scales.pam13.pamScore) : nil }
        )
    }
    var pcsPoints: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.sf36Completed && a.scales.sf36.pcs >= 0 ? Double(a.scales.sf36.pcs) : nil },
            standalone: { s in s.scales.sf36Completed && s.scales.sf36.pcs >= 0 ? Double(s.scales.sf36.pcs) : nil }
        )
    }
    var mcsPoints: [DataPoint] {
        mergedPoints(
            assessment: { a in a.scales.sf36Completed && a.scales.sf36.mcs >= 0 ? Double(a.scales.sf36.mcs) : nil },
            standalone: { s in s.scales.sf36Completed && s.scales.sf36.mcs >= 0 ? Double(s.scales.sf36.mcs) : nil }
        )
    }
    var cfaPoints: [DataPoint] { points { a in a.nursingCFASubtotal > 0 ? Double(a.nursingCFASubtotal) : nil } }

    // True if any scale data exists (from assessments OR standalone)
    var hasAnyScaleData: Bool {
        !katzPoints.isEmpty || !lawtonPoints.isEmpty || !phq9Points.isEmpty ||
        !gad7Points.isEmpty || !pam13Points.isEmpty || !pcsPoints.isEmpty || !cfaPoints.isEmpty
    }



    var body: some View {
        ScrollView {
            if let p = participant {
                VStack(alignment: .leading, spacing: 24) {
                    trendsHeader(p)
                    if assessments.isEmpty && standaloneScales.isEmpty {
                        ContentUnavailableView(
                            "No Scale Data Yet",
                            systemImage: "chart.line.uptrend.xyaxis",
                            description: Text("Complete scales from the participant profile or monthly check-in to see trends here.")
                        )
                    } else {
                        trendsGrid
                        scaleHistorySection
                        if !assessments.isEmpty { timelineTable }
                    }
                }
                .padding(28)
            } else {
                ContentUnavailableView("Participant not found", systemImage: "person.circle")
            }
        }
        .background(Color.pageBackground)
        .navigationTitle("Trends")
    }

    // ── Sub-views extracted to help Swift's type checker ─────────────────────

    @ViewBuilder
    private func trendsHeader(_ p: Participant) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Trends — \(p.fullName)").font(.largeTitle).bold()
                Text("Longitudinal data from \(assessments.count) assessment(s)")
                    .font(.callout).foregroundColor(.secondary)
            }
            Spacer()
            if assessments.count < 2 {
                Label("At least 2 assessments needed for trend lines", systemImage: "info.circle")
                    .font(.caption).foregroundColor(.orange)
                    .padding(8).background(Color.orange.opacity(0.08)).cornerRadius(8)
            }
        }
    }

    private var trendsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 20) {
            hivTrendCards
            functionalTrendCards
            mentalHealthTrendCards
            sf36TrendCards
        }
    }

    @ViewBuilder
    private var hivTrendCards: some View {
        if !cd4Points.isEmpty {
            TrendCard(title: "CD4 Count", unit: "cells/µL", color: .blue,
                      points: cd4Points, higherIsBetter: true,
                      referenceLines: [(200, "Low threshold"), (500, "Normal")])
        }
        if !vlPoints.isEmpty {
            TrendCard(title: "Viral Load", unit: "copies/mL", color: .red,
                      points: vlPoints, higherIsBetter: false,
                      referenceLines: [(0, "Undetectable")])
        }
        if !cfaPoints.isEmpty {
            TrendCard(title: "Nursing CFA Subtotal", unit: "pts", color: .indigo,
                      points: cfaPoints, higherIsBetter: false,
                      referenceLines: [(5, "Low acuity"), (15, "Mod acuity"), (25, "High acuity")])
        }
    }

    @ViewBuilder
    private var functionalTrendCards: some View {
        if !katzPoints.isEmpty {
            TrendCard(title: "Katz ADL", unit: "/6", color: .green,
                      points: katzPoints, higherIsBetter: true,
                      referenceLines: [(6, "Fully independent")])
        }
        if !lawtonPoints.isEmpty {
            TrendCard(title: "Lawton IADL", unit: "/8", color: .teal,
                      points: lawtonPoints, higherIsBetter: true,
                      referenceLines: [(8, "Fully independent")])
        }
        if !pam13Points.isEmpty {
            TrendCard(title: "PAM-13 (Activation)", unit: "/100", color: .orange,
                      points: pam13Points, higherIsBetter: true,
                      referenceLines: [(47, "Level 1→2"), (55, "Level 2→3"), (67, "Level 3→4")])
        }
    }

    @ViewBuilder
    private var mentalHealthTrendCards: some View {
        if !phq9Points.isEmpty {
            TrendCard(title: "PHQ-9 (Depression)", unit: "/27", color: .purple,
                      points: phq9Points, higherIsBetter: false,
                      referenceLines: [(5, "Mild"), (10, "Moderate"), (15, "Severe")])
        }
        if !gad7Points.isEmpty {
            TrendCard(title: "GAD-7 (Anxiety)", unit: "/21", color: .pink,
                      points: gad7Points, higherIsBetter: false,
                      referenceLines: [(5, "Mild"), (10, "Moderate"), (15, "Severe")])
        }
    }

    @ViewBuilder
    private var sf36TrendCards: some View {
        if !pcsPoints.isEmpty {
            TrendCard(title: "SF-36 Physical (PCS)", unit: "/100", color: .blue,
                      points: pcsPoints, higherIsBetter: true,
                      referenceLines: [(50, "Population mean")])
        }
        if !mcsPoints.isEmpty {
            TrendCard(title: "SF-36 Mental (MCS)", unit: "/100", color: .indigo,
                      points: mcsPoints, higherIsBetter: true,
                      referenceLines: [(50, "Population mean")])
        }
    }

    // ── Scale History ─────────────────────────────────────────────────────────

    @ViewBuilder
    private var scaleHistorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Scale History").font(.headline)

            let scaleGroups: [(String, String, String, [ScaleHistoryEntry])] = [
                ("PHQ-9 (Depression)",    "brain.head.profile", "purple",  phq9History),
                ("GAD-7 (Anxiety)",       "waveform.path.ecg",  "pink",    gad7History),
                ("Katz ADL",              "figure.walk",         "green",   katzHistory),
                ("Lawton IADL",           "house",               "teal",    lawtonHistory),
                ("PAM-13 (Activation)",   "person.badge.plus",  "orange",  pam13History),
                ("SF-36 PCS",             "heart.text.clipboard","blue",    pcsHistory),
                ("SF-36 MCS",             "heart.text.clipboard","indigo",  mcsHistory),
            ]

            ForEach(scaleGroups.filter { !$0.3.isEmpty }, id: \.0) { name, icon, colorName, entries in
                ScaleHistoryCard(name: name, icon: icon, colorName: colorName, entries: entries)
            }
        }
    }

    struct ScaleHistoryEntry: Identifiable {
        let id = UUID()
        let date: String
        let score: Double
        let maxScore: Double
        let interpretation: String
        let source: String  // "Assessment" or "Standalone" or "Check-In"
        let notes: String
    }

    var phq9History: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.phq9Completed {
            let t = a.scales.phq9.total
            entries.append(.init(date: a.assessDate, score: Double(t), maxScore: 27,
                interpretation: a.scales.phq9.interpretation, source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.phq9Completed {
            let t = s.scales.phq9.total
            entries.append(.init(date: s.completedDate, score: Double(t), maxScore: 27,
                interpretation: s.scales.phq9.interpretation, source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    var gad7History: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.gad7Completed {
            let t = a.scales.gad7.total
            entries.append(.init(date: a.assessDate, score: Double(t), maxScore: 21,
                interpretation: a.scales.gad7.interpretation, source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.gad7Completed {
            let t = s.scales.gad7.total
            entries.append(.init(date: s.completedDate, score: Double(t), maxScore: 21,
                interpretation: s.scales.gad7.interpretation, source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    var katzHistory: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.katzCompleted {
            let t = a.scales.katz.total
            entries.append(.init(date: a.assessDate, score: Double(t), maxScore: 6,
                interpretation: a.scales.katz.interpretation, source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.katzCompleted {
            let t = s.scales.katz.total
            entries.append(.init(date: s.completedDate, score: Double(t), maxScore: 6,
                interpretation: s.scales.katz.interpretation, source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    var lawtonHistory: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.lawtonCompleted {
            let t = a.scales.lawton.total
            entries.append(.init(date: a.assessDate, score: Double(t), maxScore: 8,
                interpretation: a.scales.lawton.interpretation, source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.lawtonCompleted {
            let t = s.scales.lawton.total
            entries.append(.init(date: s.completedDate, score: Double(t), maxScore: 8,
                interpretation: s.scales.lawton.interpretation, source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    var pam13History: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.pam13Completed {
            entries.append(.init(date: a.assessDate, score: Double(a.scales.pam13.pamScore), maxScore: 100,
                interpretation: "Level \(a.scales.pam13.activationLevel)", source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.pam13Completed {
            entries.append(.init(date: s.completedDate, score: Double(s.scales.pam13.pamScore), maxScore: 100,
                interpretation: "Level \(s.scales.pam13.activationLevel)", source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    var pcsHistory: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.sf36Completed && a.scales.sf36.pcs >= 0 {
            entries.append(.init(date: a.assessDate, score: Double(a.scales.sf36.pcs), maxScore: 100,
                interpretation: a.scales.sf36.pcs >= 50 ? "Above average" : "Below average",
                source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.sf36Completed && s.scales.sf36.pcs >= 0 {
            entries.append(.init(date: s.completedDate, score: Double(s.scales.sf36.pcs), maxScore: 100,
                interpretation: s.scales.sf36.pcs >= 50 ? "Above average" : "Below average",
                source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    var mcsHistory: [ScaleHistoryEntry] {
        var entries: [ScaleHistoryEntry] = []
        for a in assessments where a.scales.sf36Completed && a.scales.sf36.mcs >= 0 {
            entries.append(.init(date: a.assessDate, score: Double(a.scales.sf36.mcs), maxScore: 100,
                interpretation: a.scales.sf36.mcs >= 50 ? "Above average" : "Below average",
                source: "Assessment", notes: ""))
        }
        for s in standaloneScales where s.scales.sf36Completed && s.scales.sf36.mcs >= 0 {
            entries.append(.init(date: s.completedDate, score: Double(s.scales.sf36.mcs), maxScore: 100,
                interpretation: s.scales.sf36.mcs >= 50 ? "Above average" : "Below average",
                source: "Standalone", notes: s.notes))
        }
        return entries.sorted { $0.date > $1.date }
    }

    private var timelineTable: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Assessment Timeline").font(.headline)
            timelineHeader
            Divider()
            ForEach(assessments) { a in
                timelineRow(a)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 2)
    }

    private var timelineHeader: some View {
        HStack {
            Text("Date").font(.caption).bold().frame(width: 90, alignment: .leading)
            Text("Type").font(.caption).bold().frame(width: 130, alignment: .leading)
            Text("CFA").font(.caption).bold().frame(width: 45)
            Text("PHQ-9").font(.caption).bold().frame(width: 55)
            Text("GAD-7").font(.caption).bold().frame(width: 55)
            Text("Katz").font(.caption).bold().frame(width: 50)
            Text("Lawton").font(.caption).bold().frame(width: 55)
            Text("PAM").font(.caption).bold().frame(width: 50)
            Text("PCS").font(.caption).bold().frame(width: 45)
            Text("MCS").font(.caption).bold().frame(width: 45)
        }
        .foregroundColor(.secondary)
        .padding(.horizontal, 12)
    }

    private func timelineRow(_ a: AssessmentRecord) -> some View {
        HStack {
            Text(a.assessDate).font(.callout).frame(width: 90, alignment: .leading)
            Text(a.assessmentType).font(.callout).frame(width: 130, alignment: .leading).lineLimit(1)
            Text(a.nursingCFASubtotal > 0 ? "\(a.nursingCFASubtotal)" : "—").font(.callout).frame(width: 45)
            Text(a.scales.phq9Completed   ? "\(a.scales.phq9.total)"   : "—").font(.callout).frame(width: 55)
            Text(a.scales.gad7Completed   ? "\(a.scales.gad7.total)"   : "—").font(.callout).frame(width: 55)
            Text(a.scales.katzCompleted   ? "\(a.scales.katz.total)/6" : "—").font(.callout).frame(width: 50)
            Text(a.scales.lawtonCompleted ? "\(a.scales.lawton.total)/8": "—").font(.callout).frame(width: 55)
            Text(a.scales.pam13Completed  ? "\(a.scales.pam13.pamScore)": "—").font(.callout).frame(width: 50)
            Text(a.scales.sf36Completed && a.scales.sf36.pcs >= 0 ? "\(a.scales.sf36.pcs)" : "—").font(.callout).frame(width: 45)
            Text(a.scales.sf36Completed && a.scales.sf36.mcs >= 0 ? "\(a.scales.sf36.mcs)" : "—").font(.callout).frame(width: 45)
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .background(Color.cardBackground)
        .cornerRadius(6)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Trend Card with Swift Charts
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Scale History Card
// ─────────────────────────────────────────────────────────────────────────────

struct ScaleHistoryCard: View {
    let name: String
    let icon: String
    let colorName: String
    let entries: [ParticipantTrendsView.ScaleHistoryEntry]
    @State private var isExpanded = true

    var accentColor: Color {
        switch colorName {
        case "purple": return .purple; case "pink": return .pink; case "green": return .green
        case "teal": return .teal; case "orange": return .orange; case "blue": return .blue
        case "indigo": return .indigo; default: return .accentColor
        }
    }

    var latestEntry: ParticipantTrendsView.ScaleHistoryEntry? { entries.first }



    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            Button { withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() } } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon).foregroundColor(accentColor).frame(width: 24)
                    Text(name).font(.callout).bold().foregroundColor(.adaptivePrimary)
                    Spacer()
                    if let latest = latestEntry {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(Int(latest.score))/\(Int(latest.maxScore))")
                                .font(.callout.bold()).foregroundColor(accentColor)
                            Text(latest.interpretation).font(.caption2).foregroundColor(.secondary)
                        }
                        Text("·").foregroundColor(.secondary)
                        Text("\(entries.count) result(s)").font(.caption2).foregroundColor(.secondary)
                    }
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary).font(.caption)
                }
                .padding(14)
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()
                VStack(spacing: 0) {
                    ForEach(entries.indices, id: \.self) { idx in
                        let entry = entries[idx]
                        HStack(spacing: 12) {
                            // Date
                            Text(entry.date).font(.caption.monospacedDigit())
                                .foregroundColor(.secondary).frame(width: 80, alignment: .leading)

                            // Score badge
                            Text("\(Int(entry.score))/\(Int(entry.maxScore))")
                                .font(.callout.bold()).foregroundColor(accentColor)
                                .frame(width: 56, alignment: .center)
                                .padding(.vertical, 3).padding(.horizontal, 6)
                                .background(accentColor.opacity(0.1)).cornerRadius(6)

                            // Interpretation
                            Text(entry.interpretation).font(.caption).foregroundColor(.secondary)

                            Spacer()

                            // Source badge
                            Text(entry.source)
                                .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                                .background(entry.source == "Assessment" ? Color.blue.opacity(0.1) : Color.orange.opacity(0.1))
                                .foregroundColor(entry.source == "Assessment" ? .blue : .orange)
                                .cornerRadius(4)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Color.cardBackground)

                        if idx < entries.count - 1 { Divider() }
                    }
                }
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 1)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accentColor.opacity(0.2), lineWidth: 1))
    }
}

struct TrendCard: View {
    let title: String
    let unit: String
    let color: Color
    let points: [ParticipantTrendsView.DataPoint]
    let higherIsBetter: Bool
    let referenceLines: [(Double, String)]   // value, label

    var latestValue: Double? { points.last?.value }
    var previousValue: Double? { points.dropLast().last?.value }
    var trend: String? {
        guard let l = latestValue, let p = previousValue else { return nil }
        if l > p { return higherIsBetter ? "↑ Improving" : "↑ Worsening" }
        if l < p { return higherIsBetter ? "↓ Worsening" : "↓ Improving" }
        return "→ Stable"
    }
    var trendColor: Color {
        guard let t = trend else { return .secondary }
        if t.contains("Improving") { return .green }
        if t.contains("Worsening") { return .red }
        return .secondary
    }



    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Title + trend
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let l = latestValue {
                        Text("Latest: \(l == 0 ? "Undetectable" : String(format: l.truncatingRemainder(dividingBy: 1) == 0 ? "%.0f" : "%.1f", l)) \(unit)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                if let t = trend {
                    Text(t).font(.caption).bold().foregroundColor(trendColor)
                }
            }

            if points.count == 1 {
                // Single point — show as badge, not a line
                HStack(spacing: 12) {
                    Text(points[0].label).font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Text(points[0].value == 0 ? "Undetectable" : String(format: "%.0f", points[0].value))
                        .font(.title2).bold().foregroundColor(color)
                    Text(unit).font(.caption).foregroundColor(.secondary)
                }
                Text("Add more assessments to see a trend line.")
                    .font(.caption2).foregroundColor(.secondary)
            } else {
                // Line chart
                Chart {
                    // Reference lines
                    ForEach(referenceLines, id: \.1) { val, label in
                        RuleMark(y: .value("Ref", val))
                            .foregroundStyle(Color.gray.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            .annotation(position: .trailing) {
                                Text(label).font(.system(size: 8)).foregroundColor(.secondary)
                            }
                    }
                    // Data line
                    ForEach(points) { pt in
                        LineMark(
                            x: .value("Date", pt.label),
                            y: .value(title, pt.value)
                        )
                        .foregroundStyle(color)
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Date", pt.label),
                            y: .value(title, pt.value)
                        )
                        .foregroundStyle(color)
                        .symbolSize(40)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic) { _ in
                        AxisValueLabel().font(.system(size: 9))
                    }
                }
                .chartYAxis {
                    AxisMarks { v in
                        AxisGridLine()
                        AxisValueLabel().font(.system(size: 9))
                    }
                }
                .frame(height: 140)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 2)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Population Reports View
// ─────────────────────────────────────────────────────────────────────────────


struct PopulationReportsView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?

    @State private var selectedReport: ReportType = .cfaScore
    @State private var cfaThreshold: Double = 20
    @State private var phq9Threshold: Double = 10
    @State private var gad7Threshold: Double = 10
    @State private var vlMonthsOld: Double = 6
    @State private var cd4Threshold: Double = 200
    @State private var katzThreshold: Double = 4
    @State private var selectedProximityParticipantID: UUID? = nil

    enum ReportType: String, CaseIterable, Identifiable {
        var id: String { rawValue }
        case cfaScore            = "CFA Score Filter"
        case carePlanDue         = "Care Plan Reviews Due This or Next Month"
        case reassessmentDue     = "Reassessments Due This or Next Month"
        case monthlyContactNeeded = "Monthly Contact Needed This Month"
        case calFreshExpiring   = "CalFresh Expiring or Expired"
        case participantTasks    = "Outstanding Tasks Assigned to Participant"
        case staffTasks          = "Outstanding Tasks Assigned to Me"
        case nearbyParticipants  = "Participants Living Near Selected Participant"
        case vlOutdated          = "Viral Load Older Than X Months"
        case cd4Low              = "Low CD4 Count"
        case notSuppressed       = "Not Virally Suppressed"
        case depression          = "PHQ-9 ≥ Threshold"
        case anxiety             = "GAD-7 ≥ Threshold"
        case katzImpaired        = "Katz ADL ≤ Threshold"
        case noCheckInRecent     = "No Check-In in 30+ Days"
        case noAssessment        = "No Assessment on File"
    }

    struct ReportRow: Identifiable {
        let id = UUID()
        let participant: Participant
        let detail: String
        var highlight: Bool = false
    }

    struct MonthlyCount: Identifiable {
        let id = UUID()
        let monthLabel: String
        let count: Int
    }

    private let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM/dd/yyyy"
        return f
    }()

    private let monthLabelFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM yyyy"
        return f
    }()

    var results: [ReportRow] {
        let ps = store.activeParticipants
        switch selectedReport {
        case .cfaScore:        return reportCFAScore(ps)
        case .carePlanDue:     return reportCarePlanDue(ps)
        case .reassessmentDue: return reportReassessmentDue(ps)
        case .monthlyContactNeeded: return reportMonthlyContactNeeded(ps)
        case .calFreshExpiring: return reportCalFreshExpiring(ps)
        case .participantTasks:return reportOutstandingTasks(ps, assignee: .participant)
        case .staffTasks:      return reportOutstandingTasks(ps, assignee: .staff)
        case .nearbyParticipants:return reportNearbyParticipants(ps)
        case .vlOutdated:      return reportVLOutdated(ps)
        case .cd4Low:          return reportCD4Low(ps)
        case .notSuppressed:   return reportNotSuppressed(ps)
        case .depression:      return reportDepression(ps)
        case .anxiety:         return reportAnxiety(ps)
        case .katzImpaired:    return reportKatzImpaired(ps)
        case .noCheckInRecent: return reportNoCheckIn(ps)
        case .noAssessment:    return reportNoAssessment(ps)
        }
    }

    private func parseDate(_ raw: String) -> Date? {
        shortDateFormatter.date(from: raw)
    }

    private func latestAssessmentAnchor(for participant: Participant) -> AssessmentRecord? {
        store.assessments(for: participant)
            .filter { !$0.assessDate.isEmpty && ($0.assessmentType == "Initial Assessment" || $0.assessmentType == "Annual Reassessment") }
            .sorted {
                (parseDate($0.assessDate) ?? .distantPast) > (parseDate($1.assessDate) ?? .distantPast)
            }
            .first
    }

    private func nextCarePlanReviewDueDate(for participant: Participant) -> Date? {
        guard let anchor = latestAssessmentAnchor(for: participant),
              let anchorDate = parseDate(anchor.assessDate) else { return nil }
        let cal = Calendar.current
        var due = anchorDate
        let today = Date()
        while due < cal.startOfDay(for: today) {
            guard let next = cal.date(byAdding: .month, value: 3, to: due) else { break }
            due = next
        }
        return due
    }

    private func nextReassessmentDueDate(for participant: Participant) -> Date? {
        guard let anchor = latestAssessmentAnchor(for: participant),
              let anchorDate = parseDate(anchor.assessDate) else { return nil }
        return Calendar.current.date(byAdding: .day, value: 364, to: anchorDate)
    }

    private func isDateInCurrentOrNextMonth(_ date: Date) -> Bool {
        let cal = Calendar.current
        let today = Date()
        guard let nextMonth = cal.date(byAdding: .month, value: 1, to: today) else { return false }
        return cal.isDate(date, equalTo: today, toGranularity: .month) ||
               cal.isDate(date, equalTo: nextMonth, toGranularity: .month)
    }

    private func isDateInCurrentMonth(_ date: Date) -> Bool {
        Calendar.current.isDate(date, equalTo: Date(), toGranularity: .month)
    }

    private func monthDistribution(for dates: [Date]) -> [MonthlyCount] {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
        return (0..<12).map { offset in
            let monthStart = cal.date(byAdding: .month, value: offset, to: start) ?? start
            let count = dates.filter { cal.isDate($0, equalTo: monthStart, toGranularity: .month) }.count
            return MonthlyCount(monthLabel: monthLabelFormatter.string(from: monthStart), count: count)
        }
    }

    private var supplementalCounts: [MonthlyCount] {
        let ps = store.activeParticipants
        switch selectedReport {
        case .carePlanDue:
            return monthDistribution(for: ps.compactMap { nextCarePlanReviewDueDate(for: $0) })
        case .reassessmentDue:
            return monthDistribution(for: ps.compactMap { nextReassessmentDueDate(for: $0) })
        default:
            return []
        }
    }

    private func reportCFAScore(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            let latest = store.assessments(for: p)
                .filter { $0.nursingCFASubtotal > 0 }
                .sorted { (parseDate($0.assessDate) ?? .distantPast) > (parseDate($1.assessDate) ?? .distantPast) }
                .first
            guard let a = latest, a.nursingCFASubtotal >= Int(cfaThreshold) else { return nil }
            return ReportRow(participant: p, detail: "CFA Nursing Subtotal: \(a.nursingCFASubtotal) (as of \(a.assessDate))")
        }
        .sorted { $0.detail < $1.detail }
    }

    private func reportCarePlanDue(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard let due = nextCarePlanReviewDueDate(for: p), isDateInCurrentOrNextMonth(due) else { return nil }
            let dueString = shortDateFormatter.string(from: due)
            let anchor = latestAssessmentAnchor(for: p)
            let anchorText = anchor.map { "Anchor assessment: \($0.assessmentType) on \($0.assessDate)" } ?? ""
            let overdue = due < Calendar.current.startOfDay(for: Date())
            return ReportRow(participant: p, detail: "Next care plan review due \(dueString). \(anchorText)", highlight: overdue)
        }
        .sorted { (parseDate($0.detail.components(separatedBy: " ").dropFirst(4).first ?? "") ?? .distantFuture) < (parseDate($1.detail.components(separatedBy: " ").dropFirst(4).first ?? "") ?? .distantFuture) }
    }

    private func reportReassessmentDue(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard let due = nextReassessmentDueDate(for: p), isDateInCurrentOrNextMonth(due) else { return nil }
            let dueString = shortDateFormatter.string(from: due)
            let anchor = latestAssessmentAnchor(for: p)
            let anchorText = anchor.map { "Last \($0.assessmentType.lowercased()) was \($0.assessDate)" } ?? ""
            let overdue = due < Calendar.current.startOfDay(for: Date())
            return ReportRow(participant: p, detail: "Reassessment due \(dueString). \(anchorText)", highlight: overdue)
        }
        .sorted { $0.detail < $1.detail }
    }

    private func hasFinalizedMonthlyContactThisMonth(for participant: Participant) -> Bool {
        store.checkIns(for: participant)
            .contains { checkIn in
                guard checkIn.isFinalized, let d = parseDate(checkIn.contactDate) else { return false }
                return isDateInCurrentMonth(d)
            }
    }

    private func reportMonthlyContactNeeded(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            let carePlanDueThisMonth = nextCarePlanReviewDueDate(for: p).map(isDateInCurrentMonth) ?? false
            let reassessmentDueThisMonth = nextReassessmentDueDate(for: p).map(isDateInCurrentMonth) ?? false
            guard !carePlanDueThisMonth, !reassessmentDueThisMonth else { return nil }
            guard !hasFinalizedMonthlyContactThisMonth(for: p) else { return nil }

            if let inProgress = store.inProgressCheckIn(for: p.id) {
                let detailDate = inProgress.contactDate.isEmpty ? "In progress" : inProgress.contactDate
                return ReportRow(participant: p, detail: "Monthly contact needed this month. In-progress note dated \(detailDate).")
            } else {
                return ReportRow(participant: p, detail: "Monthly contact needed this month. No finalized monthly contact on file for the current month.")
            }
        }
        .sorted { $0.participant.fullName.localizedCaseInsensitiveCompare($1.participant.fullName) == .orderedAscending }
    }


    private func reportCalFreshExpiring(_ ps: [Participant]) -> [ReportRow] {
        let cal = Calendar.current
        let now = Date()
        let startOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now

        func parseExpiry(_ raw: String) -> Date? {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if let d = parseDate(trimmed) { return d }
            let full = DateFormatter(); full.dateStyle = .full
            return full.date(from: trimmed)
        }

        return ps.compactMap { p in
            guard let expiry = parseExpiry(p.calFreshExpireDate) else { return nil }
            let expired = expiry < startOfMonth
            let thisMonth = cal.isDate(expiry, equalTo: now, toGranularity: .month)
            guard expired || thisMonth else { return nil }

            let expiryText = shortDateFormatter.string(from: expiry)
            var detail = expired ? "CalFresh expired on \(expiryText)." : "CalFresh expires this month on \(expiryText)."
            if !p.calFreshAwardAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                detail += " Award: \(p.calFreshAwardAmount)."
            }
            if !p.transportationSupport.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               p.transportationSupport != "None" {
                detail += " Transportation support: \(p.transportationSupport)."
            }
            return ReportRow(participant: p, detail: detail, highlight: expired)
        }
        .sorted {
            let l = parseDate($0.participant.calFreshExpireDate) ?? .distantFuture
            let r = parseDate($1.participant.calFreshExpireDate) ?? .distantFuture
            return l < r
        }
    }

    private func normalizedAddressTokens(_ address: String) -> [String] {
        address
            .lowercased()
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .split(separator: " ")
            .map(String.init)
    }

    private func zipCode(from address: String) -> String? {
        let pattern = #"\b\d{5}(?:-\d{4})?\b"#
        if let range = address.range(of: pattern, options: .regularExpression) {
            return String(address[range])
        }
        return nil
    }

    private func cityStateKey(from address: String) -> String {
        let tokens = normalizedAddressTokens(address)
        guard tokens.count >= 2 else { return address.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
        let suffix = tokens.suffix(3)
        return suffix.joined(separator: " ")
    }

    private func selectedProximityParticipant(_ ps: [Participant]) -> Participant? {
        if let id = selectedProximityParticipantID, let found = ps.first(where: { $0.id == id }) { return found }
        return ps.first(where: { !$0.homeAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }

    private func reportNearbyParticipants(_ ps: [Participant]) -> [ReportRow] {
        guard let anchor = selectedProximityParticipant(ps) else { return [] }
        let anchorAddress = anchor.homeAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !anchorAddress.isEmpty else { return [] }

        let anchorZip = zipCode(from: anchorAddress)
        let anchorCity = cityStateKey(from: anchorAddress)

        return ps.compactMap { p in
            guard p.id != anchor.id else { return nil }
            let otherAddress = p.homeAddress.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !otherAddress.isEmpty else { return nil }

            let otherZip = zipCode(from: otherAddress)
            let otherCity = cityStateKey(from: otherAddress)

            if let anchorZip, let otherZip, anchorZip == otherZip {
                return ReportRow(participant: p, detail: "Shares ZIP code \(anchorZip) with \(anchor.fullName). \(otherAddress)")
            }
            if !anchorCity.isEmpty && anchorCity == otherCity {
                return ReportRow(participant: p, detail: "Appears to be in the same city/area as \(anchor.fullName). \(otherAddress)")
            }
            return nil
        }
        .sorted { lhs, rhs in
            lhs.participant.fullName.localizedCaseInsensitiveCompare(rhs.participant.fullName) == .orderedAscending
        }
    }

    private func reportOutstandingTasks(_ ps: [Participant], assignee: ParticipantTaskAssignee) -> [ReportRow] {
        ps.flatMap { p in
            store.tasks(for: p.id)
                .filter { $0.status != .completed && $0.assignedTo == assignee }
                .map { task in
                    let overdue = (parseDate(task.dueDate) ?? .distantFuture) < Calendar.current.startOfDay(for: Date())
                    let statusText = task.status.rawValue
                    let dueText = task.dueDate.isEmpty ? "No due date" : "Due \(task.dueDate)"
                    return ReportRow(participant: p, detail: "\(task.title) — \(statusText). \(dueText)", highlight: overdue)
                }
        }
        .sorted { lhs, rhs in
            let lDateString = lhs.detail.components(separatedBy: "Due ").last ?? ""
            let rDateString = rhs.detail.components(separatedBy: "Due ").last ?? ""
            return (parseDate(String(lDateString.prefix(10))) ?? .distantFuture) < (parseDate(String(rDateString.prefix(10))) ?? .distantFuture)
        }
    }

    private func reportVLOutdated(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            let vlDate = store.assessments(for: p).first(where: { !$0.hivInfo.viralLoadDate.isEmpty })?.hivInfo.viralLoadDate ?? ""
            if vlDate.isEmpty { return ReportRow(participant: p, detail: "No viral load date recorded") }
            guard let d = parseDate(vlDate) else {
                return ReportRow(participant: p, detail: "VL date: \(vlDate) (format unclear)")
            }
            let months = Calendar.current.dateComponents([.month], from: d, to: Date()).month ?? 0
            guard months >= Int(vlMonthsOld) else { return nil }
            return ReportRow(participant: p, detail: "VL from \(vlDate) — \(months) months ago")
        }
    }

    private func reportCD4Low(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard let cd4Str = store.assessments(for: p).first?.hivInfo.cd4Count,
                  !cd4Str.isEmpty,
                  let cd4 = Double(cd4Str.filter { $0.isNumber || $0 == "." }),
                  cd4 < cd4Threshold else { return nil }
            return ReportRow(participant: p, detail: "CD4: \(cd4Str) cells/µL")
        }
    }

    private func reportNotSuppressed(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard p.virallySuppressed == "No" else { return nil }
            return ReportRow(participant: p, detail: "VL: \(p.viralLoad.isEmpty ? "Not recorded" : p.viralLoad)")
        }
    }

    private func reportDepression(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard let a = store.assessments(for: p).first(where: { $0.scales.phq9Completed }),
                  Double(a.scales.phq9.total) >= phq9Threshold else { return nil }
            return ReportRow(participant: p, detail: "PHQ-9: \(a.scales.phq9.total)/27 — \(a.scales.phq9.interpretation) (as of \(a.assessDate))")
        }
    }

    private func reportAnxiety(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard let a = store.assessments(for: p).first(where: { $0.scales.gad7Completed }),
                  Double(a.scales.gad7.total) >= gad7Threshold else { return nil }
            return ReportRow(participant: p, detail: "GAD-7: \(a.scales.gad7.total)/21 — \(a.scales.gad7.interpretation) (as of \(a.assessDate))")
        }
    }

    private func reportKatzImpaired(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            guard let a = store.assessments(for: p).first(where: { $0.scales.katzCompleted }),
                  Double(a.scales.katz.total) <= katzThreshold else { return nil }
            return ReportRow(participant: p, detail: "Katz: \(a.scales.katz.total)/6 — \(a.scales.katz.interpretation)")
        }
    }

    private func reportNoCheckIn(_ ps: [Participant]) -> [ReportRow] {
        let cutoff = Date().addingTimeInterval(-30 * 86400)
        return ps.compactMap { p in
            guard let c = store.checkIns(for: p).first else {
                return ReportRow(participant: p, detail: "No check-ins on record")
            }
            guard let d = parseDate(c.contactDate), d <= cutoff else { return nil }
            let days = Calendar.current.dateComponents([.day], from: d, to: Date()).day ?? 0
            return ReportRow(participant: p, detail: "Last check-in: \(c.contactDate) (\(days) days ago)")
        }
    }

    private func reportNoAssessment(_ ps: [Participant]) -> [ReportRow] {
        ps.compactMap { p in
            store.assessments(for: p).isEmpty ? ReportRow(participant: p, detail: "No assessments on file") : nil
        }
    }


    private func openParticipantFromReport(_ row: ReportRow) {
        switch selectedReport {
        case .carePlanDue:
            if let existing = store.inProgressReview(for: row.participant.id) {
                selection = .storedReview(existing.id)
            } else {
                let existingPlans = store.carePlans(for: row.participant)
                let carePlan = existingPlans.first ?? store.newCarePlan(for: row.participant)
                let review = store.newCarePlanReview(for: row.participant, carePlan: carePlan)
                selection = .storedReview(review.id)
            }
        case .reassessmentDue:
            if let existing = store.inProgressAssessment(for: row.participant.id) {
                selection = .assessment(existing.id)
            } else {
                var assessment = store.newAssessment(for: row.participant)
                assessment.assessmentType = "Annual Reassessment"
                store.update(assessment)
                selection = .assessment(assessment.id)
            }
        default:
            selection = .participant(row.participant.id)
        }
    }

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Report Type").font(.headline).padding(16)
                Divider()
                List(ReportType.allCases, selection: Binding(
                    get: { selectedReport },
                    set: { if let r = $0 { selectedReport = r } }
                )) { rt in
                    Text(rt.rawValue).tag(rt)
                }
                .listStyle(.sidebar)
            }
            .frame(width: 280)

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(selectedReport.rawValue).font(.title2).bold()
                        Spacer()
                        Text("\(results.count) of \(store.activeParticipants.count) participants")
                            .font(.caption).foregroundColor(.secondary)
                    }

                    switch selectedReport {
                    case .cfaScore:
                        HStack {
                            Text("CFA Nursing subtotal ≥").font(.callout)
                            Slider(value: $cfaThreshold, in: 5...55, step: 1)
                            Text("\(Int(cfaThreshold))").font(.callout).bold().frame(width: 36)
                        }
                    case .depression:
                        HStack {
                            Text("PHQ-9 score ≥").font(.callout)
                            Slider(value: $phq9Threshold, in: 1...27, step: 1)
                            Text("\(Int(phq9Threshold))").font(.callout).bold().frame(width: 30)
                        }
                    case .anxiety:
                        HStack {
                            Text("GAD-7 score ≥").font(.callout)
                            Slider(value: $gad7Threshold, in: 1...21, step: 1)
                            Text("\(Int(gad7Threshold))").font(.callout).bold().frame(width: 30)
                        }
                    case .vlOutdated:
                        HStack {
                            Text("Viral load older than").font(.callout)
                            Slider(value: $vlMonthsOld, in: 1...24, step: 1)
                            Text("\(Int(vlMonthsOld)) months").font(.callout).bold().frame(width: 80)
                        }
                    case .cd4Low:
                        HStack {
                            Text("CD4 count <").font(.callout)
                            Slider(value: $cd4Threshold, in: 50...500, step: 50)
                            Text("\(Int(cd4Threshold)) cells/µL").font(.callout).bold().frame(width: 100)
                        }
                    case .katzImpaired:
                        HStack {
                            Text("Katz ADL score ≤").font(.callout)
                            Slider(value: $katzThreshold, in: 0...5, step: 1)
                            Text("\(Int(katzThreshold))/6").font(.callout).bold().frame(width: 42)
                        }
                    case .nearbyParticipants:
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Select a participant to find other participants with a nearby home address.")
                                .font(.callout)
                            Picker("Reference Participant", selection: Binding(
                                get: { selectedProximityParticipantID ?? selectedProximityParticipant(store.activeParticipants)?.id },
                                set: { selectedProximityParticipantID = $0 }
                            )) {
                                ForEach(store.activeParticipants.filter { !$0.homeAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { participant in
                                    Text(participant.fullName).tag(Optional(participant.id))
                                }
                            }
                            .pickerStyle(.menu)
                            if let anchor = selectedProximityParticipant(store.activeParticipants) {
                                Text("Reference address: \(anchor.homeAddress)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else {
                                Text("No participants have a home address on file yet.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    default:
                        EmptyView()
                    }

                    if !supplementalCounts.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(selectedReport == .carePlanDue ? "Care Plan Reviews Due Over Next 12 Months" : "Reassessments Due Over Next 12 Months")
                                .font(.headline)
                            Text("Total due in next 12 months: \(supplementalCounts.reduce(0) { $0 + $1.count })")
                                .font(.caption).foregroundColor(.secondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                                ForEach(supplementalCounts) { item in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.monthLabel).font(.caption).foregroundColor(.secondary)
                                        Text("\(item.count)").font(.title3).bold()
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                                    .background(Color.pageBackground)
                                    .cornerRadius(10)
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.pageBackground)
                        .cornerRadius(12)
                    }
                }
                .padding(20)
                .background(Color.cardBackground)
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)

                Divider()

                if results.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 48)).foregroundColor(.green.opacity(0.5))
                        Text("No participants match this report")
                            .font(.title3).foregroundColor(.secondary)
                        Text("No current matches were found with the selected criteria.")
                            .font(.callout).foregroundColor(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(results) { row in
                                Button {
                                    openParticipantFromReport(row)
                                } label: {
                                    HStack(spacing: 14) {
                                        ZStack {
                                            Circle().fill((row.highlight ? Color.red : Color.accentColor).opacity(0.12))
                                                .frame(width: 44, height: 44)
                                            Text(row.participant.fullName.prefix(2).uppercased())
                                                .font(.callout).bold().foregroundColor(row.highlight ? .red : .accentColor)
                                        }
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 8) {
                                                Text(row.participant.fullName).font(.headline)
                                                if row.highlight {
                                                    Text("OVERDUE")
                                                        .font(.caption2).bold()
                                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                                        .background(Color.red.opacity(0.14)).foregroundColor(.red)
                                                        .cornerRadius(6)
                                                }
                                            }
                                            if !row.participant.mediCalID.isEmpty {
                                                Text("ID: \(row.participant.mediCalID)")
                                                    .font(.caption2).foregroundColor(.secondary)
                                            }
                                            Text(row.detail)
                                                .font(.caption)
                                                .foregroundColor(row.highlight ? .red : .orange)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    .padding(14)
                                    .background(Color.cardBackground)
                                    .cornerRadius(12)
                                    .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 1)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }
                    .background(Color.pageBackground)
                }
            }
        }
        .navigationTitle("Population Reports")
        .onAppear {
            if selectedProximityParticipantID == nil {
                selectedProximityParticipantID = store.activeParticipants.first(where: { !$0.homeAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.id
            }
        }
    }
}
// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Care Plan Review View
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Stored Care Plan Review View (persistent document)
// ─────────────────────────────────────────────────────────────────────────────

struct StoredCarePlanReviewView: View {
    @EnvironmentObject var store: AppStore
    let reviewID: UUID
    @State private var showExport = false
    @State private var exportText = ""

    var review: CarePlanReview? { store.carePlanReview(for: reviewID) }
    var participant: Participant? {
        guard let r = review else { return nil }
        return store.participant(for: r.participantID)
    }
    var carePlan: CarePlan? {
        guard let r = review else { return nil }
        return store.carePlans.first { $0.id == r.carePlanID && !$0.isDeleted }
    }



    var body: some View {
        if let review = review {
            reviewBody(review: review)
        } else {
            ContentUnavailableView("Review not found", systemImage: "doc.text.magnifyingglass")
        }
    }

    @ViewBuilder
    private func reviewBody(review: CarePlanReview) -> some View {
        VStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 20) {

            // ── Header ────────────────────────────────────────────────
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Image(systemName: "doc.text.fill")
                            .foregroundColor(.teal).font(.title2)
                        Text("Care Plan Progress Review")
                            .font(.largeTitle).bold()
                    }
                    if let p = participant {
                        Text(p.fullName).font(.title3).foregroundColor(.secondary)
                    }
                    if let cp = carePlan {
                        Text("Plan started: \(cp.planStartDate)")
                            .font(.callout).foregroundColor(.secondary)
                    }
                }
                Spacer()
                HStack(spacing: 10) {
                    // Summary badges
                    if review.resolvedCount > 0 {
                        Label("\(review.resolvedCount) resolved", systemImage: "checkmark.circle.fill")
                            .font(.caption).bold()
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Color.green.opacity(0.12)).foregroundColor(.green)
                            .cornerRadius(8)
                    }
                    if review.activeCount > 0 {
                        Label("\(review.activeCount) active", systemImage: "circle.fill")
                            .font(.caption).bold()
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Color.orange.opacity(0.12)).foregroundColor(.orange)
                            .cornerRadius(8)
                    }
                    if review.isFinalized {
                        Label("Finalized", systemImage: "lock.fill")
                            .font(.caption).bold()
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Color.green.opacity(0.12)).foregroundColor(.green)
                            .cornerRadius(8)
                    }
                    Button {
                        exportText = buildExport(review: review)
                        showExport = true
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                    Button(role: .destructive) {
                        store.delete(review)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .disabled(review.isFinalized)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // ── Review info ───────────────────────────────────────────
                    FormCard {
                    HStack(spacing: 12) {
                        FormField("Review Date") {
                            DatePickerField("", text: Binding(
                                get: { review.reviewDate },
                                set: { v in var r = review; r.reviewDate = v; DispatchQueue.main.async { store.update(r) } }
                            ))
                        }
                        FormField("Reviewer (RN)") {
                            TextField("Name", text: Binding(
                                get: { review.reviewerName },
                                set: { v in var r = review; r.reviewerName = v; DispatchQueue.main.async { store.update(r) } }
                            )).textFieldStyle(.roundedBorder)
                        }
                        FormField("Next Review Date") {
                            DatePickerField("", text: Binding(
                                get: { review.nextReviewDate },
                                set: { v in var r = review; r.nextReviewDate = v; DispatchQueue.main.async { store.update(r) } }
                            ))
                        }
                    }
                }

                // ── Overall notes ─────────────────────────────────────────
                FormCard {
                    FormField("Overall Progress Notes") {
                        PolishableTextEditor(
                            text: Binding(
                                get: { review.overallNotes },
                                set: { v in var r = review; r.overallNotes = v; DispatchQueue.main.async { store.update(r) } }
                            ),
                            height: 100,
                            placeholder: "Summarize overall progress, barriers, achievements, and care plan trajectory..."
                        )
                    }
                }

                // ── Active Diagnoses ──────────────────────────────────────
                ActiveDiagnosisPanel(participantID: review.participantID)

                // ── Medications ───────────────────────────────────────────
                MedicationPanel(participantID: review.participantID)

                // ── Per-problem reviews ───────────────────────────────────
                HStack {
                    Text("Problem Reviews (\(review.problemReviews.count))").font(.headline)
                    Spacer()
                    if let cp = carePlan {
                        Menu {
                            let existingIDs = Set(review.problemReviews.map { $0.problemID })
                            ForEach(cp.problems.filter { ($0.status == .active || $0.status == .ongoing) && !existingIDs.contains($0.id) }) { problem in
                                Button(problem.title) {
                                    var r = review
                                    r.problemReviews.append(CarePlanReview.ProblemReview(
                                        problemID: problem.id,
                                        problemTitle: problem.title,
                                        previousStatus: problem.status,
                                        newStatus: problem.status,
                                        priorityRawValue: ProblemPriorityLevel.moderate.rawValue,
                                        progressRawValue: ProblemProgressLevel.limited.rawValue
                                    ))
                                    DispatchQueue.main.async { store.update(r) }
                                }
                            }
                        } label: {
                            Label("Add Problem", systemImage: "plus.circle")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if review.problemReviews.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle").font(.largeTitle).foregroundColor(.secondary.opacity(0.4))
                        Text("No active problems were found when this review was created.")
                            .foregroundColor(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(32)
                } else {
                    ForEach(review.problemReviews.indices, id: \.self) { idx in
                        StoredProblemReviewCard(
                            problemReview: Binding(
                                get: { review.problemReviews[idx] },
                                set: { updated in
                                    var r = review
                                    r.problemReviews[idx] = updated
                                    DispatchQueue.main.async { store.update(r) }
                                }
                            ),
                            participantID: review.participantID
                        )
                    }
                }

                Spacer(minLength: 40)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 28)
            }
            .disabled(review.isFinalized)
            .overlay {
                if review.isFinalized {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { }
                }
            }
        }
        .background(Color.pageBackground)
        .navigationTitle(review.reviewDate.isEmpty ? "Care Plan Review" : "Review — \(review.reviewDate)")
        .sheet(isPresented: $showExport) {
            NavigationStack {
                VStack {
                    TextEditor(text: $exportText)
                        .font(.system(.body, design: .monospaced)).padding(8)
                    HStack {
                        Button("Copy") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(exportText, forType: .string)
                        }.buttonStyle(.bordered)
                        Spacer()
                        Button("Done") { showExport = false }
                    }.padding()
                }
                .navigationTitle("Export Care Plan Review")
                .onAppear {
                    exportText = buildExport(review: review)
                }
            }
            .frame(minWidth: 640, minHeight: 500)
        }

        FinalizeBar(
            recordType: .review,
            isFinalized: review.isFinalized,
            finalizedAt: review.finalizedAt,
            finalizedBy: review.finalizedBy,
            nurseNameBinding: nil,
            onFinalize: {
                store.finalizeReview(review, by: review.reviewerName)
            },
            onUnfinalize: {
                store.unfinalizeReview(review)
            }
        )
        }   // end outer VStack
    }

    private func buildExport(review: CarePlanReview) -> String {
        var lines = [String]()
        let W = String(repeating: "═", count: 72)
        let D = String(repeating: "─", count: 72)
        lines += [W, "MEDI-CAL AIDS WAIVER PROGRAM", "CARE PLAN PROGRESS REVIEW", W, ""]
        if let p = participant { lines.append("Participant:    \(p.fullName)") }
        lines += [
            "Review Date:    \(review.reviewDate)",
            "Reviewer (RN):  \(review.reviewerName)",
            "Next Review:    \(review.nextReviewDate)",
            ""
        ]
        if !review.overallNotes.isEmpty {
            lines += ["OVERALL PROGRESS:", review.overallNotes, ""]
        }
        lines += [D, "PROBLEM-BY-PROBLEM REVIEW", D]
        for pr in review.problemReviews {
            lines += ["", "[\(pr.newStatus.rawValue)] \(pr.problemTitle)"]
            if pr.previousStatus != pr.newStatus {
                lines.append("  Status change: \(pr.previousStatus.rawValue) → \(pr.newStatus.rawValue)")
            }
            if pr.deferred       { lines.append("  ⏸ Deferred to next contact") }
            if pr.addressedAbove { lines.append("  ✓ Addressed in overall notes above") }
            lines.append("  Priority: \(pr.priority.label)  •  Progress Scale: \(pr.progress.label)")
            if !pr.progressNote.isEmpty { lines.append("  Progress: \(pr.progressNote)") }
        }
        let resolved = review.problemReviews.filter { $0.newStatus == .resolved }.count
        let active   = review.problemReviews.filter { $0.newStatus == .active || $0.newStatus == .ongoing }.count
        lines += ["", D,
                  "Summary: \(resolved) resolved  •  \(active) active/ongoing"]

        // Medication list
        if let p = participant {
            let meds = p.medications.filter { $0.isActive }
            if !meds.isEmpty {
                lines += ["", D, "CURRENT MEDICATIONS (\(meds.count))", D]
                for m in meds {
                    var line = "  • \(m.name)"
                    if !m.dose.isEmpty      { line += " \(m.dose)" }
                    if !m.frequency.isEmpty { line += " — \(m.frequency)" }
                    if !m.route.isEmpty     { line += " (\(m.route))" }
                    if m.isART              { line += " [ART]" }
                    lines.append(line)
                }
            }
        }

        lines += ["", "Document generated: \(Date())", D]
        return lines.joined(separator: "\n")
    }
}

struct StoredProblemReviewCard: View {
    @Binding var problemReview: CarePlanReview.ProblemReview
    let participantID: UUID
    @State private var isExpanded = true

    var statusColor: Color {
        switch problemReview.newStatus {
        case .active:        return .orange
        case .ongoing:       return .blue
        case .resolved:      return .green
        case .onHold:        return .gray
        case .notApplicable: return .secondary
        }
    }



    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header — always visible
            Button { withAnimation { isExpanded.toggle() } } label: {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(statusColor).frame(width: 4, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(problemReview.problemTitle).font(.headline)
                        if problemReview.previousStatus != problemReview.newStatus {
                            Text("\(problemReview.previousStatus.rawValue) → \(problemReview.newStatus.rawValue)")
                                .font(.caption2).foregroundColor(.secondary)
                        } else {
                            Text(problemReview.previousStatus.rawValue)
                                .font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    // Status picker always visible
                    Picker("", selection: $problemReview.newStatus) {
                        ForEach(ProblemStatus.allCases, id: \.self) { s in
                            Text(s.rawValue).tag(s)
                        }
                    }
                    .pickerStyle(.menu).frame(width: 130)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary).font(.caption)
                }
                .padding(.vertical, 10).padding(.horizontal, 14)
                .background(Color.cardBackground)
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()
                VStack(alignment: .leading, spacing: 12) {
                    // Checkboxes
                    HStack(spacing: 20) {
                        Toggle("Deferred", isOn: $problemReview.deferred)
                            .toggleStyle(.checkbox)
                        Toggle("Addressed Above", isOn: $problemReview.addressedAbove)
                            .toggleStyle(.checkbox)
                        if problemReview.newStatus != .resolved {
                            Button {
                                problemReview.newStatus = .resolved
                            } label: {
                                Label("Mark Resolved", systemImage: "checkmark.circle.fill")
                            }
                            .buttonStyle(.bordered).tint(.green).controlSize(.small)
                        }
                    }

                    if !problemReview.deferred && !problemReview.addressedAbove {
                        ProblemScaleSlider(
                            title: "Priority",
                            levelText: problemReview.priority.label,
                            value: Binding(
                                get: { Double(problemReview.priority.rawValue) },
                                set: { problemReview.priority = ProblemPriorityLevel(rawValue: Int($0.rounded())) ?? .moderate }
                            ),
                            range: 1...4,
                            labels: [1: "Low", 4: "Critical"]
                        )
                        ProblemScaleSlider(
                            title: "Progress",
                            levelText: problemReview.progress.label,
                            value: Binding(
                                get: { Double(problemReview.progress.rawValue) },
                                set: { problemReview.progress = ProblemProgressLevel(rawValue: Int($0.rounded())) ?? .limited }
                            ),
                            range: 0...4,
                            labels: [0: "No Progress", 4: "Maintenance Mode"]
                        )
                        PolishableTextEditor(
                            text: $problemReview.progressNote,
                            height: 80,
                            placeholder: "Document progress, barriers, and changes since last review..."
                        )
                    } else {
                        Text(problemReview.deferred ? "⏸ Deferred to next contact." : "✓ Addressed in overall notes above.")
                            .font(.caption).foregroundColor(.secondary)
                            .padding(8).background(Color.gray.opacity(0.06)).cornerRadius(6)
                    }

                    // Serial progress history thread
                    ProblemProgressThread(
                        problemID: problemReview.problemID,
                        participantID: participantID,
                        problemTitle: problemReview.problemTitle
                    )
                }
                .padding(16)
                .background(Color.pageBackground)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(statusColor.opacity(0.3), lineWidth: 1))
        .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 1)
    }
}
