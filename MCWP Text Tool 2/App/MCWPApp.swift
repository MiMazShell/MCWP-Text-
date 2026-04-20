// MCWPApp.swift
// MCWP Nursing Documentation Tool
// Dashboard-first navigation: jump to any section freely.
// All assessments saved locally and reviewable at any time.

import SwiftUI
import AppKit

// ── Adaptive colors for dark mode support ────────────────────────────────────
extension Color {
    /// Card surface — white in light, elevated dark in dark mode
    static let cardBackground    = Color(NSColor.controlBackgroundColor)
    /// Page/window background
    static let pageBackground    = Color(NSColor.windowBackgroundColor)
    /// Subtle section fill
    static let sectionFill       = Color(NSColor.underPageBackgroundColor)
    /// Text field input background
    static let inputBackground   = Color(NSColor.textBackgroundColor)
    /// Separator / border color
    static let adaptiveSeparator = Color(NSColor.separatorColor)
    /// Primary label
    static let adaptivePrimary   = Color(NSColor.labelColor)
    /// Secondary label
    static let adaptiveSecondary = Color(NSColor.secondaryLabelColor)
}

private func appleMapsURL(for address: String) -> URL? {
    let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
    return URL(string: "https://maps.apple.com/?q=\(encoded)")
}

private func openAddressInAppleMaps(_ address: String) {
    guard let url = appleMapsURL(for: address) else { return }
    NSWorkspace.shared.open(url)
}

private func mcwpFormattedToday() -> String {
    let f = DateFormatter()
    f.dateStyle = .full
    return f.string(from: Date())
}

@main
struct MCWPApp: App {
    @StateObject private var store = AppStore()
    @State private var showImport = false
    @State private var showExport = false

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .sheet(isPresented: $showImport) {
                    ImportSheet().environmentObject(store)
                }
                .sheet(isPresented: $showExport) {
                    ExportSheet().environmentObject(store)
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1200, height: 820)
        .commands {
            ImportExportCommands(store: store,
                                 showImport: $showImport,
                                 showExport: $showExport)
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Root: sidebar + detail
// ─────────────────────────────────────────────────────────────────────────────

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @State private var selection: SidebarItem? = .dashboard
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var navHistory: [SidebarItem] = []

    // Top-level navigation items that reset history
    var isTopLevel: Bool {
        switch selection {
        case .dashboard, .participants, .reports, .scales, .savedRecords, .none: return true
        default: return false
        }
    }

    func navigateBack() {
        guard let prev = navHistory.popLast() else { return }
        selection = prev
    }

    var backLabel: String {
        guard let prev = navHistory.last else { return "Back" }
        switch prev {
        case .dashboard:    return "Dashboard"
        case .participants: return "Participants"
        case .participant:  return "Participant"
        case .assessment:   return "Assessment"
        case .checkIn:      return "Check-In"
        case .carePlan:     return "Care Plan"
        case .storedReview: return "Review"
        case .trends:       return "Trends"
        case .reports:      return "Reports"
        case .scales:       return "Scales"
        case .savedRecords: return "All Records"
        default:            return "Back"
        }
    }

    enum SidebarItem: Hashable {
        case dashboard
        case participants           // participant management / list
        case participant(UUID)
        case newParticipant
        case assessment(UUID)
        case newAssessment
        case checkIn(UUID)
        case newCheckIn
        case carePlan(UUID)
        case carePlanReview(UUID)   // transient review workflow (from care plan)
        case storedReview(UUID)     // persistent stored CarePlanReview record
        case trends(UUID)           // participant trend charts
        case reports                // custom population reports
        case scales
        case savedRecords
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(selection: $selection)
        } detail: {
            VStack(spacing: 0) {
                // ── Breadcrumb back bar ───────────────────────────────────
                if !navHistory.isEmpty {
                    HStack(spacing: 6) {
                        Button { navigateBack() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left").font(.caption.bold())
                                Text(backLabel).font(.callout)
                            }
                            .foregroundColor(.accentColor)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        Spacer()
                    }
                    .background(Color.cardBackground)
                    .overlay(Divider(), alignment: .bottom)
                }
                // ── Detail content ────────────────────────────────────────
                detailContent
            }
        }
        .onChange(of: selection) { oldVal, newVal in
            // When user taps sidebar top-level items, clear history
            if isTopLevel {
                navHistory.removeAll()
            } else if let old = oldVal, old != newVal {
                // Don't add duplicates or back-navigation steps
                if navHistory.last != old {
                    navHistory.append(old)
                    // Cap history at 5 levels
                    if navHistory.count > 5 { navHistory.removeFirst() }
                }
            }
        }
    }

    @ViewBuilder
    var detailContent: some View {
        switch selection {
        case .dashboard, .none:
            DashboardView(selection: $selection)
        case .participants:
            ParticipantManagementView(selection: $selection)
        case .newParticipant:
            NewParticipantView(selection: $selection)
        case .participant(let id):
            if store.participant(for: id) != nil {
                ParticipantProfileView(participantID: id, selection: $selection)
            } else {
                ContentUnavailableView("Participant not found", systemImage: "person.circle")
            }
        case .newAssessment:
            NewAssessmentLandingView(selection: $selection)
        case .assessment(let id):
            if store.assessment(for: id) != nil {
                AssessmentDashboardView(assessmentID: id)
            } else {
                ContentUnavailableView("Assessment not found", systemImage: "doc.text")
            }
        case .newCheckIn:
            NewCheckInView(selection: $selection)
        case .checkIn(let id):
            if store.monthlyCheckIns.first(where: { $0.id == id }) != nil {
                CheckInDetailView(checkInID: id)
            } else {
                ContentUnavailableView("Check-in not found", systemImage: "calendar")
            }
        case .carePlan(let id):
            if store.carePlans.first(where: { $0.id == id && !$0.isDeleted }) != nil {
                CarePlanView(carePlanID: id)
            } else {
                ContentUnavailableView("Care Plan not found", systemImage: "list.clipboard")
            }
        case .carePlanReview(let id):
            NewCarePlanReviewLauncher(carePlanID: id, selection: $selection)
        case .storedReview(let id):
            if store.carePlanReview(for: id) != nil {
                StoredCarePlanReviewView(reviewID: id)
            } else {
                ContentUnavailableView("Review not found", systemImage: "doc.text.magnifyingglass")
            }
        case .trends(let id):
            ParticipantTrendsView(participantID: id)
        case .reports:
            PopulationReportsView(selection: $selection)
        case .scales:
            StandaloneScalesView()
        case .savedRecords:
            SavedRecordsView(selection: $selection)
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Sidebar
// ─────────────────────────────────────────────────────────────────────────────

struct SidebarView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?
    var onNavigate: ((RootView.SidebarItem) -> Void)? = nil

    var recentParticipants: [Participant] {
        store.activeParticipants
            .sorted { ($0.createdAt) > ($1.createdAt) }
            .prefix(8)
            .map { $0 }
    }

    var body: some View {
        List(selection: $selection) {

            // ── Workflow 1: Documentation ─────────────────────────────────
            Section("Documentation") {
                Label("Dashboard", systemImage: "house.fill")
                    .tag(RootView.SidebarItem.dashboard)
                Label("Participants", systemImage: "person.2.fill")
                    .tag(RootView.SidebarItem.participants)
                Label("All Records", systemImage: "tray.full.fill")
                    .tag(RootView.SidebarItem.savedRecords)
            }

            // ── Workflow 2: Clinical Intelligence ─────────────────────────
            Section("Clinical") {
                Label("Population Reports", systemImage: "chart.bar.xaxis.ascending")
                    .tag(RootView.SidebarItem.reports)
            }

            // ── Recent Participants ───────────────────────────────────────
            Section("Recent Participants") {
                if recentParticipants.isEmpty {
                    Label("No participants yet", systemImage: "info.circle")
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    ForEach(recentParticipants) { p in
                        Label {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(p.fullName).lineLimit(1)
                                let aCount = store.assessments(for: p).count
                                let cCount = store.checkIns(for: p).count
                                Text("\(aCount) assessment(s)  •  \(cCount) check-in(s)")
                                    .font(.caption2).foregroundColor(.secondary)
                            }
                        } icon: {
                            Image(systemName: "person.circle.fill")
                                .foregroundColor(.accentColor)
                        }
                        .tag(RootView.SidebarItem.participant(p.id))
                        .contextMenu {
                            Button("Open Profile") { selection = .participant(p.id) }
                            Button("New Assessment") {
                                if let existing = store.inProgressAssessment(for: p.id) {
                                    selection = .assessment(existing.id)
                                } else {
                                    let a = store.newAssessment(for: p)
                                    selection = .assessment(a.id)
                                }
                            }
                            Button("New Check-In") {
                                if let existing = store.inProgressCheckIn(for: p.id) {
                                    selection = .checkIn(existing.id)
                                } else {
                                    let c = store.newCheckIn(for: p)
                                    selection = .checkIn(c.id)
                                }
                            }
                            Button("New Care Plan Review") {
                                if let existing = store.inProgressReview(for: p.id) {
                                    selection = .storedReview(existing.id)
                                } else {
                                    let existing = store.carePlans(for: p)
                                    let cp = existing.first ?? store.newCarePlan(for: p)
                                    let review = store.newCarePlanReview(for: p, carePlan: cp)
                                    selection = .storedReview(review.id)
                                }
                            }
                            Divider()
                            Button("Clinical Scales") { selection = .scales }
                            Button("View Trends") { selection = .trends(p.id) }
                            Divider()
                            Button("Delete", role: .destructive) {
                                store.delete(p)
                                selection = .dashboard
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("MCWP")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Main Dashboard
// ─────────────────────────────────────────────────────────────────────────────

struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?
    @State private var participantSearch = ""
    @State private var showActionSheet: Participant? = nil

    var inProgress: [AssessmentRecord] {
        store.activeAssessments.filter { $0.status == .inProgress }
            .sorted { $0.updatedAt > $1.updatedAt }
    }
    var completed: [AssessmentRecord] {
        store.activeAssessments.filter { $0.status == .complete }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var filteredParticipants: [Participant] {
        let sorted = store.activeParticipants.sorted { $0.createdAt > $1.createdAt }
        if participantSearch.isEmpty { return Array(sorted.prefix(6)) }
        return sorted.filter {
            $0.fullName.localizedCaseInsensitiveContains(participantSearch) ||
            $0.mediCalID.localizedCaseInsensitiveContains(participantSearch)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {

                // ── App header ────────────────────────────────────────────
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MCWP Nursing Documentation")
                            .font(.largeTitle).bold()
                        Text("Medi-Cal AIDS Waiver Program  •  HCBS 1050")
                            .font(.title3).foregroundColor(.secondary)
                        Text(mcwpFormattedToday())
                            .font(.callout).foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "cross.case.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.accentColor.opacity(0.3))
                }

                // ── Participant Quick-Find (primary workflow entry point) ──
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Find Participant", systemImage: "person.fill.viewfinder")
                            .font(.headline)
                        Spacer()
                        if store.hasRecentlyDeleted {
                            Button {
                                selection = .savedRecords
                            } label: {
                                Label("Recently Deleted", systemImage: "trash.circle.fill")
                                    .font(.caption).foregroundColor(.orange)
                            }.buttonStyle(.plain)
                        }
                        Text("\(store.activeParticipants.count) participant(s)")
                            .font(.caption).foregroundColor(.secondary)
                    }

                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("Search by name or Medi-Cal ID...", text: $participantSearch)
                            .textFieldStyle(.plain)
                        if !participantSearch.isEmpty {
                            Button { participantSearch = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(10)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(10)

                    if store.activeParticipants.isEmpty {
                        // No participants yet — prompt to create one
                        VStack(spacing: 10) {
                            Image(systemName: "person.badge.plus")
                                .font(.system(size: 32)).foregroundColor(.accentColor.opacity(0.5))
                            Text("No participants yet")
                                .font(.headline).foregroundColor(.secondary)
                            Text("Create a participant profile first, then add assessments and check-ins from their profile.")
                                .font(.callout).foregroundColor(.secondary).multilineTextAlignment(.center)
                            Button("Create First Participant") {
                                let p = store.newParticipant()
                                selection = .participant(p.id)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .frame(maxWidth: .infinity).padding(24)
                    } else if filteredParticipants.isEmpty {
                        Text("No participants match \"\(participantSearch)\"")
                            .font(.callout).foregroundColor(.secondary).padding(.vertical, 8)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(filteredParticipants) { p in
                                ParticipantQuickFindCard(participant: p, selection: $selection)
                            }
                        }
                        if participantSearch.isEmpty && store.activeParticipants.count > 6 {
                            Button("View all \(store.activeParticipants.count) participants →") {
                                selection = .savedRecords
                            }
                            .buttonStyle(.plain).foregroundColor(.accentColor).font(.callout)
                        }
                    }
                }
                .padding(16)
                .background(Color.cardBackground)
                .cornerRadius(14)
                .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 2)

                // ── Quick actions ─────────────────────────────────────────
                HStack(spacing: 12) {
                    QuickAction(label: "New Participant",
                                sub: "Start a patient profile",
                                icon: "person.badge.plus",
                                color: .accentColor) {
                        let p = store.newParticipant()
                        selection = .participant(p.id)
                    }
                    QuickAction(label: "All Records",
                                sub: "Search by participant",
                                icon: "tray.full",
                                color: .indigo) {
                        selection = .savedRecords
                    }
                }

                // Show assessment/check-in shortcuts only when participants exist
                if !store.activeParticipants.isEmpty {
                    HStack {
                        Image(systemName: "info.circle").foregroundColor(.secondary)
                        Text("To create a new assessment or check-in, find a participant above and tap their card.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(Color.gray.opacity(0.06))
                    .cornerRadius(8)
                }

                // ── In-progress assessments ───────────────────────────────
                if !inProgress.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("In Progress", systemImage: "pencil.circle")
                            .font(.headline)
                        ForEach(inProgress.prefix(5)) { a in
                            AssessmentSummaryRow(assessment: a) {
                                selection = .assessment(a.id)
                            }
                        }
                    }
                    .dashboardSection()
                }

                // ── Recently completed ────────────────────────────────────
                if !completed.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Recently Completed", systemImage: "checkmark.circle")
                            .font(.headline)
                        ForEach(completed.prefix(3)) { a in
                            AssessmentSummaryRow(assessment: a) {
                                selection = .assessment(a.id)
                            }
                        }
                        if completed.count > 3 {
                            Button("View all \(completed.count) completed records →") {
                                selection = .savedRecords
                            }
                            .buttonStyle(.plain)
                            .foregroundColor(.accentColor)
                            .font(.callout)
                        }
                    }
                    .dashboardSection()
                }

                // ── Recent check-ins ──────────────────────────────────────
                if !store.activeCheckIns.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Recent Monthly Check-Ins", systemImage: "calendar")
                            .font(.headline)
                        ForEach(store.activeCheckIns.sorted { $0.createdAt > $1.createdAt }.prefix(3)) { c in
                            Button {
                                selection = .checkIn(c.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(c.participantName.isEmpty ? "Unnamed" : c.participantName)
                                            .font(.headline).foregroundColor(.primary)
                                        Text(c.monthName.isEmpty ? c.contactDate : "\(c.monthName) — \(c.contactDate)")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                }
                                .padding(12)
                                .background(Color.cardBackground)
                                .cornerRadius(8)
                                .shadow(color: .black.opacity(0.05), radius: 3, x: 0, y: 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .dashboardSection()
                }

                // ── Empty state ───────────────────────────────────────────
                if store.activeAssessments.isEmpty && store.activeCheckIns.isEmpty && store.activeParticipants.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 60))
                            .foregroundColor(.secondary.opacity(0.4))
                        Text("No assessments yet")
                            .font(.title2).foregroundColor(.secondary)
                        Text("Tap \"New Assessment\" above to get started.")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(40)
                }

                Spacer(minLength: 40)
            }
            .padding(28)
        }
        .background(Color.pageBackground)
        .navigationTitle("Dashboard")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Finalize / Unlock shared UI components
// ─────────────────────────────────────────────────────────────────────────────

/// Sticky bottom bar shown at the bottom of every finalize-able record
struct FinalizeBar: View {
    enum RecordType { case assessment, checkIn, review }

    let recordType: RecordType
    let isFinalized: Bool
    let finalizedAt: Date?
    let finalizedBy: String
    let nurseNameBinding: Binding<String>?   // nil when already finalized
    let onFinalize: () -> Void
    let onUnfinalize: () -> Void

    @State private var showConfirm = false
    @State private var showUnfinalizeConfirm = false

    var df: DateFormatter {
        let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .short; return f
    }

    var recordLabel: String {
        switch recordType {
        case .assessment: return "Assessment"
        case .checkIn:    return "Contact Note"
        case .review:     return "Care Plan Review"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            if isFinalized {
                // ── Finalized banner ─────────────────────────────────────
                HStack(spacing: 12) {
                    Image(systemName: "lock.fill").foregroundColor(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(recordLabel) Finalized").font(.callout.bold()).foregroundColor(.green)
                        if let at = finalizedAt {
                            Text("Signed \(df.string(from: at))\(finalizedBy.isEmpty ? "" : " by \(finalizedBy)")")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        showUnfinalizeConfirm = true
                    } label: {
                        Label("Unlock for Editing", systemImage: "lock.open")
                            .font(.callout)
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                }
                .padding(.horizontal, 24).padding(.vertical, 14)
                .background(Color.green.opacity(0.06))
                .confirmationDialog(
                    "Unlock \(recordLabel) for Editing?",
                    isPresented: $showUnfinalizeConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Unlock for Editing", role: .destructive) { onUnfinalize() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This \(recordLabel.lowercased()) will return to In Progress status and can be edited. Remember to re-finalize when done.")
                }
            } else {
                // ── In-progress footer ───────────────────────────────────
                HStack(spacing: 12) {
                    Image(systemName: "pencil.circle").foregroundColor(.orange)
                    Text("In Progress").font(.callout.bold()).foregroundColor(.orange)
                    Spacer()
                    Button {
                        showConfirm = true
                    } label: {
                        Label("Finalize \(recordLabel)", systemImage: "lock.fill")
                            .font(.callout.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                .padding(.horizontal, 24).padding(.vertical, 14)
                .background(Color.orange.opacity(0.05))
                .confirmationDialog(
                    "Finalize \(recordLabel)?",
                    isPresented: $showConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Finalize", role: .none) { onFinalize() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Once finalized, this \(recordLabel.lowercased()) will be locked. You can unlock it to make edits and re-finalize.")
                }
            }
        }
    }
}

/// Small colored status badge used in list rows
struct StatusBadge: View {
    let label: String
    let color: Color
    var icon: String = ""

    var body: some View {
        HStack(spacing: 3) {
            if !icon.isEmpty { Image(systemName: icon).font(.system(size: 8)) }
            Text(label).font(.system(size: 9, weight: .semibold))
        }
        .foregroundColor(color)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(color.opacity(0.12))
        .cornerRadius(4)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Quick-Find Card (Dashboard)
// ─────────────────────────────────────────────────────────────────────────────

struct ParticipantQuickFindCard: View {
    @EnvironmentObject var store: AppStore
    let participant: Participant
    @Binding var selection: RootView.SidebarItem?
    @State private var showActions = false

    var body: some View {
        Button { showActions = true } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(Color.accentColor.opacity(0.15)).frame(width: 32, height: 32)
                        Text(initials).font(.caption).bold().foregroundColor(.accentColor)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(participant.fullName).font(.headline).lineLimit(1)
                        if !participant.mediCalID.isEmpty {
                            Text(participant.mediCalID).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.down.circle.fill")
                        .foregroundColor(.accentColor.opacity(0.6))
                        .font(.caption)
                }

                // Quick status
                HStack(spacing: 6) {
                    if participant.virallySuppressed == "Yes" {
                        Label("Suppressed", systemImage: "checkmark.shield.fill")
                            .font(.system(size: 9)).foregroundColor(.green)
                    } else if participant.virallySuppressed == "No" {
                        Label("Not suppressed", systemImage: "exclamationmark.shield.fill")
                            .font(.system(size: 9)).foregroundColor(.orange)
                    }
                    if participant.onART {
                        Label("On ART", systemImage: "pills.fill")
                            .font(.system(size: 9)).foregroundColor(.blue)
                    }
                }
            }
            .padding(12)
            .background(Color.cardBackground)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.15), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showActions) {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(Color.accentColor.opacity(0.15)).frame(width: 44, height: 44)
                        Text(initials).font(.headline).bold().foregroundColor(.accentColor)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(participant.fullName).font(.headline)
                        if !participant.mediCalID.isEmpty {
                            Text("ID: \(participant.mediCalID)").font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .padding()

                Divider()

                // Action buttons
                VStack(spacing: 0) {
                    ActionRow(icon: "person.circle.fill", color: .accentColor, label: "Open Profile") {
                        selection = .participant(participant.id)
                        showActions = false
                    }
                    ActionRow(icon: "doc.badge.plus", color: .blue, label: "New Initial/Annual Assessment") {
                        if let existing = store.inProgressAssessment(for: participant.id) {
                            selection = .assessment(existing.id)
                        } else {
                            let a = store.newAssessment(for: participant)
                            selection = .assessment(a.id)
                        }
                        showActions = false
                    }
                    ActionRow(icon: "calendar.badge.plus", color: .purple, label: "New Monthly Check-In") {
                        if let existing = store.inProgressCheckIn(for: participant.id) {
                            selection = .checkIn(existing.id)
                        } else {
                            let c = store.newCheckIn(for: participant)
                            selection = .checkIn(c.id)
                        }
                        showActions = false
                    }
                    ActionRow(icon: "list.clipboard.fill", color: .teal, label: "New / Open Care Plan") {
                        let existing = store.carePlans(for: participant)
                        if let cp = existing.first {
                            selection = .carePlan(cp.id)
                        } else {
                            let cp = store.newCarePlan(for: participant)
                            selection = .carePlan(cp.id)
                        }
                        showActions = false
                    }
                    ActionRow(icon: "chart.line.uptrend.xyaxis", color: .indigo, label: "View Trends") {
                        selection = .trends(participant.id)
                        showActions = false
                    }
                    ActionRow(icon: "chart.bar.fill", color: .orange, label: "Run Clinical Scales") {
                        if let existing = store.inProgressAssessment(for: participant.id) {
                            selection = .assessment(existing.id)
                        } else {
                            let a = store.newAssessment(for: participant)
                            selection = .assessment(a.id)
                        }
                        showActions = false
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(width: 280)
        }
    }

    var initials: String {
        let parts = participant.fullName.split(separator: " ")
        return parts.prefix(2).compactMap { $0.first.map(String.init) }.joined()
    }
}

struct ActionRow: View {
    let icon: String
    let color: Color
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundColor(color).frame(width: 22)
                Text(label).font(.callout)
                Spacer()
                Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Color(.windowBackgroundColor).opacity(0.01))
    }
}

struct AssessmentSummaryRow: View {
    let assessment: AssessmentRecord
    let action: () -> Void

    var completedDomains: Int { assessment.cfaDomains.count }
    var cfaTotal: String {
        assessment.nursingCFASubtotal > 0 ? "\(assessment.nursingCFASubtotal)" : "—"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                // Status indicator
                RoundedRectangle(cornerRadius: 3)
                    .fill(assessment.status == .finalized ? Color.green :
                          assessment.status == .complete  ? Color.blue  : Color.orange)
                    .frame(width: 4, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text(assessment.demographics.fullName.isEmpty ? "Unnamed Participant" : assessment.demographics.fullName)
                        .font(.headline).foregroundColor(.primary)
                    HStack(spacing: 6) {
                        Text("\(assessment.assessmentType)  •  \(assessment.assessDate)")
                            .font(.caption).foregroundColor(.secondary)
                        if assessment.status == .finalized {
                            StatusBadge(label: "Finalized", color: .green, icon: "lock.fill")
                        } else if assessment.status == .inProgress {
                            StatusBadge(label: "In Progress", color: .orange, icon: "pencil")
                        }
                    }
                }

                Spacer()

                // Progress
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(completedDomains)/5 domains")
                        .font(.caption).foregroundColor(.secondary)
                    Text("Nursing CFA: \(cfaTotal)")
                        .font(.caption).bold()
                        .foregroundColor(assessment.nursingCFASubtotal > 0 ? .primary : .secondary)
                }

                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
            .padding(14)
            .background(Color.cardBackground)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.gray.opacity(0.15), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Assessment Dashboard (the free-jump main view)
// ─────────────────────────────────────────────────────────────────────────────

struct AssessmentDashboardView: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID
    var onBack: (() -> Void)? = nil   // optional back callback

    // Active panel — nil means overview
    @State private var activePanel: AssessmentPanel? = nil
    @State private var showExport = false

    enum AssessmentPanel: String, CaseIterable, Identifiable {
        case info            = "Assessment Info"
        case scales          = "Clinical Scales"
        case intake          = "Patient Intake"
        case medical         = "Medical History"
        case domains         = "CFA Domains"
        case cfaAssessment   = "CFA Assessment Tool"

        var id: String { rawValue }
        var icon: String {
            switch self {
            case .info:          return "info.circle"
            case .scales:        return "chart.bar"
            case .intake:        return "person.text.rectangle"
            case .medical:       return "stethoscope"
            case .domains:       return "chart.xyaxis.line"
            case .cfaAssessment: return "list.bullet.clipboard"
            }
        }
        var color: Color {
            switch self {
            case .info:          return .blue
            case .scales:        return .teal
            case .intake:        return .purple
            case .medical:       return .orange
            case .domains:       return .green
            case .cfaAssessment: return .indigo
            }
        }
        var description: String {
            switch self {
            case .info:          return "Assessment type, date, clinician info"
            case .scales:        return "SDOH, Katz, Lawton, PHQ-9, GAD-7, PAM-13"
            case .intake:        return "Demographics, HIV info, allergies, providers"
            case .medical:       return "14 body systems, procedures, hospitalizations"
            case .domains:       return "5 CFA domains with suggested scoring"
            case .cfaAssessment: return "Structured CFA tool: clinical + SDOH + MH factors"
            }
        }
    }

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(spacing: 0) {
                // ── Top bar: participant name + status + export ────────────
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(assessment.demographics.fullName.isEmpty
                             ? "New Assessment" : assessment.demographics.fullName)
                            .font(.title2).bold()
                        Text("\(assessment.assessmentType)  •  \(assessment.assessDate)  •  NCM: \(assessment.nurseName.isEmpty ? "—" : assessment.nurseName)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()

                    // CFA score badge
                    if assessment.nursingCFASubtotal > 0 {
                        VStack(spacing: 0) {
                            Text("\(assessment.nursingCFASubtotal)")
                                .font(.title).bold().foregroundColor(.accentColor)
                            Text("Nursing CFA").font(.caption2).foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.accentColor.opacity(0.1))
                        .cornerRadius(8)
                    }

                    StatusToggleButton(assessment: assessment)

                    Button {
                        showExport = true
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(Color.cardBackground)

                Divider()

                if let panel = activePanel {
                    // ── Panel view with back button ───────────────────────
                    VStack(spacing: 0) {
                        // Panel header with back button
                        HStack {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    activePanel = nil
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                    Text("Overview")
                                }
                            }
                            .buttonStyle(.plain)
                            .foregroundColor(.accentColor)

                            Spacer()

                            Label(panel.rawValue, systemImage: panel.icon)
                                .font(.headline)

                            Spacer()

                            // Jump to next panel
                            if let nextPanel = nextPanel(after: panel) {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        activePanel = nextPanel
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(nextPanel.rawValue)
                                        Image(systemName: "chevron.right")
                                    }
                                }
                                .buttonStyle(.plain)
                                .foregroundColor(.accentColor)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(Color(.windowBackgroundColor).opacity(0.8))

                        Divider()

                        // Panel content
                        Group {
                            if panel == .cfaAssessment {
                                panelContent(panel, assessmentID: assessmentID)
                            } else {
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 0) {
                                        panelContent(panel, assessmentID: assessmentID)
                                            .padding(24)
                                    }
                                }
                            }
                        }
                        .disabled(assessment.status == .finalized)
                        .overlay {
                            if assessment.status == .finalized {
                                Color.clear.contentShape(Rectangle())
                                    .onTapGesture { }   // absorb taps silently
                            }
                        }
                    }
                    .transition(.move(edge: .trailing))

                } else {
                    // ── Overview: jump cards ──────────────────────────────
                    ScrollView {
                        VStack(alignment: .leading, spacing: 24) {

                            // Section cards grid
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                                ForEach(AssessmentPanel.allCases) { panel in
                                    SectionJumpCard(
                                        panel: panel,
                                        assessment: assessment,
                                        action: {
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                activePanel = panel
                                            }
                                        }
                                    )
                                }
                            }

                            // CFA score summary (if domains scored)
                            if !assessment.cfaDomains.isEmpty {
                                CFAScoreSummaryCard(assessment: assessment)
                            }

                            // SDOH needs (if SDOH scale done)
                            if assessment.scales.sdohCompleted {
                                SDOHNeedsCard(assessment: assessment)
                            }

                            // PHQ-9 / GAD-7 flags
                            if assessment.scales.phq9Completed || assessment.scales.gad7Completed {
                                MHFlagsCard(assessment: assessment)
                            }

                            Spacer(minLength: 40)
                        }
                        .padding(24)
                    }
                    .background(Color.pageBackground)
                    .transition(.move(edge: .leading))
                }

                // ── Finalize bar always visible at bottom ─────────────────
                FinalizeBar(
                    recordType: .assessment,
                    isFinalized: assessment.status == .finalized,
                    finalizedAt: assessment.finalizedAt,
                    finalizedBy: assessment.finalizedBy,
                    nurseNameBinding: nil,
                    onFinalize: {
                        store.finalizeAssessment(assessment, by: assessment.nurseName)
                    },
                    onUnfinalize: {
                        store.unfinalizeAssessment(assessment)
                    }
                )
            }
            .sheet(isPresented: $showExport) {
                if let a = store.assessment(for: assessmentID) {
                    ExportView(assessment: a)
                        .environmentObject(store)
                }
            }
            .toolbar {
                if let back = onBack {
                    ToolbarItem(placement: .navigation) {
                        Button {
                            back()
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                        }
                    }
                }
            }
            .navigationTitle("")
        }
    }
    @ViewBuilder
    func panelContent(_ panel: AssessmentPanel, assessmentID: UUID) -> some View {
        switch panel {
        case .info:
            AssessmentInfoStep(assessmentID: assessmentID, onNavigate: { panelName in
                if let p = AssessmentPanel.allCases.first(where: { $0.rawValue == panelName }) {
                    withAnimation(.easeInOut(duration: 0.2)) { activePanel = p }
                }
            })
        case .scales:        ScaleSelectionPanel(assessmentID: assessmentID)
        case .intake:        IntakeFormStep(assessmentID: assessmentID)
        case .medical:       MedicalHistoryStep(assessmentID: assessmentID)
        case .domains:       CFADomainsStep(assessmentID: assessmentID)
        case .cfaAssessment: CFAAssessmentScaleView(
                                assessmentID: assessmentID,
                                existing: store.cfaAssessment(for: assessmentID)
                             )
        }
    }

    func nextPanel(after panel: AssessmentPanel) -> AssessmentPanel? {
        let all = AssessmentPanel.allCases
        guard let idx = all.firstIndex(of: panel), idx + 1 < all.count else { return nil }
        return all[idx + 1]
    }
}

struct SectionJumpCard: View {
    let panel: AssessmentDashboardView.AssessmentPanel
    let assessment: AssessmentRecord
    let action: () -> Void
    @EnvironmentObject var store: AppStore

    var completionInfo: (String, Color) {
        switch panel {
        case .info:
            let done = !assessment.nurseName.isEmpty && !assessment.assessDate.isEmpty
            return (done ? "Complete" : "Tap to fill in", done ? .green : .secondary)
        case .scales:
            let count = [assessment.scales.katzCompleted, assessment.scales.lawtonCompleted,
                         assessment.scales.phq9Completed, assessment.scales.gad7Completed,
                         assessment.scales.pam13Completed, assessment.scales.sdohCompleted]
                .filter { $0 }.count
            return count == 0 ? ("Optional — 0 of 6 done", .secondary)
                              : ("\(count) of 6 scales completed", count == 6 ? .green : .blue)
        case .intake:
            let done = !assessment.demographics.firstName.isEmpty
            return (done ? "Demographics entered" : "Tap to fill in", done ? .green : .secondary)
        case .medical:
            let count = assessment.medicalHistory.systems.count
            return count == 0 ? ("Tap to review systems", .secondary)
                              : ("\(count) system(s) reviewed", count == 14 ? .green : .blue)
        case .domains:
            let count = assessment.cfaDomains.count
            return count == 0 ? ("0 of 5 domains scored", .secondary)
                              : count == 5 ? ("All 5 domains scored ✓", .green)
                                           : ("\(count) of 5 domains scored", .orange)
        case .cfaAssessment:
            let hasCFA = store.cfaAssessment(for: assessment.id) != nil
            return (hasCFA ? "Assessment completed ✓" : "Structured scoring tool", hasCFA ? .green : .indigo)
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(panel.color.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Image(systemName: panel.icon)
                        .font(.title2)
                        .foregroundColor(panel.color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(panel.rawValue)
                        .font(.headline).foregroundColor(.primary)
                    Text(panel.description)
                        .font(.caption).foregroundColor(.secondary)
                    Text(completionInfo.0)
                        .font(.caption).bold()
                        .foregroundColor(completionInfo.1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
            .padding(16)
            .background(Color.cardBackground)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.gray.opacity(0.15), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct CFAScoreSummaryCard: View {
    let assessment: AssessmentRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("CFA Scoring Summary", systemImage: "chart.xyaxis.line")
                .font(.headline)

            HStack(spacing: 8) {
                ForEach(assessment.cfaDomains.sorted { $0.domainNumber < $1.domainNumber }) { d in
                    VStack(spacing: 4) {
                        Text(String(d.domainName.prefix(4)))
                            .font(.caption2).foregroundColor(.secondary)
                        Text("\(d.score.rawValue)")
                            .font(.title3).bold()
                        Text(String(d.score.label.prefix(7)))
                            .font(.system(size: 9)).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(scoreColor(d.score).opacity(0.1))
                    .cornerRadius(8)
                }

                VStack(spacing: 4) {
                    Text("TOTAL").font(.caption2).foregroundColor(.secondary)
                    Text("\(assessment.nursingCFASubtotal)")
                        .font(.title3).bold().foregroundColor(.accentColor)
                    Text("Nursing").font(.system(size: 9)).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(8)
                .background(Color.accentColor.opacity(0.1))
                .cornerRadius(8)
            }

            if let total = assessment.totalCFAScore {
                HStack {
                    Text("Total CFA Score (Nursing + Psychosocial):")
                    Spacer()
                    Text("\(total)").font(.title2).bold().foregroundColor(.green)
                }
                .font(.callout)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.gray.opacity(0.15), lineWidth: 1))
    }

    func scoreColor(_ score: CFAScore) -> Color {
        switch score {
        case .independent:      return .green
        case .minimal:          return .blue
        case .moderate:         return .yellow
        case .considerable:     return .orange
        case .totallyDependent: return .red
        }
    }
}

struct SDOHNeedsCard: View {
    let assessment: AssessmentRecord
    var body: some View {
        let needs = assessment.scales.sdoh.identifiedNeeds
        VStack(alignment: .leading, spacing: 10) {
            Label("SDOH Identified Needs", systemImage: "person.3.fill")
                .font(.headline)
            ForEach(needs, id: \.self) { need in
                Label(need, systemImage: need.contains("No immediate") ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(need.contains("No immediate") ? .green : .orange)
                    .font(.callout)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.2), lineWidth: 1))
    }
}

struct MHFlagsCard: View {
    let assessment: AssessmentRecord
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Clinical Scale Results", systemImage: "chart.bar.fill")
                .font(.headline)
            if assessment.scales.phq9Completed {
                HStack {
                    Text("PHQ-9:")
                    Text("\(assessment.scales.phq9.total)/27").bold()
                    Text("— \(assessment.scales.phq9.interpretation)").foregroundColor(.secondary)
                    if assessment.scales.phq9.suicideFlag {
                        Label("Q9 POSITIVE", systemImage: "exclamationmark.triangle.fill")
                            .foregroundColor(.red).font(.caption).bold()
                    }
                }.font(.callout)
            }
            if assessment.scales.gad7Completed {
                HStack {
                    Text("GAD-7:")
                    Text("\(assessment.scales.gad7.total)/21").bold()
                    Text("— \(assessment.scales.gad7.interpretation)").foregroundColor(.secondary)
                }.font(.callout)
            }
            if assessment.scales.pam13Completed {
                HStack {
                    Text("PAM-13:")
                    Text("Level \(assessment.scales.pam13.activationLevel)").bold()
                    Text("— \(assessment.scales.pam13.levelDescription)").foregroundColor(.secondary)
                }.font(.callout)
            }
            if assessment.scales.sf36Completed {
                let sf = assessment.scales.sf36
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SF-36 Easy-Read:").bold()
                        Text("PCS: \(sf.pcs >= 0 ? "\(sf.pcs)" : "—")  MCS: \(sf.mcs >= 0 ? "\(sf.mcs)" : "—")")
                            .font(.caption)
                    }
                    HStack(spacing: 8) {
                        ForEach([("PF",sf.pf),("RP",sf.rp),("RE",sf.re),("BP",sf.bp),
                                  ("GH",sf.gh),("VT",sf.vt),("SF",sf.sf),("MH",sf.mh)], id: \.0) { label, score in
                            VStack(spacing: 1) {
                                Text(label).font(.system(size: 8)).foregroundColor(.secondary)
                                Text(score >= 0 ? "\(score)" : "—")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(score >= 50 ? .green : score >= 30 ? .orange : score >= 0 ? .red : .secondary)
                            }
                        }
                    }
                }.font(.callout)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.purple.opacity(0.2), lineWidth: 1))
    }
}

struct StatusToggleButton: View {
    @EnvironmentObject var store: AppStore
    let assessment: AssessmentRecord
    var body: some View {
        var a = assessment
        Button {
            a.status = assessment.status == .complete ? .inProgress : .complete
            store.update(a)
        } label: {
            Label(
                assessment.status == .complete ? "Completed" : "In Progress",
                systemImage: assessment.status == .complete ? "checkmark.seal.fill" : "pencil.circle"
            )
        }
        .buttonStyle(.bordered)
        .tint(assessment.status == .complete ? .green : .orange)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Scale Selection Panel (inside assessment)
// ─────────────────────────────────────────────────────────────────────────────

struct ScaleSelectionPanel: View {
    @EnvironmentObject var store: AppStore
    let assessmentID: UUID
    @State private var showingScale: ScaleType?

    let allScales: [(ScaleType, String, String)] = [
        (.sdoh,   "SDOH Screening",       "Housing, food, transport, safety, social needs"),
        (.katz,   "Katz ADL Index",        "6 basic ADLs — bathing, dressing, toileting, etc."),
        (.lawton, "Lawton IADL Scale",     "8 instrumental ADLs — meds, shopping, finances, etc."),
        (.phq9,   "PHQ-9",                 "9-item depression screening"),
        (.gad7,   "GAD-7",                 "7-item anxiety screening"),
        (.pam13,  "PAM-13",                "13-item patient activation / self-management"),
        (.sf36,   "SF-36 Health Survey (RAND 36-Item)",   "36-item health survey (PF, RP, RE, BP, GH, VT, SF, MH)"),
    ]

    func isCompleted(_ scale: ScaleType, assessment: AssessmentRecord) -> Bool {
        switch scale {
        case .katz:   return assessment.scales.katzCompleted
        case .lawton: return assessment.scales.lawtonCompleted
        case .phq9:   return assessment.scales.phq9Completed
        case .gad7:   return assessment.scales.gad7Completed
        case .pam13:  return assessment.scales.pam13Completed
        case .sdoh:   return assessment.scales.sdohCompleted
        case .sf36:   return assessment.scales.sf36Completed
        }
    }

    var body: some View {
        if let assessment = store.assessment(for: assessmentID) {
            VStack(alignment: .leading, spacing: 20) {
                SectionHeader(title: "Clinical Scales", icon: "chart.bar")
                Text("Complete any applicable scales. Results pre-fill answers throughout the assessment and feed directly into CFA score suggestions. Scales are optional.")
                    .font(.callout).foregroundColor(.secondary)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(allScales, id: \.0) { scale, name, desc in
                        let done = isCompleted(scale, assessment: assessment)
                        Button {
                            showingScale = scale
                        } label: {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(done ? Color.green.opacity(0.15) : Color.accentColor.opacity(0.1))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: done ? "checkmark.circle.fill" : scale.icon)
                                        .foregroundColor(done ? .green : .accentColor)
                                        .font(.title3)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(name).font(.headline)
                                    Text(desc).font(.caption).foregroundColor(.secondary)
                                    Text(done ? "Completed ✓" : "Tap to administer")
                                        .font(.caption2)
                                        .foregroundColor(done ? .green : .accentColor)
                                }
                                Spacer()
                            }
                            .padding(14)
                            .background(done ? Color.green.opacity(0.05) : Color(.windowBackgroundColor))
                            .cornerRadius(12)
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .stroke(done ? Color.green.opacity(0.3) : Color.gray.opacity(0.15), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .sheet(item: $showingScale) { scale in
                ScaleAdminView(scale: scale, assessmentID: assessmentID)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – New Assessment Landing
// ─────────────────────────────────────────────────────────────────────────────

struct NewAssessmentLandingView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "doc.badge.plus")
                .font(.system(size: 64))
                .foregroundColor(.accentColor.opacity(0.6))
            Text("Start a New Assessment")
                .font(.largeTitle).bold()
            Text("Choose the assessment type to begin. You can jump between any section at any time — nothing needs to be completed in order.")
                .font(.callout).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 500)

            HStack(spacing: 16) {
                AssessmentTypeButton(title: "Initial Assessment",
                                     sub: "First-time assessment for a new participant",
                                     icon: "person.badge.plus") {
                    var a = store.newAssessment()
                    a.assessmentType = "Initial Assessment"
                    store.update(a)
                    selection = .assessment(a.id)
                }
                AssessmentTypeButton(title: "Annual Reassessment",
                                     sub: "Annual re-evaluation of an existing participant",
                                     icon: "arrow.clockwise.circle") {
                    var a = store.newAssessment()
                    a.assessmentType = "Annual Reassessment"
                    store.update(a)
                    selection = .assessment(a.id)
                }
            }
            .frame(maxWidth: 700)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.pageBackground)
    }
}

struct AssessmentTypeButton: View {
    let title: String
    let sub: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 36))
                    .foregroundColor(.accentColor)
                Text(title).font(.headline)
                Text(sub).font(.caption).foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .background(Color.cardBackground)
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.accentColor.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Saved Records View (searchable review of all past assessments)
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Management View
// ─────────────────────────────────────────────────────────────────────────────

struct ParticipantManagementView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?
    @State private var searchText = ""
    @State private var confirmDelete: Participant? = nil
    @State private var showingDeleteConfirm = false

    var filtered: [Participant] {
        let sorted = store.activeParticipants.sorted { $0.fullName < $1.fullName }
        guard !searchText.isEmpty else { return sorted }
        return sorted.filter {
            $0.fullName.localizedCaseInsensitiveContains(searchText) ||
            $0.mediCalID.localizedCaseInsensitiveContains(searchText) ||
            $0.primaryPhone.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ────────────────────────────────────────────────────
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Participants").font(.largeTitle).bold()
                    Text("\(store.activeParticipants.count) total").font(.callout).foregroundColor(.secondary)
                }
                Spacer()
                Button {
                    let p = store.newParticipant()
                    selection = .participant(p.id)
                } label: {
                    Label("New Participant", systemImage: "person.badge.plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(24)
            .background(Color.cardBackground)

            Divider()

            // ── Search bar ────────────────────────────────────────────────
            HStack {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("Search by name, Medi-Cal ID, or phone…", text: $searchText)
                    .textFieldStyle(.plain)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }.buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(Color(.textBackgroundColor))
            .cornerRadius(10)
            .padding(.horizontal, 24).padding(.vertical, 12)
            .background(Color.cardBackground)

            Divider()

            // ── Participant list ──────────────────────────────────────────
            if filtered.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.slash")
                        .font(.system(size: 48)).foregroundColor(.secondary.opacity(0.4))
                    Text(searchText.isEmpty ? "No participants yet" : "No matches for \"\(searchText)\"")
                        .font(.title3).foregroundColor(.secondary)
                    if searchText.isEmpty {
                        Button("Create First Participant") {
                            let p = store.newParticipant()
                            selection = .participant(p.id)
                        }.buttonStyle(.borderedProminent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.pageBackground)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filtered) { p in
                            ParticipantListRow(
                                participant: p,
                                onOpen: { selection = .participant(p.id) },
                                onNewAssessment: {
                                    if let existing = store.inProgressAssessment(for: p.id) {
                                        selection = .assessment(existing.id)
                                    } else {
                                        let a = store.newAssessment(for: p)
                                        selection = .assessment(a.id)
                                    }
                                },
                                onNewCheckIn: {
                                    if let existing = store.inProgressCheckIn(for: p.id) {
                                        selection = .checkIn(existing.id)
                                    } else {
                                        let c = store.newCheckIn(for: p)
                                        selection = .checkIn(c.id)
                                    }
                                },
                                onDelete: {
                                    confirmDelete = p
                                    showingDeleteConfirm = true
                                }
                            )
                        }
                    }
                    .padding(16)
                }
                .background(Color.pageBackground)
            }
        }
        .alert("Delete Participant?", isPresented: $showingDeleteConfirm, presenting: confirmDelete) { p in
            Button("Delete \(p.fullName)", role: .destructive) {
                store.delete(p)
                confirmDelete = nil
            }
            Button("Cancel", role: .cancel) { confirmDelete = nil }
        } message: { p in
            Text("This will move \(p.fullName) and all their records to Recently Deleted. You have 10 days to restore them.")
        }
        .navigationTitle("Participants")
    }
}

struct ParticipantListRow: View {
    let participant: Participant
    let onOpen: () -> Void
    let onNewAssessment: () -> Void
    let onNewCheckIn: () -> Void
    let onDelete: () -> Void
    @EnvironmentObject var store: AppStore

    var assessmentCount: Int { store.assessments(for: participant).count }
    var checkInCount: Int    { store.checkIns(for: participant).count }
    var lastActivity: String {
        let a = store.assessments(for: participant).first?.assessDate ?? ""
        let c = store.checkIns(for: participant).first?.contactDate ?? ""
        let last = [a, c].filter { !$0.isEmpty }.sorted().last ?? ""
        return last.isEmpty ? "No activity" : "Last: \(last)"
    }

    var body: some View {
        HStack(spacing: 14) {
            // Avatar
            ZStack {
                Circle().fill(Color.accentColor.opacity(0.15)).frame(width: 50, height: 50)
                Text(participant.fullName.prefix(2).uppercased())
                    .font(.callout).bold().foregroundColor(.accentColor)
            }

            // Info
            VStack(alignment: .leading, spacing: 3) {
                Text(participant.fullName).font(.headline)
                HStack(spacing: 12) {
                    if !participant.mediCalID.isEmpty {
                        Label(participant.mediCalID, systemImage: "creditcard")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    if !participant.primaryPhone.isEmpty {
                        Label(participant.primaryPhone, systemImage: "phone")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                HStack(spacing: 10) {
                    Text("\(assessmentCount) assessment(s)")
                        .font(.caption2).foregroundColor(.secondary)
                    Text("·").foregroundColor(.secondary)
                    Text("\(checkInCount) check-in(s)")
                        .font(.caption2).foregroundColor(.secondary)
                    Text("·").foregroundColor(.secondary)
                    Text(lastActivity)
                        .font(.caption2).foregroundColor(.secondary)
                }
            }

            Spacer()

            // Action buttons
            HStack(spacing: 8) {
                Button("Open") { onOpen() }
                    .buttonStyle(.bordered).controlSize(.small)

                Menu {
                    Button("New Assessment") { onNewAssessment() }
                    Button("New Check-In")  { onNewCheckIn() }
                    Divider()
                    Button("Delete", role: .destructive) { onDelete() }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3)
                }
                .buttonStyle(.plain).foregroundColor(.secondary)
            }
        }
        .padding(14)
        .background(Color.cardBackground)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 1)
        .onTapGesture { onOpen() }
    }
}

struct SavedRecordsView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?
    @State private var searchText = ""
    @State private var selectedRecord: AssessmentRecord?
    @State private var recordTypeFilter: RecordTypeFilter = .all
    @State private var showRecycleBin = false

    enum RecordTypeFilter: String, CaseIterable {
        case all          = "All"
        case assessments  = "Assessments"
        case checkIns     = "Check-Ins"
    }

    // ── Unified participant search result ─────────────────────────────────────
    struct ParticipantGroup: Identifiable {
        let name: String
        var id: String { name }
        var assessments: [AssessmentRecord] = []
        var checkIns: [MonthlyCheckIn]      = []
        var totalRecords: Int { assessments.count + checkIns.count }
        var latestDate: Date {
            let aDates = assessments.map { $0.updatedAt }
            let cDates = checkIns.map    { $0.createdAt }
            return (aDates + cDates).max() ?? .distantPast
        }
    }

    var participantGroups: [ParticipantGroup] {
        var groups: [String: ParticipantGroup] = [:]

        let matchedAssessments = store.activeAssessments.filter { a in
            guard recordTypeFilter != .checkIns else { return false }
            if searchText.isEmpty { return true }
            return a.demographics.fullName.localizedCaseInsensitiveContains(searchText)
                || a.demographics.mediCalID.localizedCaseInsensitiveContains(searchText)
                || a.assessDate.contains(searchText)
                || a.nurseName.localizedCaseInsensitiveContains(searchText)
        }

        let matchedCheckIns = store.activeCheckIns.filter { c in
            guard recordTypeFilter != .assessments else { return false }
            if searchText.isEmpty { return true }
            return c.participantName.localizedCaseInsensitiveContains(searchText)
                || c.monthName.localizedCaseInsensitiveContains(searchText)
                || c.contactDate.contains(searchText)
                || c.nurseName.localizedCaseInsensitiveContains(searchText)
        }

        for a in matchedAssessments {
            let name = a.demographics.fullName.isEmpty ? "Unnamed" : a.demographics.fullName
            groups[name, default: ParticipantGroup(name: name)].assessments.append(a)
        }
        for c in matchedCheckIns {
            let name = c.participantName.isEmpty ? "Unnamed" : c.participantName
            groups[name, default: ParticipantGroup(name: name)].checkIns.append(c)
        }

        return groups.values
            .sorted { $0.latestDate > $1.latestDate }
    }

    var totalRecords: Int { store.activeAssessments.count + store.activeCheckIns.count }

    var body: some View {
        HSplitView {
            // ── Left: participant groups ──────────────────────────────────
            VStack(spacing: 0) {
                VStack(spacing: 8) {
                    // Search bar
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("Search by name, ID, date, or nurse...", text: $searchText)
                            .textFieldStyle(.plain)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(8)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(8)

                    // Record type filter
                    Picker("Type", selection: $recordTypeFilter) {
                        ForEach(RecordTypeFilter.allCases, id: \.self) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .pickerStyle(.segmented)

                    // Summary
                    HStack {
                        Text("\(participantGroups.count) participant(s)  •  \(totalRecords) total records")
                            .font(.caption2).foregroundColor(.secondary)
                        Spacer()
                    }
                }
                .padding(12)
                .background(Color.cardBackground)

                Divider()

                if participantGroups.isEmpty {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.largeTitle).foregroundColor(.secondary)
                        Text(searchText.isEmpty ? "No records yet" : "No results for \"\(searchText)\"")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                } else {
                    List(participantGroups) { group in
                        ParticipantGroupRow(
                            group: group,
                            selection: $selection,
                            selectedRecord: $selectedRecord,
                            onDuplicate: { a in
                                let copy = store.duplicate(a)
                                selection = .assessment(copy.id)
                            },
                            onDuplicateCheckIn: { c in
                                let copy = store.duplicate(c)
                                selection = .checkIn(copy.id)
                            }
                        )
                    }
                    .listStyle(.sidebar)
                }
            }
            .frame(minWidth: 300, maxWidth: 380)

            // ── Right: preview panel ──────────────────────────────────────
            if let record = selectedRecord {
                RecordPreviewView(
                    assessment: record,
                    onOpen: { selection = .assessment(record.id) },
                    onDuplicate: {
                        let copy = store.duplicate(record)
                        selectedRecord = nil
                        selection = .assessment(copy.id)
                    }
                )
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "person.text.rectangle")
                        .font(.system(size: 48)).foregroundColor(.secondary.opacity(0.4))
                    Text("Select a record to preview")
                        .foregroundColor(.secondary)
                    Text("Right-click any record to duplicate or delete it.")
                        .font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("Records & Participants (\(totalRecords))")
        .toolbar {
            ToolbarItem {
                Button {
                    showRecycleBin = true
                } label: {
                    Label("Recently Deleted", systemImage: store.hasRecentlyDeleted ? "trash.circle.fill" : "trash.circle")
                        .foregroundColor(store.hasRecentlyDeleted ? .orange : .secondary)
                }
                .help("View recently deleted records (restored within 10 days)")
            }
        }
        .sheet(isPresented: $showRecycleBin) {
            RecentlyDeletedView()
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Group Row
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Recently Deleted (Recycle Bin)
// ─────────────────────────────────────────────────────────────────────────────

struct RecentlyDeletedView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !store.hasRecentlyDeleted {
                        VStack(spacing: 12) {
                            Image(systemName: "trash.circle")
                                .font(.system(size: 48)).foregroundColor(.secondary.opacity(0.4))
                            Text("Recently Deleted is empty")
                                .font(.title2).foregroundColor(.secondary)
                            Text("Deleted records appear here for 10 days before being permanently removed.")
                                .font(.callout).foregroundColor(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).padding(40)
                    } else {
                        Text("Records are permanently deleted after 10 days. Tap Restore to recover.")
                            .font(.callout).foregroundColor(.secondary)
                            .padding(.horizontal)

                        // Participants
                        if !store.recentlyDeletedParticipants.isEmpty {
                            SectionHeader(title: "Participants", icon: "person.circle.fill")
                                .padding(.horizontal)
                            ForEach(store.recentlyDeletedParticipants) { p in
                                DeletedItemRow(
                                    icon: "person.circle.fill",
                                    title: p.fullName,
                                    subtitle: "Deleted \(daysAgo(p.deletedAt))",
                                    onRestore: { store.restore(p) },
                                    onDelete: {
                                        store.permanentlyDelete(p)
                                    }
                                )
                                .padding(.horizontal)
                            }
                        }

                        // Assessments
                        if !store.recentlyDeletedAssessments.isEmpty {
                            SectionHeader(title: "Assessments", icon: "doc.text.fill")
                                .padding(.horizontal).padding(.top, 8)
                            ForEach(store.recentlyDeletedAssessments) { a in
                                DeletedItemRow(
                                    icon: "doc.text.fill",
                                    title: a.demographics.fullName.isEmpty ? "Unnamed Assessment" : a.demographics.fullName,
                                    subtitle: "\(a.assessmentType) — \(a.assessDate) — Deleted \(daysAgo(a.deletedAt))",
                                    onRestore: { store.restore(a) },
                                    onDelete: { store.permanentlyDelete(a) }
                                )
                                .padding(.horizontal)
                            }
                        }

                        // Check-ins
                        if !store.recentlyDeletedCheckIns.isEmpty {
                            SectionHeader(title: "Monthly Check-Ins", icon: "calendar")
                                .padding(.horizontal).padding(.top, 8)
                            ForEach(store.recentlyDeletedCheckIns) { c in
                                DeletedItemRow(
                                    icon: "calendar.circle.fill",
                                    title: c.participantName.isEmpty ? "Unnamed Check-In" : c.participantName,
                                    subtitle: "\(c.monthName.isEmpty ? c.contactDate : c.monthName) — Deleted \(daysAgo(c.deletedAt))",
                                    onRestore: { store.restore(c) },
                                    onDelete: { store.permanentlyDelete(c) }
                                )
                                .padding(.horizontal)
                            }
                        }
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Recently Deleted")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .frame(minWidth: 560, minHeight: 400)
    }

    func daysAgo(_ date: Date?) -> String {
        guard let d = date else { return "" }
        let days = Calendar.current.dateComponents([.day], from: d, to: Date()).day ?? 0
        let remaining = 10 - days
        if days == 0 { return "today — \(remaining) days remaining" }
        return "\(days) day(s) ago — \(remaining) day(s) remaining"
    }
}

struct DeletedItemRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let onRestore: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(.secondary).font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Button("Restore") { onRestore() }
                .buttonStyle(.bordered).tint(.green)
            Button(role: .destructive) { onDelete() } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered).tint(.red)
        }
        .padding(12)
        .background(Color.cardBackground)
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 1)
    }
}

struct ParticipantGroupRow: View {
    @EnvironmentObject var store: AppStore
    let group: SavedRecordsView.ParticipantGroup
    @Binding var selection: RootView.SidebarItem?
    @Binding var selectedRecord: AssessmentRecord?
    let onDuplicate: (AssessmentRecord) -> Void
    let onDuplicateCheckIn: (MonthlyCheckIn) -> Void
    @State private var isExpanded = true

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            // Assessments
            ForEach(group.assessments.sorted { $0.updatedAt > $1.updatedAt }) { a in
                Button {
                    selectedRecord = a
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: a.status == .complete
                              ? "checkmark.circle.fill" : "circle.dotted")
                            .foregroundColor(a.status == .complete ? .green : .orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.assessmentType).font(.callout)
                            Text(a.assessDate).font(.caption2).foregroundColor(.secondary)
                            if a.nursingCFASubtotal > 0 {
                                Text("Nursing CFA: \(a.nursingCFASubtotal)")
                                    .font(.caption2).foregroundColor(.accentColor)
                            }
                        }
                        Spacer()
                        if selectedRecord?.id == a.id {
                            Image(systemName: "chevron.right")
                                .font(.caption2).foregroundColor(.accentColor)
                        }
                    }
                    .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Open & Edit") { selection = .assessment(a.id) }
                    Button("Duplicate") { onDuplicate(a) }
                    Divider()
                    Button("Delete", role: .destructive) {
                        if selectedRecord?.id == a.id { selectedRecord = nil }
                        store.delete(a)
                    }
                }
            }

            // Monthly check-ins
            ForEach(group.checkIns.sorted { $0.createdAt > $1.createdAt }) { c in
                Button {
                    selection = .checkIn(c.id)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "calendar.circle.fill")
                            .foregroundColor(.purple)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.monthName.isEmpty ? "Monthly Check-In" : c.monthName)
                                .font(.callout)
                            Text(c.contactDate).font(.caption2).foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right.square")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Open & Edit") { selection = .checkIn(c.id) }
                    Button("Duplicate") { onDuplicateCheckIn(c) }
                    Divider()
                    Button("Delete", role: .destructive) { store.delete(c) }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "person.circle.fill")
                    .foregroundColor(.accentColor)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name).font(.headline)
                    Text("\(group.assessments.count) assessment(s)  •  \(group.checkIns.count) check-in(s)")
                        .font(.caption).foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }
}

struct RecordPreviewView: View {
    let assessment: AssessmentRecord
    let onOpen: () -> Void
    let onDuplicate: () -> Void
    @EnvironmentObject var store: AppStore
    @State private var showExport = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(assessment.demographics.fullName.isEmpty ? "Unnamed Participant" : assessment.demographics.fullName)
                            .font(.largeTitle).bold()
                        Text(assessment.assessmentType)
                            .font(.headline).foregroundColor(.secondary)
                    }
                    Spacer()
                    AssessmentStatusBadge(status: assessment.status)
                }

                // Key info grid
                PreviewInfoGrid(assessment: assessment)

                // CFA scores
                if !assessment.cfaDomains.isEmpty {
                    CFAScoreSummaryCard(assessment: assessment)
                }

                // Scale completions
                ScaleCompletionSummary(assessment: assessment)

                // Action buttons
                HStack(spacing: 12) {
                    Button {
                        onOpen()
                    } label: {
                        Label("Open & Edit", systemImage: "pencil")
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        onDuplicate()
                    } label: {
                        Label("Duplicate", systemImage: "plus.square.on.square")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showExport = true
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showExport) {
            ExportView(assessment: assessment)
                .environmentObject(store)
        }
    }
}

struct PreviewInfoGrid: View {
    let assessment: AssessmentRecord
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            PreviewInfoCell(label: "Date of Birth",     value: assessment.demographics.dateOfBirth)
            PreviewInfoCell(label: "Medi-Cal ID",       value: assessment.demographics.mediCalID)
            PreviewInfoCell(label: "Assessment Date",   value: assessment.assessDate)
            PreviewInfoCell(label: "Assessing Nurse",   value: assessment.nurseName)
            PreviewInfoCell(label: "CD4 Count",         value: "\(assessment.hivInfo.cd4Count) (\(assessment.hivInfo.cd4Date))")
            PreviewInfoCell(label: "Viral Load",        value: "\(assessment.hivInfo.viralLoad) (\(assessment.hivInfo.viralLoadDate))")
            PreviewInfoCell(label: "On ART",            value: assessment.hivInfo.onART ? "Yes" : "No")
            PreviewInfoCell(label: "Virally Suppressed",value: assessment.hivInfo.virallySuppressed)
            PreviewInfoCell(label: "Mobility",          value: assessment.functionalStatus.mobilityStatus)
        }
    }
}

struct PreviewInfoCell: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption).foregroundColor(.secondary)
            Text(value.isEmpty ? "—" : value).font(.callout).bold()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground)
        .cornerRadius(8)
    }
}

struct ScaleCompletionSummary: View {
    let assessment: AssessmentRecord
    let scales: [(String, Bool)] = []

    var scaleList: [(String, Bool)] {
        [
            ("SDOH Screening",   assessment.scales.sdohCompleted),
            ("Katz ADL",         assessment.scales.katzCompleted),
            ("Lawton IADL",      assessment.scales.lawtonCompleted),
            ("PHQ-9",            assessment.scales.phq9Completed),
            ("GAD-7",            assessment.scales.gad7Completed),
            ("PAM-13",           assessment.scales.pam13Completed),
            ("SF-36",            assessment.scales.sf36Completed),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Clinical Scales", systemImage: "chart.bar").font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(scaleList, id: \.0) { name, done in
                    HStack(spacing: 6) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(done ? .green : .secondary)
                        Text(name).font(.callout)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(done ? Color.green.opacity(0.06) : Color(.windowBackgroundColor))
                    .cornerRadius(8)
                }
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.gray.opacity(0.15), lineWidth: 1))
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – New Check-In shortcut
// ─────────────────────────────────────────────────────────────────────────────

struct NewCheckInView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "calendar.badge.plus")
                .font(.system(size: 64))
                .foregroundColor(.purple.opacity(0.6))
            Text("New Monthly Check-In")
                .font(.largeTitle).bold()
            Button("Create Check-In Note") {
                let c = store.newCheckIn()
                selection = .checkIn(c.id)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.pageBackground)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Standalone Scales View
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – New Participant View
// ─────────────────────────────────────────────────────────────────────────────

// Creates a new CarePlanReview on appear (deferred from body) then navigates to it.
struct NewCarePlanReviewLauncher: View {
    @EnvironmentObject var store: AppStore
    let carePlanID: UUID
    @Binding var selection: RootView.SidebarItem?
    @State private var launched = false

    var body: some View {
        Group {
            if launched {
                EmptyView()
            } else {
                ProgressView("Creating review...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            guard !launched else { return }
            launched = true
            guard let cp = store.carePlans.first(where: { $0.id == carePlanID && !$0.isDeleted }),
                  let participant = store.participant(for: cp.participantID) else { return }
            let review = store.newCarePlanReview(for: participant, carePlan: cp)
            DispatchQueue.main.async {
                selection = .storedReview(review.id)
            }
        }
    }
}

struct NewParticipantView: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: RootView.SidebarItem?

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 64)).foregroundColor(.accentColor.opacity(0.6))
            Text("New Participant").font(.largeTitle).bold()
            Text("A participant profile groups all of their records — assessments, monthly check-ins, and scales — in one place.\n\nYou can create individual records without completing a full intake workflow.")
                .font(.callout).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
            Button("Create Participant Profile") {
                let p = store.newParticipant()
                selection = .participant(p.id)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.pageBackground)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Profile View
// ─────────────────────────────────────────────────────────────────────────────

struct ParticipantProfileView: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @Binding var selection: RootView.SidebarItem?
    @State private var isEditingProfile = false
    @State private var showSummaryExport = false
    @State private var showScalePicker = false

    // Always read live from store so UI refreshes when data changes
    var participant: Participant? { store.participant(for: participantID) }
    var assessments: [AssessmentRecord] { participant.map { store.assessments(for: $0) } ?? [] }
    var checkIns: [MonthlyCheckIn]      { participant.map { store.checkIns(for: $0) } ?? [] }

    var body: some View {
        if let participant = participant {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // ── Header ────────────────────────────────────────────────
                HStack(alignment: .top, spacing: 20) {
                    ZStack {
                        Circle().fill(Color.accentColor.opacity(0.15))
                            .frame(width: 72, height: 72)
                        Text(initials).font(.title).bold().foregroundColor(.accentColor)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(participant.displayName).font(.largeTitle).bold()
                        if !participant.dateOfBirth.isEmpty {
                            Text("DOB: \(participant.dateOfBirth)").font(.callout).foregroundColor(.secondary)
                        }
                        if !participant.mediCalID.isEmpty {
                            Text("Medi-Cal ID: \(participant.mediCalID)").font(.callout).foregroundColor(.secondary)
                        }
                        if !participant.homeAddress.isEmpty {
                            HStack(spacing: 8) {
                                Image(systemName: "house")
                                    .foregroundColor(.secondary)
                                Text(participant.homeAddress)
                                    .font(.callout)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                                if let url = appleMapsURL(for: participant.homeAddress) {
                                    Link(destination: url) {
                                        Label("Map", systemImage: "map")
                                    }
                                    .font(.caption)
                                }
                            }
                        }
                        HStack(spacing: 6) {
                            hivStatusBadge
                            if participant.onART {
                                Label("On ART", systemImage: "pills.fill")
                                    .font(.caption).padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Color.blue.opacity(0.12)).foregroundColor(.blue)
                                    .cornerRadius(6)
                            }
                        }
                        .padding(.top, 2)
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        Button("Edit Profile") { isEditingProfile = true }
                            .buttonStyle(.bordered)
                        Button {
                            showSummaryExport = true
                        } label: {
                            Label("Export Summary", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                // ── In-progress alert banner ───────────────────────────────
                let inProgressItems: [(String, String, () -> Void)] = {
                    var items = [(String, String, () -> Void)]()
                    if let a = store.inProgressAssessment(for: participant.id) {
                        items.append(("Assessment", a.assessDate.isEmpty ? "started" : a.assessDate, { selection = .assessment(a.id) }))
                    }
                    if let c = store.inProgressCheckIn(for: participant.id) {
                        items.append(("Monthly Check-In", c.contactDate.isEmpty ? "started" : c.contactDate, { selection = .checkIn(c.id) }))
                    }
                    if let r = store.inProgressReview(for: participant.id) {
                        items.append(("Care Plan Review", r.reviewDate.isEmpty ? "started" : r.reviewDate, { selection = .storedReview(r.id) }))
                    }
                    return items
                }()

                if !inProgressItems.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil.circle.fill").foregroundColor(.orange)
                            Text("OPEN DOCUMENTS — Finalize before creating new records")
                                .font(.caption).bold().foregroundColor(.orange)
                        }
                        HStack(spacing: 8) {
                            ForEach(inProgressItems, id: \.0) { item in
                                Button {
                                    item.2()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.right.circle.fill")
                                            .font(.caption2)
                                        Text("\(item.0) · \(item.1)")
                                            .font(.caption2).bold()
                                    }
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(Color.orange.opacity(0.15))
                                    .foregroundColor(.orange)
                                    .cornerRadius(8)
                                    .overlay(RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.orange.opacity(0.4), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.07))
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.orange.opacity(0.3), lineWidth: 1))
                }

                // ── Quick create row ──────────────────────────────────────
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    let inProgressA  = store.inProgressAssessment(for: participant.id)
                    let inProgressC  = store.inProgressCheckIn(for: participant.id)
                    let inProgressR  = store.inProgressReview(for: participant.id)

                    ParticipantQuickAction(
                        label: inProgressA != nil ? "Resume Assessment" : "New Assessment",
                        sub: inProgressA != nil ? "In progress — tap to continue" : "Initial or annual",
                        icon: inProgressA != nil ? "doc.badge.clock" : "doc.badge.plus",
                        color: inProgressA != nil ? .orange : .blue
                    ) {
                        if let existing = inProgressA {
                            selection = .assessment(existing.id)
                        } else {
                            let a = store.newAssessment(for: participant)
                            selection = .assessment(a.id)
                        }
                    }
                    ParticipantQuickAction(
                        label: inProgressC != nil ? "Resume Check-In" : "New Check-In",
                        sub: inProgressC != nil ? "In progress — tap to continue" : "Telephonic contact note",
                        icon: inProgressC != nil ? "calendar.badge.clock" : "calendar.badge.plus",
                        color: inProgressC != nil ? .orange : .purple
                    ) {
                        if let existing = inProgressC {
                            selection = .checkIn(existing.id)
                        } else {
                            let c = store.newCheckIn(for: participant)
                            selection = .checkIn(c.id)
                        }
                    }
                    ParticipantQuickAction(
                        label: inProgressR != nil ? "Resume CPR" : "Care Plan Review",
                        sub: inProgressR != nil ? "In progress — tap to continue" : "Progress review note",
                        icon: inProgressR != nil ? "pencil.and.list.clipboard" : "pencil.and.list.clipboard",
                        color: inProgressR != nil ? .orange : .teal
                    ) {
                        if let existing = inProgressR {
                            selection = .storedReview(existing.id)
                        } else {
                            let cps = store.carePlans(for: participant)
                            if let cp = cps.first {
                                let review = store.newCarePlanReview(for: participant, carePlan: cp)
                                selection = .storedReview(review.id)
                            } else {
                                let cp = store.newCarePlan(for: participant)
                                let review = store.newCarePlanReview(for: participant, carePlan: cp)
                                selection = .storedReview(review.id)
                            }
                        }
                    }
                    ParticipantQuickAction(
                        label: "Care Plan",
                        sub: "Comprehensive service plan",
                        icon: "list.clipboard.fill", color: .mint
                    ) {
                        let existing = store.carePlans(for: participant)
                        if let cp = existing.first {
                            selection = .carePlan(cp.id)
                        } else {
                            let cp = store.newCarePlan(for: participant)
                            selection = .carePlan(cp.id)
                        }
                    }
                    ParticipantQuickAction(
                        label: "Clinical Scales",
                        sub: "SF-36, PHQ-9, Katz & more",
                        icon: "chart.bar.doc.horizontal", color: .orange
                    ) {
                        showScalePicker = true
                    }
                    ParticipantQuickAction(
                        label: "Trends",
                        sub: "CD4, VL, scales over time",
                        icon: "chart.line.uptrend.xyaxis", color: .indigo
                    ) {
                        selection = .trends(participant.id)
                    }
                }

                // ── Back to participants list ─────────────────────────────
                // (handled via toolbar below)

                // ── Participant Summary Card ──────────────────────────────
                ParticipantSummaryCard(participant: participant)

                // ── Tasks / Action Items ──────────────────────────────────
                ParticipantTasksCard(participantID: participant.id)

                // ── Medical History ───────────────────────────────────────
                MedicalHistoryCard(participant: participant)

                // ── Clinical snapshot ─────────────────────────────────────
                if !participant.cd4.isEmpty || !participant.viralLoad.isEmpty || !participant.hivLabHistory.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("HIV Labs Snapshot", systemImage: "cross.vial")
                                .font(.headline)
                            Spacer()
                            Text("Update anytime in Edit Profile")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        HStack(spacing: 16) {
                            SnapshotCell(label: "CD4 Count", value: participant.cd4)
                            SnapshotCell(label: "Viral Load", value: participant.viralLoad)
                            SnapshotCell(label: "Virally Suppressed", value: participant.virallySuppressed)
                            SnapshotCell(label: "Primary Nurse", value: participant.primaryNurseName)
                        }
                        if let latestLab = participant.hivLabHistory.max(by: { $0.collectedDate < $1.collectedDate }), !latestLab.collectedDate.isEmpty {
                            Text("Most recent recorded lab entry: \(latestLab.collectedDate)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(16)
                    .background(Color.cardBackground)
                    .cornerRadius(12)
                }

                // ── Medications ───────────────────────────────────────────
                VStack(alignment: .leading, spacing: 10) {
                    MedicationPanel(participantID: participant.id)
                }
                .padding(16)
                .background(Color.cardBackground)
                .cornerRadius(12)

                // ── Assessments ───────────────────────────────────────────
                if !assessments.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Assessments (\(assessments.count))", systemImage: "doc.text.fill")
                            .font(.headline)
                        ForEach(assessments) { a in
                            VStack(spacing: 0) {
                                ParticipantRecordRow(
                                    icon: a.status == .finalized ? "lock.circle.fill" :
                                          a.status == .complete  ? "checkmark.circle.fill" : "circle.dotted",
                                    iconColor: a.status == .finalized ? .green :
                                               a.status == .complete  ? .blue : .orange,
                                    title: a.assessmentType,
                                    subtitle: "\(a.assessDate)  •  NCM: \(a.nurseName.isEmpty ? "—" : a.nurseName)",
                                    badge: a.nursingCFASubtotal > 0 ? "CFA \(a.nursingCFASubtotal)" : nil,
                                    isFinalized: a.status == .finalized,
                                    isInProgress: a.status == .inProgress,
                                    onOpen: { selection = .assessment(a.id) },
                                    onDuplicate: {
                                        let copy = store.duplicate(a)
                                        selection = .assessment(copy.id)
                                    },
                                    onDelete: { store.delete(a) }
                                )
                                // Mini summary strip
                                AssessmentMiniSummary(assessment: a)
                            }
                            .background(Color.cardBackground)
                            .cornerRadius(10)
                            .shadow(color: .black.opacity(0.04), radius: 3, x: 0, y: 1)
                        }
                    }
                    .padding(16)
                    .background(Color.cardBackground)
                    .cornerRadius(12)
                }

                // ── Monthly check-ins ─────────────────────────────────────
                if !checkIns.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Monthly Check-Ins (\(checkIns.count))", systemImage: "calendar")
                            .font(.headline)
                        ForEach(checkIns) { c in
                            ParticipantRecordRow(
                                icon: c.isFinalized ? "lock.circle.fill" : "calendar.circle.fill",
                                iconColor: c.isFinalized ? .green : .purple,
                                title: c.monthName.isEmpty ? "Monthly Contact" : c.monthName,
                                subtitle: "\(c.contactDate)  •  NCM: \(c.nurseName.isEmpty ? "—" : c.nurseName)",
                                badge: nil,
                                isFinalized: c.isFinalized,
                                isInProgress: !c.isFinalized,
                                onOpen: { selection = .checkIn(c.id) },
                                onDuplicate: {
                                    let copy = store.duplicate(c)
                                    selection = .checkIn(copy.id)
                                },
                                onDelete: { store.delete(c) }
                            )
                        }
                    }
                    .padding(16)
                    .background(Color.cardBackground)
                    .cornerRadius(12)
                }

                // ── Care Plans ────────────────────────────────────────────
                let cps = store.carePlans(for: participant)
                if !cps.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Care Plans (\(cps.count))", systemImage: "list.clipboard.fill")
                            .font(.headline)
                        ForEach(cps) { cp in
                            let activeCount = cp.activeProblems.count
                            VStack(spacing: 0) {
                                ParticipantRecordRow(
                                    icon: "list.clipboard.fill",
                                    iconColor: .teal,
                                    title: cp.seriesNumber.isEmpty ? "Comprehensive Service Plan" : "Care Plan #\(cp.seriesNumber)",
                                    subtitle: "Started: \(cp.planStartDate)  •  RN: \(cp.rnCaseManager.isEmpty ? "—" : cp.rnCaseManager)",
                                    badge: activeCount > 0 ? "\(activeCount) active" : nil,
                                    onOpen: { selection = .carePlan(cp.id) },
                                    onDuplicate: {
                                        let copy = store.duplicate(cp)
                                        selection = .carePlan(copy.id)
                                    },
                                    onDelete: { store.delete(cp) }
                                )
                                // New Care Plan Review button
                                Button {
                                    if let existing = store.inProgressReview(for: participant.id) {
                                        selection = .storedReview(existing.id)
                                    } else {
                                        let review = store.newCarePlanReview(for: participant, carePlan: cp)
                                        selection = .storedReview(review.id)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "plus.circle.fill")
                                            .foregroundColor(.teal).font(.caption)
                                        Text("New Care Plan Review")
                                            .font(.caption).foregroundColor(.teal)
                                        Spacer()
                                        Text("Create a dated progress review →")
                                            .font(.caption2).foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 14).padding(.vertical, 6)
                                    .background(Color.teal.opacity(0.06))
                                }
                                .buttonStyle(.plain)

                                // Past reviews for this care plan
                                let cpReviews = store.reviews(for: cp)
                                if !cpReviews.isEmpty {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Past Reviews (\(cpReviews.count))")
                                            .font(.caption2).foregroundColor(.secondary)
                                            .padding(.horizontal, 14).padding(.top, 6)
                                        ForEach(cpReviews.prefix(3)) { rev in
                                            Button {
                                                selection = .storedReview(rev.id)
                                            } label: {
                                                HStack(spacing: 8) {
                                                    Image(systemName: "doc.text.fill")
                                                        .foregroundColor(.secondary).font(.caption)
                                                    Text(rev.reviewDate.isEmpty ? "Review" : rev.reviewDate)
                                                        .font(.caption2)
                                                    Text("·  \(rev.resolvedCount) resolved, \(rev.activeCount) active")
                                                        .font(.caption2).foregroundColor(.secondary)
                                                    Spacer()
                                                    Image(systemName: "chevron.right")
                                                        .font(.caption2).foregroundColor(.secondary)
                                                }
                                                .padding(.horizontal, 14).padding(.vertical, 4)
                                            }
                                            .buttonStyle(.plain)
                                            .contextMenu {
                                                Button("Open") { selection = .storedReview(rev.id) }
                                                Divider()
                                                Button("Delete", role: .destructive) { store.delete(rev) }
                                            }
                                        }
                                    }
                                    .background(Color.gray.opacity(0.04))
                                }
                            }
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.teal.opacity(0.15), lineWidth: 1))
                        }
                    }
                    .padding(16)
                    .background(Color.cardBackground)
                    .cornerRadius(12)
                }

                // ── Empty state ───────────────────────────────────────────
                if assessments.isEmpty && checkIns.isEmpty && store.carePlans(for: participant).isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "doc.badge.plus").font(.largeTitle).foregroundColor(.secondary.opacity(0.4))
                        Text("No records yet for this participant.")
                            .foregroundColor(.secondary)
                        Text("Use the quick action buttons above to create an assessment, check-in, or care plan.")
                            .font(.caption).foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                }

                Spacer(minLength: 40)
            }
            .padding(28)
        }
        .background(Color.pageBackground)
        .navigationTitle(participant.fullName)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    selection = .participants
                } label: {
                    Label("All Participants", systemImage: "chevron.left")
                }
                .help("Back to Participants list")
            }
            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    store.delete(participant)
                    selection = .participants
                } label: {
                    Label("Delete Participant", systemImage: "trash")
                }
                .help("Move participant and all records to Recently Deleted")
            }
        }
        .sheet(isPresented: $isEditingProfile) {
            ParticipantEditSheet(participant: participant)
        }
        .sheet(isPresented: $showSummaryExport) {
            FullSummaryExportView(participantID: participantID)
        }
        .sheet(isPresented: $showScalePicker) {
            ScalePickerSheet(participantID: participantID, selection: $selection)
                .environmentObject(store)
        }
        } else {
            ContentUnavailableView("Participant not found", systemImage: "person.circle")
        }
    }

    var initials: String {
        guard let participant = participant else { return "?" }
        let parts = participant.fullName.split(separator: " ")
        return parts.prefix(2).compactMap { $0.first.map { String($0) } }.joined()
    }

    var hivStatusBadge: some View {
        let suppressed = participant?.virallySuppressed == "Yes"
        return Label(
            suppressed ? "Virally Suppressed" : "Not Suppressed",
            systemImage: suppressed ? "checkmark.shield.fill" : "exclamationmark.shield.fill"
        )
        .font(.caption)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(suppressed ? Color.green.opacity(0.12) : Color.orange.opacity(0.12))
        .foregroundColor(suppressed ? .green : .orange)
        .cornerRadius(6)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Summary Card
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Assessment Mini Summary (shown below each record row in profile)
// ─────────────────────────────────────────────────────────────────────────────

struct AssessmentMiniSummary: View {
    let assessment: AssessmentRecord

    var scaleChips: [(String, String, Color)] {
        var chips: [(String, String, Color)] = []
        let sc = assessment.scales
        if sc.phq9Completed   { chips.append(("PHQ-9",  "\(sc.phq9.total)/27",  sc.phq9.total >= 10   ? .red    : .green)) }
        if sc.gad7Completed   { chips.append(("GAD-7",  "\(sc.gad7.total)/21",  sc.gad7.total >= 10   ? .red    : .green)) }
        if sc.katzCompleted   { chips.append(("Katz",   "\(sc.katz.total)/6",   sc.katz.total < 4     ? .orange : .green)) }
        if sc.lawtonCompleted { chips.append(("Lawton", "\(sc.lawton.total)/8", sc.lawton.total < 4   ? .orange : .green)) }
        if sc.pam13Completed  { chips.append(("PAM-13", "\(sc.pam13.pamScore)", sc.pam13.pamScore < 55 ? .orange : .green)) }
        return chips
    }

    var activeDxCount: Int {
        assessment.medicalHistory.systems.flatMap { $0.diagnoses }
            .filter { $0.status == "Active" || $0.status == "Active & Historical" }.count
    }

    var hasContent: Bool {
        !scaleChips.isEmpty || activeDxCount > 0 || assessment.nursingCFASubtotal > 0
    }

    var body: some View {
        if hasContent {
            VStack(alignment: .leading, spacing: 8) {
                Divider()
                HStack(spacing: 12) {
                    if assessment.nursingCFASubtotal > 0 {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Nursing CFA").font(.caption2).foregroundColor(.secondary)
                            Text("\(assessment.nursingCFASubtotal) pts")
                                .font(.caption).bold().foregroundColor(.accentColor)
                        }
                    }
                    if activeDxCount > 0 {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Active Dx").font(.caption2).foregroundColor(.secondary)
                            Text("\(activeDxCount)").font(.caption).bold()
                        }
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        ForEach(scaleChips, id: \.0) { name, val, color in
                            HStack(spacing: 3) {
                                Text(name).font(.caption2).foregroundColor(.secondary)
                                Text(val).font(.caption2).bold().foregroundColor(color)
                            }
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(color.opacity(0.08))
                            .cornerRadius(4)
                        }
                    }
                }
                .padding(.horizontal, 14).padding(.bottom, 10)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Medical History Card (Participant Profile)
// ─────────────────────────────────────────────────────────────────────────────

struct MedicalHistoryCard: View {
    @EnvironmentObject var store: AppStore
    let participant: Participant
    @State private var showEditor = false

    var activeDx: [(system: String, entry: DiagnosisEntry)] { participant.activeDiagnoses }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Medical History", systemImage: "stethoscope")
                    .font(.headline)
                Spacer()
                Button("Edit") { showEditor = true }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

            if activeDx.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle").foregroundColor(.secondary).font(.caption)
                    Text("No active diagnoses recorded.")
                        .font(.caption).foregroundColor(.secondary)
                    Button("Add diagnoses") { showEditor = true }
                        .font(.caption).buttonStyle(.borderless).tint(.accentColor)
                }
                .padding(10)
                .background(Color.cardBackground)
                .cornerRadius(8)
            } else {
                // Active diagnoses grouped by system
                let grouped = Dictionary(grouping: activeDx, by: { $0.system })
                ForEach(grouped.keys.sorted(), id: \.self) { sys in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sys)
                            .font(.caption2.bold())
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                        FlowLayout(spacing: 6) {
                            ForEach(grouped[sys] ?? [], id: \.entry.id) { _, entry in
                                Text(entry.name)
                                    .font(.caption2)
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(
                                        entry.status == "Active & Historical"
                                            ? Color.purple.opacity(0.1)
                                            : Color.red.opacity(0.08)
                                    )
                                    .foregroundColor(
                                        entry.status == "Active & Historical" ? .purple : .red
                                    )
                                    .cornerRadius(6)
                            }
                        }
                    }
                }
            }

            // Historical count
            let historicalCount = participant.medicalHistory.systems
                .flatMap { $0.diagnoses }
                .filter { $0.status == "Historical" }.count
            if historicalCount > 0 {
                Text("\(historicalCount) historical diagnosis\(historicalCount == 1 ? "" : "es") not shown")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(12)
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                ScrollView {
                    MedicalHistoryEditor(participantID: participant.id)
                        .padding(24)
                }
                .background(Color.pageBackground)
                .navigationTitle("Medical History — \(participant.fullName)")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showEditor = false }.buttonStyle(.borderedProminent)
                    }
                }
            }
            .frame(minWidth: 760, minHeight: 640)
            .environmentObject(store)
        }
    }
}

/// Simple flow layout for wrapping chips
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var height: CGFloat = 0
        var x: CGFloat = 0
        var rowHeight: CGFloat = 0

        for sv in subviews {
            let size = sv.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                height += rowHeight + spacing
                x = 0; rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        height += rowHeight
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for sv in subviews {
            let size = sv.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX; rowHeight = 0
            }
            sv.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct ParticipantSummaryCard: View {
    let participant: Participant

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header bar
            HStack {
                Label("Participant Summary", systemImage: "person.text.rectangle.fill")
                    .font(.headline).foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Color(red: 0.06, green: 0.30, blue: 0.36))

            // Grid of info cells
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                      spacing: 1) {
                SummaryCell(label: "Date of Birth",     value: participant.dateOfBirth)
                SummaryCell(label: "Primary Phone",     value: participant.primaryPhone)
                SummaryCell(label: "Medi-Cal ID",       value: participant.mediCalID)
                SummaryCell(label: "Living Situation",  value: participant.livingSituation)
                SummaryCell(label: "Home Address",      value: participant.homeAddress)
                SummaryCell(label: "Primary Language",  value: participant.primaryLanguage)
                SummaryCell(label: "Interpreter",       value: participant.interpreterNeeded ? "Yes" : (participant.primaryLanguage.isEmpty ? "—" : "No"))
                SummaryCell(label: "HIV Dx Date",       value: participant.hivDxDate)
                SummaryCell(label: "Virally Suppressed",value: participant.virallySuppressed)
                SummaryCell(label: "On ART",            value: participant.onART ? "Yes" : "No")
            }

            if !participant.artSummary.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "pills.fill").foregroundColor(.blue).font(.caption)
                    Text("ART: \(participant.artSummary)")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(Color.blue.opacity(0.05))
            }

            if let url = appleMapsURL(for: participant.homeAddress) {
                HStack {
                    Spacer()
                    Link(destination: url) {
                        Label("Open Home Address in Apple Maps", systemImage: "map")
                    }
                    .font(.caption)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                }
            }

            // Functional
            if participant.lastKatzTotal != nil || participant.lastLawtonTotal != nil {
                Divider()
                HStack(spacing: 1) {
                    if let k = participant.lastKatzTotal {
                        SummaryCell(label: "Katz ADL", value: "\(k)/6 — \(participant.lastKatzInterpretation)")
                    }
                    if let l = participant.lastLawtonTotal {
                        SummaryCell(label: "Lawton IADL", value: "\(l)/8 — \(participant.lastLawtonInterpretation)")
                    }
                    if !participant.lastScalesDate.isEmpty {
                        SummaryCell(label: "Scales Date", value: participant.lastScalesDate)
                    }
                }
            }

            // IHSS
            if !participant.ihssProvider.isEmpty {
                Divider()
                HStack(spacing: 1) {
                    SummaryCell(label: "IHSS Provider",    value: participant.ihssProvider)
                    SummaryCell(label: "Hours / Month",    value: participant.ihssHoursPerMonth)
                    SummaryCell(label: "IHSS Worker",      value: participant.ihssWorkerName)
                }
            }

            // Specialists
            if !participant.specialists.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Specialists").font(.caption).bold().foregroundColor(.secondary)
                        .padding(.horizontal, 16).padding(.top, 8)
                    ForEach(participant.specialists) { sp in
                        HStack(spacing: 8) {
                            Text(sp.specialty.isEmpty ? "Specialist" : sp.specialty)
                                .font(.caption).bold().foregroundColor(.primary)
                                .frame(width: 160, alignment: .leading)
                            Text(sp.providerName).font(.caption).foregroundColor(.secondary)
                            if !sp.phone.isEmpty {
                                Text("·  \(sp.phone)").font(.caption).foregroundColor(.secondary)
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 2)
                    }
                    Spacer().frame(height: 8)
                }
            }

            // Assistive devices
            if !participant.assistiveDevices.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Assistive Devices & Support").font(.caption).bold().foregroundColor(.secondary)
                        .padding(.horizontal, 16).padding(.top, 8)
                    let deviceNames = participant.assistiveDevices
                        .map { $0.deviceName.isEmpty ? "Device" : $0.deviceName }
                        .filter { !$0.isEmpty }
                        .joined(separator: "  ·  ")
                    Text(deviceNames).font(.caption).foregroundColor(.secondary)
                        .padding(.horizontal, 16).padding(.bottom, 8)
                }
            }

            // Cultural/religious notes
            if !participant.culturalReligiousNotes.isEmpty {
                Divider()
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "person.and.background.striped.horizontal")
                        .foregroundColor(.secondary).font(.caption)
                    Text(participant.culturalReligiousNotes)
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 2)
    }
}

struct SummaryCell: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.secondary)
            Text(value.isEmpty ? "—" : value).font(.callout)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Color.cardBackground)
    }
}

struct SnapshotCell: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2).foregroundColor(.secondary)
            Text(value.isEmpty ? "—" : value).font(.callout).bold()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Scale Picker Sheet
// ─────────────────────────────────────────────────────────────────────────────

struct ScalePickerSheet: View {
    let participantID: UUID
    @Binding var selection: RootView.SidebarItem?
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var selectedScale: ScaleType? = nil
    @State private var showingScale = false

    var participant: Participant? { store.participant(for: participantID) }

    let allScales: [(ScaleType, String)] = [
        (.sdoh,   "Housing, food, transport, safety, social needs"),
        (.katz,   "6 basic activities of daily living"),
        (.lawton, "8 instrumental activities of daily living"),
        (.phq9,   "9-item depression screening"),
        (.gad7,   "7-item anxiety screening"),
        (.pam13,  "13-item patient activation & self-management"),
        (.sf36,   "36-item general health survey (PCS/MCS)"),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Header
                HStack(spacing: 12) {
                    Image(systemName: "chart.bar.doc.horizontal")
                        .font(.title2).foregroundColor(.accentColor)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Complete a Clinical Scale")
                            .font(.title3).bold()
                        Text("Scales can be completed standalone — no assessment needed. Results are saved to the participant\'s record and tracked over time.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(20)
                .background(Color.cardBackground)
                Divider()

                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(allScales, id: \.0) { scale, desc in
                            Button {
                                selectedScale = scale
                                showingScale = true
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: scale.icon)
                                        .font(.title3).foregroundColor(.accentColor).frame(width: 32)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(scale.displayName).font(.callout).bold()
                                            .foregroundColor(.adaptivePrimary)
                                        Text(desc).font(.caption2).foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
                                }
                                .padding(14)
                                .background(Color.inputBackground)
                                .cornerRadius(10)
                                .overlay(RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.adaptiveSeparator, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }

                        // CFA — goes to assessment
                        Button {
                            let existing = participant.map { store.assessments(for: $0) } ?? []
                            if let a = existing.first {
                                dismiss()
                                selection = .assessment(a.id)
                            } else if let p = participant {
                                let a = store.newAssessment(for: p)
                                dismiss()
                                selection = .assessment(a.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "list.bullet.clipboard")
                                    .font(.title3).foregroundColor(.indigo).frame(width: 32)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("CFA Assessment Tool").font(.callout).bold()
                                        .foregroundColor(.adaptivePrimary)
                                    Text("Structured CFA domain scoring with SDOH & MH").font(.caption2).foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
                            }
                            .padding(14)
                            .background(Color.inputBackground)
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.adaptiveSeparator, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Clinical Scales")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .frame(minWidth: 560, minHeight: 480)
        .sheet(isPresented: $showingScale) {
            if let scale = selectedScale, let p = participant {
                StandaloneScaleSheet(participantID: p.id, scale: scale)
                    .environmentObject(store)
            }
        }
    }
}

/// Administers a single scale standalone using a temporary assessment (no full assessment created)
struct StandaloneScaleSheet: View {
    let participantID: UUID
    let scale: ScaleType
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss

    // We create a temporary AssessmentRecord just to host the scale UI
    // It's added to the store temporarily and either saved or discarded
    @State private var tempAssessmentID: UUID = UUID()
    @State private var completedDate = ""
    @State private var notes = ""
    @State private var isReady = false

    var body: some View {
        NavigationStack {
            Group {
                if isReady {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            FormCard {
                                HStack(spacing: 12) {
                                    FormField("Date Administered") {
                                        DatePickerField("", text: $completedDate)
                                    }
                                    FormField("Notes") {
                                        TextField("Optional clinical notes…", text: $notes)
                                            .textFieldStyle(.roundedBorder)
                                    }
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
                    ProgressView("Preparing scale…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(scale.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        // Remove the temp assessment
                        store.assessments.removeAll { $0.id == tempAssessmentID }
                        store.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save Scale") {
                        saveStandalone()
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!isReady)
                }
            }
        }
        .frame(minWidth: 680, minHeight: 560)
        .onAppear { createTempAssessment() }
    }

    private func createTempAssessment() {
        let df = DateFormatter(); df.dateFormat = "MM/dd/yyyy"
        completedDate = df.string(from: Date())
        // Create a lightweight temp assessment in the store
        var a = AssessmentRecord()
        a.id = tempAssessmentID
        a.participantID = participantID
        a.assessDate = completedDate
        a.assessmentType = "Standalone Scale — \(scale.displayName)"
        store.assessments.append(a)
        store.save()
        isReady = true
    }

    private func saveStandalone() {
        guard let a = store.assessment(for: tempAssessmentID) else { return }
        // Save as a StandaloneScaleRecord
        var record = StandaloneScaleRecord()
        record.participantID = participantID
        record.scaleType = scale.rawValue
        record.completedDate = completedDate
        record.scales = a.scales
        record.notes = notes
        store.standaloneScales.append(record)
        // Remove the temp assessment so it doesn't clutter records
        store.assessments.removeAll { $0.id == tempAssessmentID }
        store.save()
    }
}

struct ParticipantQuickAction: View {
    let label: String
    let sub: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon).font(.title2).foregroundColor(color)
                Text(label).font(.headline)
                Text(sub).font(.caption).foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(color.opacity(0.07))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct ParticipantRecordRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let badge: String?
    var isFinalized: Bool = false
    var isInProgress: Bool = false
    let onOpen: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 0) {
                // In-progress accent bar
                if isInProgress {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.orange)
                        .frame(width: 4)
                        .padding(.vertical, 4)
                        .padding(.trailing, 10)
                } else {
                    Color.clear.frame(width: 14)
                }

                HStack(spacing: 12) {
                    Image(systemName: icon).foregroundColor(iconColor).font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline).foregroundColor(.primary)
                        Text(subtitle).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    if isFinalized {
                        StatusBadge(label: "Finalized", color: .green, icon: "lock.fill")
                    } else if isInProgress {
                        StatusBadge(label: "In Progress", color: .orange, icon: "pencil")
                    }
                    if let b = badge {
                        Text(b).font(.caption2).bold()
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.1))
                            .foregroundColor(.accentColor)
                            .cornerRadius(6)
                    }
                    Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                }
                .padding(.vertical, 12)
                .padding(.trailing, 12)
            }
            .background(isInProgress
                ? Color.orange.opacity(0.06)
                : Color(.windowBackgroundColor).opacity(0.6))
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(isInProgress ? Color.orange.opacity(0.35) : Color.gray.opacity(0.12), lineWidth: isInProgress ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open") { onOpen() }
            Button("Duplicate") { onDuplicate() }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Participant Edit Sheet
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Medication Database
// ─────────────────────────────────────────────────────────────────────────────

struct MedicationDatabase {
    struct Category {
        let name: String
        let icon: String
        let color: Color
        let medications: [String]
    }

    static let categories: [Category] = [
        Category(name: "Antiretrovirals (ART)", icon: "pills.fill", color: .blue, medications: [
            "Biktarvy (bictegravir/TAF/emtricitabine)", "Dovato (dolutegravir/lamivudine)",
            "Triumeq (abacavir/dolutegravir/lamivudine)", "Juluca (dolutegravir/rilpivirine)",
            "Cabenuva (cabotegravir/rilpivirine IM)", "Sunlenca (lenacapavir SC)",
            "Descovy (emtricitabine/TAF)", "Truvada (emtricitabine/TDF)",
            "Cimduo (lamivudine/TDF)", "Epivir (lamivudine)", "Emtriva (emtricitabine)",
            "Viread (tenofovir DF)", "Vemlidy (tenofovir AF)",
            "Isentress (raltegravir)", "Tivicay (dolutegravir)", "Vocabria (cabotegravir)",
            "Prezista (darunavir)", "Prezcobix (darunavir/cobicistat)", "Symtuza (darunavir/cobicistat/TAF/FTC)",
            "Reyataz (atazanavir)", "Evotaz (atazanavir/cobicistat)",
            "Kaletra (lopinavir/ritonavir)", "Norvir (ritonavir)",
            "Edurant (rilpivirine)", "Odefsey (rilpivirine/TAF/FTC)", "Complera (rilpivirine/TDF/FTC)",
            "Sustiva (efavirenz)", "Atripla (efavirenz/TDF/FTC)",
            "Pifeltro (doravirine)", "Delstrigo (doravirine/TDF/3TC)",
            "Fuzeon (enfuvirtide SC)", "Selzentry (maraviroc)",
            "Trogarzo (ibalizumab IV)", "Rukobia (fostemsavir)"
        ]),
        Category(name: "HIV Prevention / PrEP / PEP", icon: "shield.fill", color: .green, medications: [
            "Truvada PrEP (TDF/FTC)", "Descovy PrEP (TAF/FTC)", "Apretude PrEP (cabotegravir IM)",
            "PEP Regimen — Biktarvy", "PEP Regimen — Truvada + Isentress"
        ]),
        Category(name: "Opportunistic Infection Prophylaxis", icon: "cross.vial.fill", color: .teal, medications: [
            "Bactrim DS (TMP-SMX) — PCP prophylaxis", "Bactrim SS (TMP-SMX) — PCP prophylaxis",
            "Dapsone — PCP prophylaxis", "Atovaquone — PCP prophylaxis",
            "Azithromycin — MAC prophylaxis", "Clarithromycin — MAC prophylaxis",
            "Fluconazole — Candida/Cryptococcal prophylaxis",
            "Voriconazole — fungal prophylaxis", "Itraconazole",
            "Isoniazid (INH) — TB prophylaxis", "Rifampin — TB treatment",
            "Valacyclovir — HSV prophylaxis", "Acyclovir — HSV/VZV",
            "Ganciclovir — CMV treatment", "Valganciclovir — CMV prophylaxis/treatment",
            "Pyrimethamine + sulfadiazine — Toxoplasma treatment"
        ]),
        Category(name: "Cardiovascular", icon: "heart.fill", color: .red, medications: [
            "Lisinopril", "Losartan", "Amlodipine", "Metoprolol succinate", "Metoprolol tartrate",
            "Carvedilol", "Atenolol", "Bisoprolol", "Diltiazem", "Verapamil",
            "Furosemide", "Spironolactone", "Hydrochlorothiazide (HCTZ)", "Chlorthalidone",
            "Hydralazine", "Isosorbide mononitrate", "Nitroglycerin SL",
            "Warfarin (Coumadin)", "Apixaban (Eliquis)", "Rivaroxaban (Xarelto)",
            "Dabigatran (Pradaxa)", "Clopidogrel (Plavix)", "Aspirin 81mg",
            "Digoxin", "Amiodarone", "Ivabradine", "Sacubitril/valsartan (Entresto)"
        ]),
        Category(name: "Cholesterol / Lipids", icon: "waveform.path.ecg", color: .orange, medications: [
            "Atorvastatin (Lipitor)", "Rosuvastatin (Crestor)", "Simvastatin",
            "Pravastatin", "Lovastatin", "Pitavastatin",
            "Ezetimibe (Zetia)", "Fenofibrate", "Gemfibrozil",
            "Evolocumab (Repatha SC)", "Alirocumab (Praluent SC)",
            "Omega-3 fatty acids (Vascepa)"
        ]),
        Category(name: "Diabetes / Endocrine", icon: "drop.fill", color: .yellow, medications: [
            "Metformin", "Metformin ER",
            "Glipizide", "Glimepiride", "Glyburide",
            "Sitagliptin (Januvia)", "Saxagliptin", "Linagliptin",
            "Empagliflozin (Jardiance)", "Dapagliflozin (Farxiga)", "Canagliflozin",
            "Semaglutide oral (Rybelsus)", "Semaglutide SC (Ozempic/Wegovy)",
            "Liraglutide (Victoza)", "Dulaglutide (Trulicity SC)",
            "Insulin glargine (Lantus/Toujeo)", "Insulin detemir (Levemir)",
            "Insulin degludec (Tresiba)", "Insulin aspart (NovoLog)",
            "Insulin lispro (Humalog)", "Insulin regular (Humulin R)",
            "Levothyroxine (Synthroid)", "Methimazole",
            "Prednisone", "Methylprednisolone", "Dexamethasone",
            "Testosterone cypionate IM", "Testosterone gel",
            "Megestrol acetate (Megace)"
        ]),
        Category(name: "Mental Health / Psychiatry", icon: "brain", color: .purple, medications: [
            "Sertraline (Zoloft)", "Escitalopram (Lexapro)", "Fluoxetine (Prozac)",
            "Citalopram (Celexa)", "Paroxetine", "Venlafaxine (Effexor)",
            "Duloxetine (Cymbalta)", "Bupropion (Wellbutrin)", "Mirtazapine",
            "Trazodone", "Amitriptyline", "Nortriptyline",
            "Quetiapine (Seroquel)", "Olanzapine (Zyprexa)", "Risperidone",
            "Aripiprazole (Abilify)", "Lurasidone (Latuda)", "Ziprasidone",
            "Haloperidol", "Paliperidone (Invega)",
            "Lithium carbonate", "Valproic acid (Depakote)", "Lamotrigine",
            "Buspirone", "Hydroxyzine",
            "Lorazepam", "Clonazepam", "Diazepam", "Alprazolam",
            "Methylphenidate (Ritalin)", "Amphetamine salts (Adderall)",
            "Prazosin — PTSD nightmares"
        ]),
        Category(name: "Pain / Neurology", icon: "bolt.heart.fill", color: .pink, medications: [
            "Acetaminophen (Tylenol)", "Ibuprofen (Advil/Motrin)", "Naproxen",
            "Meloxicam", "Celecoxib (Celebrex)", "Diclofenac",
            "Gabapentin (Neurontin)", "Pregabalin (Lyrica)",
            "Tramadol", "Oxycodone", "Hydrocodone/acetaminophen (Norco)",
            "Morphine sulfate", "Oxycodone ER (OxyContin)",
            "Fentanyl patch", "Buprenorphine/naloxone (Suboxone)",
            "Methadone (pain)", "Naltrexone",
            "Cyclobenzaprine", "Methocarbamol", "Baclofen",
            "Topiramate", "Carbamazepine", "Levetiracetam (Keppra)",
            "Phenytoin", "Valproate", "Sumatriptan",
            "Duloxetine — neuropathic pain", "Amitriptyline — neuropathic pain",
            "Lidocaine patch", "Capsaicin cream"
        ]),
        Category(name: "Respiratory", icon: "lungs.fill", color: .cyan, medications: [
            "Albuterol inhaler (ProAir/Ventolin)", "Albuterol nebulizer",
            "Tiotropium (Spiriva)", "Umeclidinium (Incruse)",
            "Fluticasone inhaler (Flovent)", "Budesonide inhaler (Pulmicort)",
            "Fluticasone/salmeterol (Advair)", "Budesonide/formoterol (Symbicort)",
            "Montelukast (Singulair)", "Zafirlukast",
            "Guaifenesin (Mucinex)", "Benzonatate",
            "Azithromycin — chronic MAC/lung prophylaxis",
            "Roflumilast (Daliresp)", "Theophylline"
        ]),
        Category(name: "GI / Hepatic", icon: "staroflife.fill", color: .brown, medications: [
            "Omeprazole (Prilosec)", "Pantoprazole (Protonix)", "Esomeprazole (Nexium)",
            "Ranitidine", "Famotidine (Pepcid)",
            "Ondansetron (Zofran)", "Promethazine", "Metoclopramide", "Prochlorperazine",
            "Lactulose", "Polyethylene glycol (MiraLax)", "Docusate", "Senna",
            "Loperamide (Imodium)", "Diphenoxylate/atropine (Lomotil)",
            "Rifaximin", "Mesalamine (Asacol/Pentasa)",
            "Dronabinol (Marinol) — appetite stimulant",
            "Ledipasvir/sofosbuvir (Harvoni) — Hep C", "Sofosbuvir/velpatasvir (Epclusa) — Hep C",
            "Glecaprevir/pibrentasvir (Mavyret) — Hep C",
            "Tenofovir DF — Hepatitis B", "Entecavir — Hepatitis B",
            "Ursodiol — liver/cholestasis"
        ]),
        Category(name: "Vitamins / Supplements / OTC", icon: "leaf.fill", color: .mint, medications: [
            "Vitamin D3 1000 IU", "Vitamin D3 2000 IU", "Vitamin D3 5000 IU",
            "Calcium carbonate", "Calcium citrate",
            "Folic acid 1 mg", "Folate",
            "Vitamin B12 (cyanocobalamin)", "Vitamin B6 (pyridoxine)",
            "Multivitamin", "Prenatal vitamin",
            "Iron (ferrous sulfate)", "Iron (ferrous gluconate)",
            "Zinc sulfate", "Magnesium oxide", "Magnesium glycinate",
            "Potassium chloride (KCl)", "Sodium chloride tabs",
            "Fish oil/omega-3", "Coenzyme Q10",
            "Melatonin", "Biotin",
            "Ensure / Boost nutritional supplement",
            "Miralax (OTC dose)", "Colace (OTC dose)"
        ]),
        Category(name: "Antimicrobial / Anti-infective", icon: "microbe.fill", color: .indigo, medications: [
            "Amoxicillin", "Amoxicillin-clavulanate (Augmentin)",
            "Azithromycin (Z-pack)", "Doxycycline", "Minocycline",
            "Ciprofloxacin", "Levofloxacin", "Moxifloxacin",
            "Trimethoprim-sulfamethoxazole (Bactrim)",
            "Nitrofurantoin (Macrobid)", "Fosfomycin",
            "Metronidazole (Flagyl)", "Clindamycin",
            "Fluconazole (Diflucan)", "Nystatin",
            "Valacyclovir (Valtrex)", "Acyclovir",
            "Ivermectin", "Mebendazole"
        ]),
        Category(name: "Renal / Electrolytes", icon: "drop.triangle.fill", color: .blue, medications: [
            "Sodium bicarbonate", "Calcium acetate (PhosLo)", "Sevelamer (Renvela)",
            "Erythropoiesis-stimulating agent (Epoetin alfa)",
            "Darbepoetin alfa (Aranesp)",
            "Calcitriol (active Vitamin D)", "Paricalcitol",
            "Lanthanum carbonate", "Cinacalcet (Sensipar)",
            "IV Iron sucrose", "IV Ferric gluconate"
        ]),
        Category(name: "Other / Miscellaneous", icon: "pills", color: .gray, medications: [
            "Naloxone (Narcan) — rescue only", "Epinephrine auto-injector (EpiPen)",
            "Sildenafil (Viagra)", "Tadalafil (Cialis)",
            "Finasteride", "Tamsulosin (Flomax)", "Oxybutynin",
            "Colchicine — gout", "Allopurinol — gout", "Febuxostat",
            "Hydroxychloroquine (Plaquenil)", "Methotrexate",
            "Latanoprost eye drops", "Timolol eye drops",
            "Fluoride supplement", "Clotrimazole troches"
        ])
    ]

    static var allMedNames: [String] {
        categories.flatMap { $0.medications }
    }
}

// MARK: – Medication List Editor
// ─────────────────────────────────────────────────────────────────────────────

struct MedicationListEditor: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @State private var showAdd = false
    @State private var editingMed: MedicationEntry? = nil
    @State private var showDiscontinued = false

    var participant: Participant? { store.participant(for: participantID) }
    var activeMeds: [MedicationEntry]       { participant?.medications.filter { $0.isActive } ?? [] }
    var discontinuedMeds: [MedicationEntry] { participant?.medications.filter { !$0.isActive } ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Label("Medication List (\(activeMeds.count) active)", systemImage: "pills.fill")
                    .font(.headline)
                Spacer()
                Button { showAdd = true } label: {
                    Label("Add Medication", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.borderedProminent).controlSize(.small)
            }

            if activeMeds.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle").foregroundColor(.secondary).font(.caption)
                    Text("No active medications recorded.")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(12).background(Color.cardBackground).cornerRadius(8)
            } else {
                // Group by ART vs other
                let artMeds   = activeMeds.filter { $0.isART }
                let otherMeds = activeMeds.filter { !$0.isART }

                if !artMeds.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Antiretrovirals (ART)", systemImage: "pills.fill")
                            .font(.caption.bold()).foregroundColor(.blue)
                        ForEach(artMeds) { med in
                            MedicationRow(med: med, participantID: participantID,
                                          onEdit: { editingMed = med })
                        }
                    }
                }
                if !otherMeds.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        if !artMeds.isEmpty {
                            Label("Other Medications", systemImage: "pill.fill")
                                .font(.caption.bold()).foregroundColor(.secondary)
                        }
                        ForEach(otherMeds) { med in
                            MedicationRow(med: med, participantID: participantID,
                                          onEdit: { editingMed = med })
                        }
                    }
                }
            }

            // Discontinued
            if !discontinuedMeds.isEmpty {
                Button {
                    withAnimation { showDiscontinued.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: showDiscontinued ? "chevron.up" : "chevron.down")
                            .font(.caption2)
                        Text("\(discontinuedMeds.count) discontinued medication\(discontinuedMeds.count == 1 ? "" : "s")")
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }.buttonStyle(.plain)

                if showDiscontinued {
                    ForEach(discontinuedMeds) { med in
                        MedicationRow(med: med, participantID: participantID,
                                      onEdit: { editingMed = med })
                    }
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddMedicationSheet(participantID: participantID)
                .environmentObject(store)
        }
        .sheet(item: $editingMed) { med in
            AddMedicationSheet(participantID: participantID, editing: med)
                .environmentObject(store)
        }
    }
}

struct MedicationRow: View {
    @EnvironmentObject var store: AppStore
    let med: MedicationEntry
    let participantID: UUID
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(med.name).font(.callout.bold())
                    if med.isART {
                        Text("ART").font(.caption2.bold())
                            .foregroundColor(.blue)
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Color.blue.opacity(0.1)).cornerRadius(3)
                    }
                    if !med.isActive {
                        Text("D/C \(med.discontinuedDate)").font(.caption2)
                            .foregroundColor(.secondary)
                            .strikethrough()
                    }
                }
                HStack(spacing: 8) {
                    if !med.dose.isEmpty      { Text(med.dose).font(.caption).foregroundColor(.secondary) }
                    if !med.frequency.isEmpty { Text("·").foregroundColor(.secondary); Text(med.frequency).font(.caption).foregroundColor(.secondary) }
                    if !med.route.isEmpty     { Text("·").foregroundColor(.secondary); Text(med.route).font(.caption).foregroundColor(.secondary) }
                }
                if !med.indication.isEmpty {
                    Text("For: \(med.indication)").font(.caption2).foregroundColor(.secondary)
                }
            }
            Spacer()
            Menu {
                Button("Edit") { onEdit() }
                if med.isActive {
                    Button("Discontinue") {
                        store.discontinueMedication(med.id, participantID: participantID)
                    }
                } else {
                    Button("Re-activate") {
                        store.updateMedication(MedicationEntry(id: med.id, name: med.name,
                            dose: med.dose, frequency: med.frequency, route: med.route,
                            prescriber: med.prescriber, indication: med.indication,
                            startDate: med.startDate, isActive: true,
                            notes: med.notes, isART: med.isART), participantID: participantID)
                    }
                }
                Divider()
                Button("Remove", role: .destructive) {
                    store.removeMedication(med.id, participantID: participantID)
                }
            } label: {
                Image(systemName: "ellipsis.circle").foregroundColor(.secondary)
            }.buttonStyle(.plain)
        }
        .padding(12)
        .background(med.isActive ? Color.cardBackground : Color.adaptiveSeparator.opacity(0.3))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(med.isART ? Color.blue.opacity(0.2) : Color.adaptiveSeparator, lineWidth: 1))
    }
}

struct AddMedicationSheet: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    var editing: MedicationEntry? = nil
    @Environment(\.dismiss) var dismiss

    @State private var searchText = ""
    @State private var med: MedicationEntry

    init(participantID: UUID, editing: MedicationEntry? = nil) {
        self.participantID = participantID
        self.editing = editing
        _med = State(initialValue: editing ?? MedicationEntry())
    }

    var matches: [String] {
        guard searchText.count >= 2 else { return [] }
        let lower = searchText.lowercased()
        return MedicationDatabase.allMedNames.filter { $0.lowercased().contains(lower) }.prefix(12).map { $0 }
    }

    var isART: Bool { med.isART || MedicationDatabase.categories.first(where: { $0.name.contains("Antiretroviral") })?.medications.contains(med.name) == true }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    // ── Search / Name ─────────────────────────────────────
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Medication Name").font(.callout.bold())
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                            TextField("Search or type medication name…", text: $searchText)
                                .textFieldStyle(.plain)
                                .onChange(of: searchText) { _, v in
                                    med.name = v
                                    // Auto-detect ART
                                    med.isART = MedicationDatabase.categories
                                        .first(where: { $0.name.contains("Antiretroviral") })?
                                        .medications.contains(where: { $0.lowercased().hasPrefix(v.lowercased().prefix(6)) }) ?? false
                                }
                            if !searchText.isEmpty {
                                Button { searchText = ""; med.name = "" } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                                }.buttonStyle(.plain)
                            }
                        }
                        .padding(10).background(Color.inputBackground).cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.adaptiveSeparator, lineWidth: 1))

                        if !matches.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(matches, id: \.self) { name in
                                    Button {
                                        med.name = name
                                        searchText = name
                                        med.isART = MedicationDatabase.categories
                                            .first(where: { $0.name.contains("Antiretroviral") })?
                                            .medications.contains(name) ?? false
                                    } label: {
                                        HStack {
                                            Text(name).font(.callout).foregroundColor(.adaptivePrimary)
                                            Spacer()
                                            if MedicationDatabase.categories
                                                .first(where: { $0.name.contains("Antiretroviral") })?
                                                .medications.contains(name) == true {
                                                Text("ART").font(.caption2.bold()).foregroundColor(.blue)
                                            }
                                        }
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .background(med.name == name ? Color.accentColor.opacity(0.08) : Color.cardBackground)
                                    Divider().padding(.leading, 12)
                                }
                            }
                            .cornerRadius(10)
                            .shadow(color: .black.opacity(0.08), radius: 6, x: 0, y: 2)
                        }
                    }

                    // ── Details ───────────────────────────────────────────
                    FormCard {
                        HStack(spacing: 12) {
                            FormField("Dose") {
                                TextField("e.g. 10 mg", text: $med.dose).textFieldStyle(.roundedBorder)
                            }
                            FormField("Frequency") {
                                TextField("e.g. Once daily", text: $med.frequency).textFieldStyle(.roundedBorder)
                            }
                            FormField("Route") {
                                Picker("", selection: $med.route) {
                                    Text("—").tag("")
                                    ForEach(["Oral","Injection SC","Injection IM","Injection IV",
                                             "Inhalation","Topical","Patch","Sublingual",
                                             "Ophthalmic","Otic","Nasal","Rectal","Other"], id: \.self) { Text($0) }
                                }
                            }
                        }
                        HStack(spacing: 12) {
                            FormField("Indication") {
                                TextField("What it's for", text: $med.indication).textFieldStyle(.roundedBorder)
                            }
                            FormField("Prescriber") {
                                TextField("Provider name", text: $med.prescriber).textFieldStyle(.roundedBorder)
                            }
                            FormField("Start Date") {
                                DatePickerField("", text: $med.startDate)
                            }
                        }
                        HStack(spacing: 12) {
                            Toggle("Antiretroviral (ART)", isOn: $med.isART)
                            Toggle("Currently Active", isOn: $med.isActive)
                        }
                        FormField("Notes") {
                            TextField("Additional notes…", text: $med.notes).textFieldStyle(.roundedBorder)
                        }
                    }

                    // ── Browse by category ────────────────────────────────
                    if searchText.count < 2 {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Browse by Category").font(.callout.bold())
                            ForEach(MedicationDatabase.categories, id: \.name) { cat in
                                DisclosureGroup {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ForEach(cat.medications, id: \.self) { name in
                                            Button {
                                                med.name = name
                                                searchText = name
                                                med.isART = cat.name.contains("Antiretroviral")
                                            } label: {
                                                HStack {
                                                    Text(name).font(.callout).foregroundColor(.adaptivePrimary)
                                                    Spacer()
                                                    if med.name == name {
                                                        Image(systemName: "checkmark.circle.fill").foregroundColor(.accentColor).font(.caption)
                                                    }
                                                }
                                                .padding(.horizontal, 12).padding(.vertical, 6)
                                                .background(med.name == name ? Color.accentColor.opacity(0.08) : Color.clear)
                                                .cornerRadius(6)
                                            }.buttonStyle(.plain)
                                        }
                                    }.padding(.top, 4)
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: cat.icon).foregroundColor(cat.color).font(.caption)
                                        Text(cat.name).font(.callout.bold()).foregroundColor(.adaptivePrimary)
                                    }
                                }
                                .padding(12)
                                .background(Color.cardBackground)
                                .cornerRadius(10)
                            }
                        }
                    }
                }
                .padding(24)
            }
            .background(Color.pageBackground)
            .navigationTitle(editing == nil ? "Add Medication" : "Edit Medication")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Add" : "Save") {
                        if editing == nil {
                            store.addMedication(med, participantID: participantID)
                        } else {
                            store.updateMedication(med, participantID: participantID)
                        }
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(med.name.isEmpty)
                }
            }
        }
        .frame(minWidth: 680, minHeight: 600)
        .onAppear {
            if let e = editing { searchText = e.name }
        }
    }
}

// MARK: – Compact Medication Panel (Check-In, Care Plan Review, Profile)
// ─────────────────────────────────────────────────────────────────────────────

struct MedicationPanel: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    var compact: Bool = true   // false = full list in profile
    @State private var showFullEditor = false
    @State private var showAdd = false

    var participant: Participant? { store.participant(for: participantID) }
    var activeMeds: [MedicationEntry] { participant?.medications.filter { $0.isActive } ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color.green.opacity(0.1)).frame(width: 34, height: 34)
                    Image(systemName: "pills.fill").foregroundColor(.green).font(.callout)
                }
                Text("Medications (\(activeMeds.count) active)").font(.callout.bold())
                Spacer()
                Button { showAdd = true } label: {
                    Label("Add", systemImage: "plus.circle.fill").font(.caption.bold())
                }.buttonStyle(.bordered).tint(.green).controlSize(.small)
                Button { showFullEditor = true } label: {
                    Label("Edit List", systemImage: "square.and.pencil").font(.caption.bold())
                }.buttonStyle(.bordered).controlSize(.small)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)

            if activeMeds.isEmpty {
                Divider().padding(.horizontal, 16)
                HStack(spacing: 8) {
                    Image(systemName: "info.circle").foregroundColor(.secondary).font(.caption)
                    Text("No active medications. Tap \"Add\" to record medications.")
                        .font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            } else {
                Divider().padding(.horizontal, 16)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(activeMeds) { med in
                            Menu {
                                Text(med.dose.isEmpty ? med.name : "\(med.name) \(med.dose)").font(.caption)
                                if !med.frequency.isEmpty { Text(med.frequency) }
                                if !med.indication.isEmpty { Text("For: \(med.indication)") }
                                Divider()
                                Button("Discontinue") {
                                    store.discontinueMedication(med.id, participantID: participantID)
                                }
                                Button("Remove", role: .destructive) {
                                    store.removeMedication(med.id, participantID: participantID)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(med.name).font(.caption2.bold()).lineLimit(1)
                                    if !med.dose.isEmpty || !med.frequency.isEmpty {
                                        Text([med.dose, med.frequency].filter { !$0.isEmpty }.joined(separator: " "))
                                            .font(.system(size: 8)).lineLimit(1)
                                    }
                                }
                                .foregroundColor(med.isART ? .blue : .green)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(med.isART ? Color.blue.opacity(0.08) : Color.green.opacity(0.08))
                                .cornerRadius(20)
                                .overlay(RoundedRectangle(cornerRadius: 20)
                                    .stroke(med.isART ? Color.blue.opacity(0.2) : Color.green.opacity(0.2), lineWidth: 1))
                            }.buttonStyle(.plain)
                        }
                        Button { showAdd = true } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                                Text("Add").font(.caption2.bold())
                            }
                            .foregroundColor(.accentColor)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Color.accentColor.opacity(0.08))
                            .cornerRadius(20)
                            .overlay(RoundedRectangle(cornerRadius: 20)
                                .stroke(Color.accentColor.opacity(0.3), lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .sheet(isPresented: $showFullEditor) {
            NavigationStack {
                ScrollView {
                    MedicationListEditor(participantID: participantID)
                        .padding(24)
                }
                .background(Color.pageBackground)
                .navigationTitle("Medication List")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showFullEditor = false }.buttonStyle(.borderedProminent)
                    }
                }
            }
            .frame(minWidth: 700, minHeight: 600)
            .environmentObject(store)
        }
        .sheet(isPresented: $showAdd) {
            AddMedicationSheet(participantID: participantID).environmentObject(store)
        }
    }
}

// MARK: – Medical History Editor (standalone — no assessment required)
// ─────────────────────────────────────────────────────────────────────────────

/// Full editable medical history for a participant, usable anywhere in the app.
/// Adds custom free-text diagnoses to any system. Reads/writes participant.medicalHistory.
struct MedicalHistoryEditor: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID

    @State private var searchText = ""
    @State private var addingToSystem: String? = nil
    @State private var customDxName = ""
    @State private var customDxStatus = "Active"

    var participant: Participant? { store.participant(for: participantID) }

    var filteredSystems: [BodySystemData.System] {
        guard !searchText.isEmpty else { return BodySystemData.allSystems }
        return BodySystemData.allSystems.filter { sys in
            sys.name.localizedCaseInsensitiveContains(searchText) ||
            sys.diagnoses.contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        guard let p = participant else { return AnyView(EmptyView()) }
        return AnyView(
            VStack(alignment: .leading, spacing: 16) {
                // Search
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search diagnoses or body systems…", text: $searchText).textFieldStyle(.plain)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(10)
                .background(Color.inputBackground)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.adaptiveSeparator, lineWidth: 1))

                // Quick-search add (same as in assessment)
                if !searchText.isEmpty {
                    MedHistQuickAdd(searchText: searchText, participantID: participantID)
                }

                ForEach(filteredSystems, id: \.name) { sys in
                    MedHistSystemCard(
                        system: sys,
                        participant: p,
                        participantID: participantID,
                        addingToSystem: $addingToSystem,
                        customDxName: $customDxName,
                        customDxStatus: $customDxStatus
                    )
                }
            }
        )
    }
}

struct MedHistSystemCard: View {
    @EnvironmentObject var store: AppStore
    let system: BodySystemData.System
    let participant: Participant
    let participantID: UUID
    @Binding var addingToSystem: String?
    @Binding var customDxName: String
    @Binding var customDxStatus: String
    @State private var expanded = false

    var systemRecord: BodySystemRecord? {
        participant.medicalHistory.systems.first { $0.systemName == system.name }
    }
    var activeDxInSystem: [DiagnosisEntry] {
        systemRecord?.diagnoses.filter { $0.status == "Active" || $0.status == "Active & Historical" } ?? []
    }
    var isAddingHere: Bool { addingToSystem == system.name }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            Button { withAnimation(.spring(response: 0.3)) { expanded.toggle() } } label: {
                HStack(spacing: 10) {
                    if !activeDxInSystem.isEmpty {
                        Circle().fill(Color.blue).frame(width: 8, height: 8)
                    } else {
                        Circle().fill(Color.adaptiveSeparator).frame(width: 8, height: 8)
                    }
                    Text(system.name).font(.callout.bold()).foregroundColor(.adaptivePrimary)
                    if !activeDxInSystem.isEmpty {
                        Text("\(activeDxInSystem.count) active")
                            .font(.caption2).foregroundColor(.blue)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1)).cornerRadius(4)
                    }
                    Spacer()
                    if let rec = systemRecord {
                        Button {
                            store.update(withParticipant: participantID) { p in
                                if let sIdx = p.medicalHistory.systems.firstIndex(where: { $0.systemName == system.name }) {
                                    p.medicalHistory.systems[sIdx].deniedAll.toggle()
                                }
                            }
                        } label: {
                            Label(rec.deniedAll ? "Denied ✓" : "Deny All", systemImage: rec.deniedAll ? "checkmark.circle.fill" : "circle")
                                .font(.caption2)
                                .foregroundColor(rec.deniedAll ? .green : .secondary)
                        }.buttonStyle(.plain)
                    }
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption2).foregroundColor(.secondary)
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
            }.buttonStyle(.plain)

            if expanded {
                Divider().padding(.horizontal, 14)
                VStack(alignment: .leading, spacing: 0) {
                    // Templated diagnoses
                    ForEach(system.diagnoses, id: \.self) { dxName in
                        MedHistDiagnosisRow(
                            dxName: dxName,
                            isCustom: false,
                            existingEntry: systemRecord?.diagnoses.first { $0.name == dxName },
                            systemName: system.name,
                            participantID: participantID
                        )
                        Divider().padding(.leading, 14)
                    }

                    // Custom (user-added) diagnoses not in template
                    if let rec = systemRecord {
                        ForEach(rec.diagnoses.filter { d in !system.diagnoses.contains(d.name) }) { custom in
                            MedHistDiagnosisRow(
                                dxName: custom.name,
                                isCustom: true,
                                existingEntry: custom,
                                systemName: system.name,
                                participantID: participantID
                            )
                            Divider().padding(.leading, 14)
                        }
                    }

                    // Add custom diagnosis row
                    if isAddingHere {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                TextField("Custom diagnosis name…", text: $customDxName)
                                    .textFieldStyle(.roundedBorder)
                                Picker("", selection: $customDxStatus) {
                                    Text("Active").tag("Active")
                                    Text("Historical").tag("Historical")
                                    Text("Active & Historical").tag("Active & Historical")
                                }.frame(width: 160)
                                Button("Add") {
                                    if !customDxName.isEmpty {
                                        store.addDiagnosis(customDxName, status: customDxStatus, toSystem: system.name, participantID: participantID)
                                        customDxName = ""
                                        addingToSystem = nil
                                    }
                                }.buttonStyle(.borderedProminent).disabled(customDxName.isEmpty)
                                Button("Cancel") { addingToSystem = nil; customDxName = "" }.buttonStyle(.bordered)
                            }
                        }
                        .padding(12).background(Color.accentColor.opacity(0.04))
                    } else {
                        Button {
                            addingToSystem = system.name
                            customDxName = ""
                        } label: {
                            Label("Add Custom Diagnosis", systemImage: "plus.circle")
                                .font(.caption).foregroundColor(.accentColor)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                    }
                }
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 1)
    }
}

struct MedHistDiagnosisRow: View {
    @EnvironmentObject var store: AppStore
    let dxName: String
    let isCustom: Bool
    let existingEntry: DiagnosisEntry?
    let systemName: String
    let participantID: UUID
    @State private var showingStatus = false

    var currentStatus: String { existingEntry?.status ?? "" }
    var statusColor: Color {
        switch currentStatus {
        case "Active":              return .red
        case "Historical":          return .orange
        case "Active & Historical": return .purple
        default:                    return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            if isCustom {
                Image(systemName: "pencil.circle.fill").foregroundColor(.accentColor).font(.caption)
            }
            Text(dxName).font(.callout).foregroundColor(.adaptivePrimary)
            Spacer()
            // Status picker
            Menu {
                Button("None") { setStatus("") }
                Button("Active") { setStatus("Active") }
                Button("Historical") { setStatus("Historical") }
                Button("Active & Historical") { setStatus("Active & Historical") }
                if isCustom {
                    Divider()
                    Button("Remove", role: .destructive) {
                        if let e = existingEntry {
                            store.removeDiagnosis(e.id, participantID: participantID)
                        }
                    }
                }
            } label: {
                if currentStatus.isEmpty {
                    Text("—").font(.caption2).foregroundColor(.secondary)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.adaptiveSeparator.opacity(0.4)).cornerRadius(5)
                } else {
                    Text(currentStatus).font(.caption2.bold()).foregroundColor(statusColor)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(statusColor.opacity(0.1)).cornerRadius(5)
                }
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
    }

    private func setStatus(_ status: String) {
        if status.isEmpty {
            if let e = existingEntry {
                store.removeDiagnosis(e.id, participantID: participantID)
            }
        } else {
            store.addDiagnosis(dxName, status: status, toSystem: systemName, participantID: participantID)
        }
    }
}

struct MedHistQuickAdd: View {
    @EnvironmentObject var store: AppStore
    let searchText: String
    let participantID: UUID

    var matches: [(system: String, name: String)] {
        var result: [(String, String)] = []
        for sys in BodySystemData.allSystems {
            for dx in sys.diagnoses where dx.localizedCaseInsensitiveContains(searchText) {
                result.append((sys.name, dx))
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !matches.isEmpty {
                Text("Quick-add matching diagnoses:").font(.caption.bold()).foregroundColor(.secondary)
                ForEach(matches.prefix(6), id: \.name) { sys, dx in
                    Button {
                        store.addDiagnosis(dx, status: "Active", toSystem: sys, participantID: participantID)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill").foregroundColor(.accentColor).font(.caption)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(dx).font(.callout)
                                Text(sys).font(.caption2).foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("Add as Active").font(.caption2).foregroundColor(.accentColor)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Color.cardBackground).cornerRadius(8)
                    }.buttonStyle(.plain)
                }
            }
            // Always show custom option
            HStack(spacing: 8) {
                Image(systemName: "plus.square.fill").foregroundColor(.purple).font(.caption)
                Text("Add \"\(searchText)\" as custom diagnosis")
                    .font(.callout).foregroundColor(.purple)
                Spacer()
                Menu("Select system") {
                    ForEach(BodySystemData.allSystems, id: \.name) { sys in
                        Button(sys.name) {
                            store.addDiagnosis(searchText, status: "Active", toSystem: sys.name, participantID: participantID)
                        }
                    }
                }.buttonStyle(.bordered).tint(.purple).font(.caption)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color.purple.opacity(0.06)).cornerRadius(8)
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Active Diagnosis Panel (used in Check-In + Care Plan Review)
// ─────────────────────────────────────────────────────────────────────────────

/// Shows active diagnoses as interactive chips. Allows toggling status and adding new ones.
struct ActiveDiagnosisPanel: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @State private var showFullEditor = false
    @State private var showAddSheet = false

    var participant: Participant? { store.participant(for: participantID) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color.red.opacity(0.1)).frame(width: 34, height: 34)
                    Image(systemName: "cross.case.fill").foregroundColor(.red).font(.callout)
                }
                Text("Active Diagnoses").font(.callout.bold())
                Spacer()
                Button { showFullEditor = true } label: {
                    Label("Edit History", systemImage: "square.and.pencil")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered).tint(.red).controlSize(.small)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)

            if let p = participant {
                let active = p.activeDiagnoses
                if active.isEmpty {
                    Divider().padding(.horizontal, 16)
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle").foregroundColor(.secondary).font(.caption)
                        Text("No active diagnoses recorded. Tap \"Edit History\" to add.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                } else {
                    Divider().padding(.horizontal, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(active, id: \.entry.id) { sys, entry in
                                Menu {
                                    Text(sys).font(.caption).foregroundColor(.secondary)
                                    Divider()
                                    Button("Mark Historical") {
                                        store.updateDiagnosisStatus(entry.id, status: "Historical", participantID: participantID)
                                    }
                                    Button("Mark Active & Historical") {
                                        store.updateDiagnosisStatus(entry.id, status: "Active & Historical", participantID: participantID)
                                    }
                                    Button("Remove from Active", role: .destructive) {
                                        store.removeDiagnosis(entry.id, participantID: participantID)
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.name)
                                            .font(.caption2.bold())
                                            .lineLimit(1)
                                        Text(sys)
                                            .font(.system(size: 8))
                                            .foregroundColor(.red.opacity(0.7))
                                            .lineLimit(1)
                                    }
                                    .foregroundColor(.red)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Color.red.opacity(0.08))
                                    .cornerRadius(20)
                                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.red.opacity(0.2), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                            // Add button
                            Button { showAddSheet = true } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                                    Text("Add").font(.caption2.bold())
                                }
                                .foregroundColor(.accentColor)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Color.accentColor.opacity(0.08))
                                .cornerRadius(20)
                                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.accentColor.opacity(0.3), lineWidth: 1))
                            }.buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                    }
                }
            }
        }
        .background(Color.cardBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .sheet(isPresented: $showFullEditor) {
            NavigationStack {
                ScrollView {
                    MedicalHistoryEditor(participantID: participantID)
                        .padding(24)
                }
                .background(Color.pageBackground)
                .navigationTitle("Medical History")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showFullEditor = false }.buttonStyle(.borderedProminent)
                    }
                }
            }
            .frame(minWidth: 700, minHeight: 600)
            .environmentObject(store)
        }
        .sheet(isPresented: $showAddSheet) {
            QuickAddDiagnosisSheet(participantID: participantID)
                .environmentObject(store)
        }
    }
}

struct QuickAddDiagnosisSheet: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @Environment(\.dismiss) var dismiss
    @State private var searchText = ""
    @State private var customName = ""
    @State private var selectedSystem = "GENERAL"

    var matches: [(system: String, name: String)] {
        guard !searchText.isEmpty else { return [] }
        var result: [(String, String)] = []
        for sys in BodySystemData.allSystems {
            for dx in sys.diagnoses where dx.localizedCaseInsensitiveContains(searchText) {
                result.append((sys.name, dx))
            }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search or type a custom diagnosis…", text: $searchText).textFieldStyle(.plain)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(10)
                .background(Color.inputBackground)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.adaptiveSeparator, lineWidth: 1))

                if !matches.isEmpty {
                    Text("Matching diagnoses").font(.caption.bold()).foregroundColor(.secondary)
                    ForEach(matches.prefix(10), id: \.name) { sys, dx in
                        Button {
                            store.addDiagnosis(dx, status: "Active", toSystem: sys, participantID: participantID)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus.circle.fill").foregroundColor(.accentColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(dx).font(.callout)
                                    Text(sys).font(.caption2).foregroundColor(.secondary)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(Color.cardBackground)
                            .cornerRadius(10)
                        }.buttonStyle(.plain)
                    }
                }

                if !searchText.isEmpty && matches.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("No matching diagnoses — add as custom:").font(.caption.bold()).foregroundColor(.secondary)
                        HStack(spacing: 8) {
                            Picker("System", selection: $selectedSystem) {
                                ForEach(BodySystemData.allSystems, id: \.name) { Text($0.name).tag($0.name) }
                            }.frame(width: 220)
                            Button("Add \"\(searchText)\"") {
                                store.addDiagnosis(searchText, status: "Active", toSystem: selectedSystem, participantID: participantID)
                                dismiss()
                            }.buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(12).background(Color.purple.opacity(0.06)).cornerRadius(10)
                }

                Spacer()
            }
            .padding(24)
            .background(Color.pageBackground)
            .navigationTitle("Add Diagnosis")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .frame(minWidth: 500, minHeight: 400)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Shared Participant Profile Editor (used by Edit Sheet + Intake Form)
// ─────────────────────────────────────────────────────────────────────────────

/// Core profile editing component — used by both ParticipantEditSheet and IntakeFormStep.
/// Reads/writes directly from the store to avoid stale @State copies.
struct ParticipantProfileEditor: View {
    @EnvironmentObject var store: AppStore
    let participant: Participant
    @State private var expandedLabEntries: Set<UUID> = []

    var live: Participant { store.participant(for: participant.id) ?? participant }

    func update(_ transform: (inout Participant) -> Void) {
        var p = live; transform(&p); store.update(p)
    }

    func b(_ kp: WritableKeyPath<Participant, String>) -> Binding<String> {
        Binding(get: { live[keyPath: kp] }, set: { v in update { $0[keyPath: kp] = v } })
    }
    func bBool(_ kp: WritableKeyPath<Participant, Bool>) -> Binding<Bool> {
        Binding(get: { live[keyPath: kp] }, set: { v in update { $0[keyPath: kp] = v } })
    }

    private func parsedShortDate(_ raw: String) -> Date? {
        let short = DateFormatter(); short.dateFormat = "MM/dd/yyyy"
        if let d = short.date(from: raw) { return d }
        let full = DateFormatter(); full.dateStyle = .full
        return full.date(from: raw)
    }

    private var calFreshWarningMessage: String? {
        let trimmed = live.calFreshExpireDate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let date = parsedShortDate(trimmed) else { return nil }
        let cal = Calendar.current
        let now = Date()
        if date < (cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now) {
            return "CalFresh appears expired."
        }
        if cal.isDate(date, equalTo: now, toGranularity: .month) {
            return "CalFresh expires this month."
        }
        return nil
    }

    private var calFreshWarningColor: Color {
        guard let message = calFreshWarningMessage else { return .secondary }
        return message.contains("expired") ? .red : .orange
    }
    
    private func labEntryDate(_ raw: String) -> Date {
        let full = DateFormatter(); full.dateStyle = .full
        if let d = full.date(from: raw) { return d }
        let short = DateFormatter(); short.dateFormat = "MM/dd/yyyy"
        if let d = short.date(from: raw) { return d }
        return .distantPast
    }

    private var sortedLabs: [HIVLabEntry] {
        live.hivLabHistory.sorted { lhs, rhs in
            let ld = labEntryDate(lhs.collectedDate)
            let rd = labEntryDate(rhs.collectedDate)
            if ld == rd { return lhs.createdAt > rhs.createdAt }
            return ld > rd
        }
    }

    private func liveLabIndex(for entryID: UUID) -> Int? {
        for (index, item) in live.hivLabHistory.enumerated() {
            if item.id == entryID { return index }
        }
        return nil
    }
    
    private func addLabEntry() {
        let entry = HIVLabEntry(
            collectedDate: mcwpFormattedToday(),
            cd4: live.cd4,
            viralLoad: live.viralLoad,
            virallySuppressed: live.virallySuppressed,
            notes: ""
        )
        expandedLabEntries.insert(entry.id)
        update { p in
            p.hivLabHistory.insert(entry, at: 0)
        }
    }

    private func isExpandedBinding(for entryID: UUID) -> Binding<Bool> {
        Binding(
            get: { expandedLabEntries.contains(entryID) },
            set: { isOpen in
                if isOpen { expandedLabEntries.insert(entryID) }
                else { expandedLabEntries.remove(entryID) }
            }
        )
    }

    private func notesPreview(_ notes: String) -> String {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "No notes" }
        if trimmed.count <= 80 { return trimmed }
        return String(trimmed.prefix(80)) + "…"
    }

    var body: some View {
        let p = live
        VStack(alignment: .leading, spacing: 20) {

            // ── Basic Information ──────────────────────────────────────────
            SectionHeader(title: "Basic Information", icon: "person.fill")
            FormCard {
                HStack(spacing: 12) {
                    FormField("First Name")   { TextField("First",     text: b(\.firstName)).textFieldStyle(.roundedBorder) }
                    FormField("Last Name")    { TextField("Last",      text: b(\.lastName)).textFieldStyle(.roundedBorder) }
                    FormField("Preferred")   { TextField("Preferred", text: b(\.preferredName)).textFieldStyle(.roundedBorder) }
                }
                HStack(spacing: 12) {
                    FormField("Date of Birth")  { DatePickerField("", text: b(\.dateOfBirth)) }
                    FormField("Medi-Cal ID")    { TextField("ID", text: b(\.mediCalID)).textFieldStyle(.roundedBorder) }
                    FormField("Medicare ID")    { TextField("Optional", text: b(\.medicareID)).textFieldStyle(.roundedBorder) }
                    FormField("Primary Phone")  { TextField("Phone", text: b(\.primaryPhone)).textFieldStyle(.roundedBorder) }
                    FormField("Email")          { TextField("Email", text: b(\.email)).textFieldStyle(.roundedBorder) }
                }
                FormField("Home Address") {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Street, City, State ZIP", text: b(\.homeAddress), axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(2...3)
                        HStack {
                            if let url = appleMapsURL(for: live.homeAddress) {
                                Link(destination: url) {
                                    Label("Open in Apple Maps", systemImage: "map")
                                }
                                .font(.caption)
                            } else {
                                Text("Enter an address to enable Apple Maps.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                    }
                }
                FormField("Living Situation") {
                    Picker("", selection: b(\.livingSituation)) {
                        ForEach(["Alone","With Partner/Spouse","With Family","Group Home",
                                 "Skilled Nursing","Homeless","Transitional Housing"], id: \.self) { Text($0) }
                    }.pickerStyle(.segmented)
                }
            }


            // ── Benefits & Transportation Support ───────────────────────────
            SectionHeader(title: "Benefits & Transportation Support", icon: "creditcard.fill")
            FormCard {
                HStack(spacing: 12) {
                    FormField("CalFresh Expire Date") { DatePickerField("", text: b(\.calFreshExpireDate)) }
                    FormField("CalFresh Award Amount") { TextField("$", text: b(\.calFreshAwardAmount)).textFieldStyle(.roundedBorder) }
                }
                HStack(spacing: 12) {
                    FormField("Supplemental Food Card Amount") { TextField("$", text: b(\.supplementalFoodCardAmount)).textFieldStyle(.roundedBorder) }
                    FormField("Transportation Support") {
                        Picker("", selection: b(\.transportationSupport)) {
                            ForEach(["Gas Card", "Bus Pass", "Para Transit", "None"], id: \.self) { Text($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                if let message = calFreshWarningMessage {
                    HStack(spacing: 8) {
                        Image(systemName: message.contains("expired") ? "exclamationmark.triangle.fill" : "calendar.badge.exclamationmark")
                            .foregroundColor(calFreshWarningColor)
                        Text(message)
                            .font(.caption)
                            .foregroundColor(calFreshWarningColor)
                        Spacer()
                    }
                    .padding(10)
                    .background(calFreshWarningColor.opacity(0.08))
                    .cornerRadius(8)
                }
            }

            // ── HIV Treatment Status ───────────────────────────────────────
            SectionHeader(title: "HIV Treatment Status", icon: "cross.vial")
            FormCard {
                HStack(spacing: 12) {
                    FormField("HIV Dx Date") { DatePickerField("", text: b(\.hivDxDate)) }
                    FormField("Current ART Status") {
                        Toggle("Currently on ART", isOn: bBool(\.onART))
                            .toggleStyle(.switch)
                    }
                }
                if live.onART {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ART Medications").font(.subheadline).bold()
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(HIV_ART_DRUGS, id: \.self) { drug in
                                HStack(spacing: 6) {
                                    Toggle("", isOn: Binding(
                                        get: { live.artDrugs.contains(drug) },
                                        set: { on in
                                            update { p in
                                                if on { if !p.artDrugs.contains(drug) { p.artDrugs.append(drug) } }
                                                else  { p.artDrugs.removeAll { $0 == drug } }
                                            }
                                        }
                                    )).toggleStyle(.checkbox)
                                    Text(drug).font(.callout).lineLimit(2)
                                    Spacer()
                                }
                            }
                        }
                        FormField("Other ART Medications") {
                            TextField("Other medications...", text: b(\.artDrugsOther)).textFieldStyle(.roundedBorder)
                        }
                        if !live.artSummary.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "pills.fill").foregroundColor(.blue)
                                Text("Regimen: \(live.artSummary)").font(.caption).foregroundColor(.secondary)
                            }
                            .padding(8).background(Color.blue.opacity(0.06)).cornerRadius(8)
                        }
                    }
                } else {
                    Text("ART status here is the master value shared with Intake, Edit Profile, Monthly Contact, and the CFA treatment section.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            SectionHeader(title: "HIV Lab Trend", icon: "waveform.path.ecg")
            FormCard {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Add new CD4 / Viral Load results directly from the participant profile.")
                            .font(.callout)
                        Text("The newest entry becomes the current profile snapshot used for future records.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button {
                        addLabEntry()
                    } label: {
                        Label("Add Lab Entry", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
                
                let latestLab = sortedLabs.first
                VStack(alignment: .leading, spacing: 8) {
                    Text("Current HIV Lab Snapshot")
                        .font(.subheadline.bold())
                    HStack(spacing: 12) {
                        SnapshotCell(label: "CD4", value: latestLab?.cd4.isEmpty == false ? latestLab!.cd4 : (live.cd4.isEmpty ? "—" : live.cd4))
                        SnapshotCell(label: "Viral Load", value: latestLab?.viralLoad.isEmpty == false ? latestLab!.viralLoad : (live.viralLoad.isEmpty ? "—" : live.viralLoad))
                        SnapshotCell(label: "Suppressed", value: latestLab?.virallySuppressed.isEmpty == false ? latestLab!.virallySuppressed : (live.virallySuppressed.isEmpty ? "Unknown" : live.virallySuppressed))
                    }
                    if let latestLab, !latestLab.collectedDate.isEmpty {
                        Text("Most recent lab date: \(latestLab.collectedDate)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(12)
                .background(Color.sectionFill)
                .cornerRadius(12)
                .onAppear {
                    if expandedLabEntries.isEmpty, let latestID = sortedLabs.first?.id {
                        expandedLabEntries.insert(latestID)
                    }
                }

                if sortedLabs.isEmpty {
                    Text("No HIV lab entries recorded yet.")
                        .font(.callout)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Lab History")
                                .font(.subheadline.bold())
                            Spacer()
                            Button(expandedLabEntries.count == sortedLabs.count ? "Collapse All" : "Expand All") {
                                if expandedLabEntries.count == sortedLabs.count {
                                    expandedLabEntries.removeAll()
                                } else {
                                    expandedLabEntries = Set(sortedLabs.map(\.id))
                                }
                            }
                            .buttonStyle(.borderless)
                            .font(.caption)
                        }

                        ForEach(Array(sortedLabs.enumerated()), id: \.element.id) { pair in
                            let idx = pair.offset
                            let entry = pair.element
                            let liveIndex = liveLabIndex(for: entry.id)
                            let isLatest = idx == 0

                            DisclosureGroup(isExpanded: isExpandedBinding(for: entry.id)) {
                                if let li = liveIndex {
                                    VStack(alignment: .leading, spacing: 12) {
                                        HStack(spacing: 12) {
                                            FormField("Lab Date") {
                                                DatePickerField("", text: Binding(
                                                    get: { live.hivLabHistory[safe: li]?.collectedDate ?? "" },
                                                    set: { v in update { $0.hivLabHistory[li].collectedDate = v } }
                                                ))
                                            }
                                            FormField("CD4") {
                                                TextField("Count", text: Binding(
                                                    get: { live.hivLabHistory[safe: li]?.cd4 ?? "" },
                                                    set: { v in update { p in p.hivLabHistory[li].cd4 = v; if isLatest { p.cd4 = v } } }
                                                ))
                                                .textFieldStyle(.roundedBorder)
                                            }
                                            FormField("Viral Load") {
                                                TextField("Copies/mL", text: Binding(
                                                    get: { live.hivLabHistory[safe: li]?.viralLoad ?? "" },
                                                    set: { v in update { p in p.hivLabHistory[li].viralLoad = v; if isLatest { p.viralLoad = v } } }
                                                ))
                                                .textFieldStyle(.roundedBorder)
                                            }
                                            FormField("Suppressed") {
                                                Picker("", selection: Binding(
                                                    get: { live.hivLabHistory[safe: li]?.virallySuppressed ?? "Unknown" },
                                                    set: { v in update { p in p.hivLabHistory[li].virallySuppressed = v; if isLatest { p.virallySuppressed = v } } }
                                                )) {
                                                    Text("Yes").tag("Yes")
                                                    Text("No").tag("No")
                                                    Text("Unknown").tag("Unknown")
                                                }
                                                .pickerStyle(.segmented)
                                            }
                                        }
                                        FormField("Notes") {
                                            TextEditor(text: Binding(
                                                get: { live.hivLabHistory[safe: li]?.notes ?? "" },
                                                set: { v in update { $0.hivLabHistory[li].notes = v } }
                                            ))
                                            .frame(height: 70)
                                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.adaptiveSeparator, lineWidth: 1))
                                        }
                                        HStack {
                                            Spacer()
                                            Button(role: .destructive) {
                                                expandedLabEntries.remove(entry.id)
                                                update { p in
                                                    guard li >= 0 && li < p.hivLabHistory.count else { return }
                                                    p.hivLabHistory.remove(at: li)
                                                    let newest = p.hivLabHistory.max { lhs, rhs in
                                                        let ld = labEntryDate(lhs.collectedDate)
                                                        let rd = labEntryDate(rhs.collectedDate)
                                                        if ld == rd { return lhs.createdAt < rhs.createdAt }
                                                        return ld < rd
                                                    }
                                                    p.cd4 = newest?.cd4 ?? ""
                                                    p.viralLoad = newest?.viralLoad ?? ""
                                                    p.virallySuppressed = newest?.virallySuppressed ?? "Unknown"
                                                }
                                            } label: {
                                                Label("Delete Entry", systemImage: "trash")
                                            }
                                            .buttonStyle(.borderless)
                                        }
                                    }
                                    .padding(.top, 8)
                                }
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(spacing: 8) {
                                            Text(entry.collectedDate.isEmpty ? "Undated lab" : entry.collectedDate)
                                                .font(.subheadline.bold())
                                            if isLatest {
                                                Text("Current")
                                                    .font(.caption.bold())
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3)
                                                    .background(Color.accentColor.opacity(0.12))
                                                    .foregroundColor(.accentColor)
                                                    .cornerRadius(8)
                                            }
                                        }
                                        HStack(spacing: 8) {
                                            SnapshotCell(label: "CD4", value: entry.cd4.isEmpty ? "—" : entry.cd4)
                                            SnapshotCell(label: "VL", value: entry.viralLoad.isEmpty ? "—" : entry.viralLoad)
                                            SnapshotCell(label: "Suppressed", value: entry.virallySuppressed.isEmpty ? "Unknown" : entry.virallySuppressed)
                                        }
                                        if !entry.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            Text(notesPreview(entry.notes))
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 4)
                            }
                            .padding(12)
                            .background(Color.sectionFill)
                            .cornerRadius(12)
                        }
                    }
                }
            }

            // ── Language & Culture ─────────────────────────────────────────
            SectionHeader(title: "Language & Culture", icon: "globe")
            FormCard {
                HStack(spacing: 12) {
                    FormField("Primary Language") { TextField("e.g. Spanish", text: b(\.primaryLanguage)).textFieldStyle(.roundedBorder) }
                    Toggle("Interpreter Needed", isOn: bBool(\.interpreterNeeded))
                }
                FormField("Cultural / Religious Impacts on Care") {
                    TextEditor(text: b(\.culturalReligiousNotes)).frame(height: 60)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.adaptiveSeparator, lineWidth: 1))
                }
                FormField("Required Mobility Accommodations") {
                    TextEditor(text: b(\.mobilityAccommodations)).frame(height: 60)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.adaptiveSeparator, lineWidth: 1))
                }
            }

            // ── Care Team ──────────────────────────────────────────────────
            SectionHeader(title: "Care Team", icon: "stethoscope")
            FormCard {
                HStack(spacing: 12) {
                    FormField("Primary Nurse (RN)") { TextField("Nurse name", text: b(\.primaryNurseName)).textFieldStyle(.roundedBorder) }
                    FormField("HIV Specialist")     { TextField("Provider name", text: b(\.hivSpecialistName)).textFieldStyle(.roundedBorder) }
                }
                FormField("IHSS Worker Name") { TextField("Worker name", text: b(\.ihssWorkerName)).textFieldStyle(.roundedBorder) }
            }

            // ── IHSS ───────────────────────────────────────────────────────
            SectionHeader(title: "In-Home Supportive Services (IHSS)", icon: "house.fill")
            FormCard {
                HStack(spacing: 12) {
                    FormField("IHSS Provider / Agency") { TextField("Provider", text: b(\.ihssProvider)).textFieldStyle(.roundedBorder) }
                    FormField("Hours Per Month")        { TextField("e.g. 283", text: b(\.ihssHoursPerMonth)).textFieldStyle(.roundedBorder) }
                }
                HStack(spacing: 12) {
                    FormField("IHSS Phone")      { TextField("Phone", text: b(\.ihssPhone)).textFieldStyle(.roundedBorder) }
                    FormField("IHSS Start Date") { DatePickerField("", text: b(\.ihssStartDate)) }
                }
            }

            // ── Specialists ────────────────────────────────────────────────
            SectionHeader(title: "Specialists", icon: "person.text.rectangle")
            FormCard {
                ForEach(p.specialists.indices, id: \.self) { idx in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Picker("Specialty", selection: Binding(
                                get: { live.specialists[safe: idx]?.specialty ?? "" },
                                set: { v in update { $0.specialists[idx].specialty = v } }
                            )) {
                                Text("— Select specialty —").tag("")
                                ForEach(COMMON_SPECIALTIES, id: \.self) { Text($0).tag($0) }
                            }.frame(minWidth: 180)
                            TextField("Provider Name", text: Binding(
                                get: { live.specialists[safe: idx]?.providerName ?? "" },
                                set: { v in update { $0.specialists[idx].providerName = v } }
                            )).textFieldStyle(.roundedBorder)
                            TextField("Phone", text: Binding(
                                get: { live.specialists[safe: idx]?.phone ?? "" },
                                set: { v in update { $0.specialists[idx].phone = v } }
                            )).textFieldStyle(.roundedBorder).frame(width: 130)
                            Button(role: .destructive) { update { $0.specialists.remove(at: idx) } }
                                label: { Image(systemName: "minus.circle.fill").foregroundColor(.red) }
                                .buttonStyle(.plain)
                        }
                        TextField("Notes", text: Binding(
                            get: { live.specialists[safe: idx]?.notes ?? "" },
                            set: { v in update { $0.specialists[idx].notes = v } }
                        )).textFieldStyle(.roundedBorder).font(.callout)
                    }
                    .padding(.bottom, 6)
                    if idx < p.specialists.count - 1 { Divider() }
                }
                Button { update { $0.specialists.append(Specialist()) } }
                    label: { Label("Add Specialist", systemImage: "plus.circle.fill") }
                    .buttonStyle(.bordered).tint(.accentColor)
                    .padding(.top, p.specialists.isEmpty ? 0 : 8)
            }

            // ── Other Service Providers ────────────────────────────────────
            SectionHeader(title: "Other Service Providers", icon: "building.2")
            FormCard {
                ForEach(p.serviceProviders.indices, id: \.self) { idx in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            TextField("Organization", text: Binding(
                                get: { live.serviceProviders[safe: idx]?.organization ?? "" },
                                set: { v in update { $0.serviceProviders[idx].organization = v } }
                            )).textFieldStyle(.roundedBorder)
                            TextField("Primary Contact", text: Binding(
                                get: { live.serviceProviders[safe: idx]?.primaryContact ?? "" },
                                set: { v in update { $0.serviceProviders[idx].primaryContact = v } }
                            )).textFieldStyle(.roundedBorder)
                            TextField("Phone", text: Binding(
                                get: { live.serviceProviders[safe: idx]?.phone ?? "" },
                                set: { v in update { $0.serviceProviders[idx].phone = v } }
                            )).textFieldStyle(.roundedBorder).frame(width: 130)
                            Button(role: .destructive) { update { $0.serviceProviders.remove(at: idx) } }
                                label: { Image(systemName: "minus.circle.fill").foregroundColor(.red) }
                                .buttonStyle(.plain)
                        }
                        TextField("Services Provided", text: Binding(
                            get: { live.serviceProviders[safe: idx]?.services ?? "" },
                            set: { v in update { $0.serviceProviders[idx].services = v } }
                        )).textFieldStyle(.roundedBorder).font(.callout)
                        TextField("Notes", text: Binding(
                            get: { live.serviceProviders[safe: idx]?.notes ?? "" },
                            set: { v in update { $0.serviceProviders[idx].notes = v } }
                        )).textFieldStyle(.roundedBorder).font(.callout)
                    }
                    .padding(.bottom, 6)
                    if idx < p.serviceProviders.count - 1 { Divider() }
                }
                Button { update { $0.serviceProviders.append(ServiceProvider()) } }
                    label: { Label("Add Service Provider", systemImage: "plus.circle.fill") }
                    .buttonStyle(.bordered).tint(.accentColor)
                    .padding(.top, p.serviceProviders.isEmpty ? 0 : 8)
            }

            // ── Assistive Devices ──────────────────────────────────────────
            SectionHeader(title: "Assistive Devices & Support Services", icon: "figure.roll")
            FormCard {
                ForEach(p.assistiveDevices.indices, id: \.self) { idx in
                    HStack(spacing: 10) {
                        Picker("Device", selection: Binding(
                            get: { live.assistiveDevices[safe: idx]?.deviceName ?? "" },
                            set: { v in update { $0.assistiveDevices[idx].deviceName = v } }
                        )) {
                            Text("— Select —").tag("")
                            ForEach(COMMON_ASSISTIVE_DEVICES, id: \.self) { Text($0).tag($0) }
                        }.frame(minWidth: 200)
                        TextField("Notes / details", text: Binding(
                            get: { live.assistiveDevices[safe: idx]?.notes ?? "" },
                            set: { v in update { $0.assistiveDevices[idx].notes = v } }
                        )).textFieldStyle(.roundedBorder)
                        Button(role: .destructive) { update { $0.assistiveDevices.remove(at: idx) } }
                            label: { Image(systemName: "minus.circle.fill").foregroundColor(.red) }
                            .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                    if idx < p.assistiveDevices.count - 1 { Divider() }
                }
                Button { update { $0.assistiveDevices.append(AssistiveDevice()) } }
                    label: { Label("Add Assistive Device / Support Service", systemImage: "plus.circle.fill") }
                    .buttonStyle(.bordered).tint(.accentColor)
                    .padding(.top, p.assistiveDevices.isEmpty ? 0 : 8)
            }

            // ── Medications ────────────────────────────────────────────────
            SectionHeader(title: "Medication List", icon: "pills.fill")
            MedicationPanel(participantID: participant.id)
        }
    }
}

// Safe subscript — prevents index-out-of-bounds on rapid mutations
extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

struct ParticipantEditSheet: View {
    @EnvironmentObject var store: AppStore
    let participant: Participant
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                ParticipantProfileEditor(participant: participant)
                    .padding(24)
            }
            .navigationTitle("Edit Participant Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(minWidth: 800, minHeight: 600)
    }
}


struct StandaloneScalesView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 64)).foregroundColor(.teal.opacity(0.6))
            Text("Clinical Scales")
                .font(.largeTitle).bold()
            Text("Open an assessment from the sidebar and navigate to the\n\"Clinical Scales\" section to administer scales.\nScale results feed directly into CFA score suggestions.")
                .font(.callout).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.pageBackground)
        .navigationTitle("Clinical Scales")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Shared helpers
// ─────────────────────────────────────────────────────────────────────────────

struct QuickAction: View {
    let label: String
    let sub: String
    let icon: String
    let color: Color
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(color.opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.title3).foregroundColor(color)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.headline).foregroundColor(.primary)
                    Text(sub).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardBackground)
            .cornerRadius(12)
            .shadow(color: .black.opacity(isHovered ? 0.12 : 0.07), radius: isHovered ? 8 : 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// StatCard removed — use participant quick-find as primary dashboard widget

extension View {
    func dashboardSection() -> some View {
        self
            .padding(16)
            .background(Color.cardBackground)
            .cornerRadius(14)
            .shadow(color: .black.opacity(0.07), radius: 6, x: 0, y: 2)
    }
}


// MARK: - Participant Task Tracking

private func taskStatusColor(_ status: ParticipantTaskStatus) -> Color {
    switch status {
    case .inProgress: return .orange
    case .onHold: return .yellow
    case .completed: return .green
    case .deferred: return .gray
    }
}

private func taskAssigneeColor(_ assignee: ParticipantTaskAssignee) -> Color {
    switch assignee {
    case .staff: return .blue
    case .participant: return .purple
    }
}

private func taskIsOverdue(_ task: ParticipantTask) -> Bool {
    guard task.status != .completed else { return false }
    let f = DateFormatter(); f.dateFormat = "MM/dd/yyyy"
    guard let d = f.date(from: task.dueDate) else { return false }
    return Calendar.current.startOfDay(for: d) < Calendar.current.startOfDay(for: Date())
}

private func taskExportText(_ task: ParticipantTask, participantName: String) -> String {
    var lines: [String] = []
    let D = String(repeating: "─", count: 72)
    lines += [D, "TASK / ACTION ITEM SUMMARY", D, ""]
    lines.append("Participant: \(participantName)")
    lines.append("Task: \(task.title.isEmpty ? "[Untitled Task]" : task.title)")
    lines.append("Assigned To: \(task.assignedTo.label)")
    lines.append("Due Date: \(task.dueDate)")
    lines.append("Status: \(task.status.rawValue)")
    if !task.detail.isEmpty { lines += ["", "Description:", task.detail] }
    if !task.resolutionNote.isEmpty { lines += ["", "Resolution / Outcome:", task.resolutionNote] }
    lines += ["", "Status Updates:"]
    if task.updates.isEmpty {
        lines.append("[No status updates documented]")
    } else {
        for update in task.updates.sorted(by: { $0.date < $1.date }) {
            lines.append("• \(update.date.isEmpty ? "[No date]" : update.date)")
            if update.reminderSent { lines.append("  - Sent email / reminder") }
            if update.waitingForResponse { lines.append("  - Waiting for response") }
            if update.noMovement { lines.append("  - No movement toward resolution") }
            if !update.note.isEmpty { lines.append("  - Note: \(update.note)") }
        }
    }
    lines += ["", "Document generated: \(Date())"]
    return lines.joined(separator: "\n")
}

private func taskCollectionExportText(_ tasks: [ParticipantTask], participantName: String) -> String {
    let outstanding = tasks.filter { $0.status != .completed }
    var lines: [String] = []
    let D = String(repeating: "═", count: 72)
    lines += [D, "OUTSTANDING TASKS / ACTION ITEMS", D, ""]
    lines.append("Participant: \(participantName)")
    lines.append("Outstanding Task Count: \(outstanding.count)")
    lines.append("")
    if outstanding.isEmpty {
        lines.append("[No outstanding tasks documented]")
    } else {
        for (index, task) in outstanding.enumerated() {
            if index > 0 { lines += ["", String(repeating: "─", count: 72), ""] }
            lines.append(taskExportText(task, participantName: participantName))
        }
    }
    return lines.joined(separator: "\n")
}

struct ParticipantTasksCard: View {
    @EnvironmentObject var store: AppStore
    let participantID: UUID
    @State private var draftTask: ParticipantTask? = nil
    @State private var showOutstandingExport = false

    var participant: Participant? { store.participant(for: participantID) }
    var tasks: [ParticipantTask] { store.tasks(for: participantID) }
    var outstandingTasks: [ParticipantTask] { tasks.filter { $0.status != .completed } }
    var completedTasks: [ParticipantTask] { tasks.filter { $0.status == .completed } }
    var myOutstandingTasks: [ParticipantTask] { outstandingTasks.filter { $0.assignedTo == .staff } }
    var participantOutstandingTasks: [ParticipantTask] { outstandingTasks.filter { $0.assignedTo == .participant } }

    var participantName: String { participant?.displayName ?? "Participant" }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Label("Tasks", systemImage: "checklist")
                    .font(.headline)
                Spacer()
                if !outstandingTasks.isEmpty {
                    Button {
                        showOutstandingExport = true
                    } label: {
                        Label("Export Outstanding", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
                Button {
                    var t = store.addTask(for: participantID, assignedTo: .staff)
                    if let p = participant { t.participantID = p.id }
                    draftTask = t
                } label: {
                    Label("New Task", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            HStack(spacing: 10) {
                TaskSummaryChip(title: "Assigned to Me", count: myOutstandingTasks.count, color: .blue)
                TaskSummaryChip(title: "Assigned to Participant", count: participantOutstandingTasks.count, color: .purple)
                TaskSummaryChip(title: "Completed", count: completedTasks.count, color: .green)
            }

            if tasks.isEmpty {
                Text("No action items documented yet.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Color.sectionFill)
                    .cornerRadius(10)
            } else {
                HStack(alignment: .top, spacing: 14) {
                    ParticipantTaskGroup(title: "Assigned to Me", tasks: myOutstandingTasks)
                    ParticipantTaskGroup(title: "Assigned to Participant", tasks: participantOutstandingTasks)
                }
                if !completedTasks.isEmpty {
                    ParticipantTaskGroup(title: "Completed", tasks: completedTasks)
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
        .sheet(isPresented: $showOutstandingExport) {
            TaskExportSheet(text: taskCollectionExportText(outstandingTasks, participantName: participantName), onClose: { showOutstandingExport = false }, title: "Outstanding Tasks Export")
        }
    }
}

struct TaskSummaryChip: View {
    let title: String
    let count: Int
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text("\(count)")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(color.opacity(0.12))
                .foregroundColor(color)
                .cornerRadius(8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.sectionFill)
        .cornerRadius(10)
    }
}

struct ParticipantTaskGroup: View {
    let title: String
    let tasks: [ParticipantTask]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.subheadline).bold()
                Spacer()
                Text("\(tasks.count)").font(.caption).foregroundColor(.secondary)
            }
            if tasks.isEmpty {
                Text(title == "Completed" ? "No completed tasks." : "No outstanding tasks.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.leading, 2)
            } else {
                ForEach(tasks) { task in
                    ParticipantTaskRow(task: task)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct ParticipantTaskRow: View {
    @EnvironmentObject var store: AppStore
    let task: ParticipantTask
    @State private var expanded = false
    @State private var showEditor = false
    @State private var showExport = false

    var participantName: String {
        store.participant(for: task.participantID)?.displayName ?? "Participant"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                expanded.toggle()
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(task.title.isEmpty ? "Untitled Task" : task.title)
                                .font(.subheadline).bold()
                                .foregroundColor(.primary)
                            if taskIsOverdue(task) {
                                Text("OVERDUE")
                                    .font(.caption2).bold()
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.red.opacity(0.15))
                                    .foregroundColor(.red)
                                    .cornerRadius(6)
                            }
                        }
                        HStack(spacing: 6) {
                            Text(task.assignedTo.label)
                                .font(.caption)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(taskAssigneeColor(task.assignedTo).opacity(0.12))
                                .foregroundColor(taskAssigneeColor(task.assignedTo))
                                .cornerRadius(6)
                            Text(task.status.rawValue)
                                .font(.caption)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(taskStatusColor(task.status).opacity(0.12))
                                .foregroundColor(taskStatusColor(task.status))
                                .cornerRadius(6)
                            if !task.dueDate.isEmpty {
                                Text("Due Date: \(task.dueDate)")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary)
                }
                .padding(12)
                .background(taskIsOverdue(task) ? Color.red.opacity(0.06) : Color.sectionFill)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(taskIsOverdue(task) ? Color.red.opacity(0.35) : Color.gray.opacity(0.15), lineWidth: 1))
                .cornerRadius(10)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    if !task.detail.isEmpty {
                        Text(task.detail).font(.callout)
                    }
                    HStack(spacing: 8) {
                        Button("Edit") { showEditor = true }.buttonStyle(.bordered)
                        Button("Export Text") { showExport = true }.buttonStyle(.bordered)
                        Menu("Status") {
                            ForEach(ParticipantTaskStatus.allCases, id: \.self) { status in
                                Button(status.rawValue) {
                                    var t = task; t.status = status
                                    if status == .completed && t.resolutionNote.isEmpty {
                                        t.resolutionNote = "Completed on \(DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none))."
                                    }
                                    store.updateTask(t)
                                }
                            }
                        }
                        Button(role: .destructive) { store.deleteTask(task) } label: { Text("Delete") }
                            .buttonStyle(.bordered)
                    }
                    TaskUpdatesSection(task: task)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showEditor) {
            ParticipantTaskEditorSheet(participantID: task.participantID, taskID: task.id)
                .environmentObject(store)
        }
        .sheet(isPresented: $showExport) {
            TaskExportSheet(text: taskExportText(task, participantName: participantName), onClose: { showExport = false }, title: "Task Export")
        }
    }
}

struct TaskUpdatesSection: View {
    @EnvironmentObject var store: AppStore
    let task: ParticipantTask
    @State private var newDate = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
    @State private var newNote = ""
    @State private var reminderSent = false
    @State private var waitingForResponse = false
    @State private var noMovement = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Status Updates").font(.subheadline).bold()
            if task.updates.isEmpty {
                Text("No status updates documented.")
                    .font(.caption).foregroundColor(.secondary)
            } else {
                ForEach(task.updates.sorted(by: { $0.date > $1.date })) { update in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(update.date.isEmpty ? "[No date]" : update.date).font(.caption).bold()
                            HStack(spacing: 8) {
                                if update.reminderSent { Label("Sent email / reminder", systemImage: "bell.badge") }
                                if update.waitingForResponse { Label("Waiting", systemImage: "hourglass") }
                                if update.noMovement { Label("No movement", systemImage: "pause.circle") }
                            }
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            if !update.note.isEmpty { Text(update.note).font(.caption) }
                        }
                        Spacer()
                        Button(role: .destructive) {
                            var t = task
                            t.updates.removeAll { $0.id == update.id }
                            store.updateTask(t)
                        } label: { Image(systemName: "trash") }
                        .buttonStyle(.plain)
                    }
                    .padding(8)
                    .background(Color.sectionFill)
                    .cornerRadius(8)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                TextField("Update date", text: $newDate)
                TextField("Status update note", text: $newNote, axis: .vertical)
                    .lineLimit(2...4)
                HStack {
                    Toggle("Sent email / reminder", isOn: $reminderSent)
                    Toggle("Waiting for response", isOn: $waitingForResponse)
                    Toggle("No movement", isOn: $noMovement)
                }
                .toggleStyle(.checkbox)
                Button("Add Update") {
                    var t = task
                    t.updates.insert(ParticipantTaskUpdate(date: newDate, note: newNote, reminderSent: reminderSent, waitingForResponse: waitingForResponse, noMovement: noMovement), at: 0)
                    store.updateTask(t)
                    newNote = ""; reminderSent = false; waitingForResponse = false; noMovement = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(10)
            .background(Color.cardBackground)
            .cornerRadius(10)
        }
    }
}

struct ParticipantTaskEditorSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    let participantID: UUID
    let taskID: UUID

    @State private var title = ""
    @State private var detail = ""
    @State private var assignedTo: ParticipantTaskAssignee = .staff
    @State private var dueDate = ""
    @State private var status: ParticipantTaskStatus = .inProgress
    @State private var resolutionNote = ""

    var task: ParticipantTask? { store.task(participantID: participantID, taskID: taskID) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Task / Action Item").font(.title2).bold()
            TextField("Task title", text: $title)
            TextField("Description", text: $detail, axis: .vertical)
                .lineLimit(3...6)
            Picker("Assigned To", selection: $assignedTo) {
                ForEach(ParticipantTaskAssignee.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Status", selection: $status) {
                ForEach(ParticipantTaskStatus.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Due Date")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("MM/DD/YYYY", text: $dueDate)
            }
            TextField("Resolution / outcome note", text: $resolutionNote, axis: .vertical)
                .lineLimit(2...5)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save") {
                    guard var task = task else { dismiss(); return }
                    task.title = title
                    task.detail = detail
                    task.assignedTo = assignedTo
                    task.status = status
                    task.dueDate = dueDate
                    task.resolutionNote = resolutionNote
                    store.updateTask(task)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 420)
        .onAppear {
            guard let task else { return }
            title = task.title
            detail = task.detail
            assignedTo = task.assignedTo
            dueDate = task.dueDate
            status = task.status
            resolutionNote = task.resolutionNote
        }
    }
}

struct TaskExportSheet: View {
    let text: String
    let onClose: () -> Void
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .buttonStyle(.bordered)
                Button("Close") { onClose() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Color.cardBackground)

            Divider()

            ScrollView {
                Text(text)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
            }
        }
        .frame(minWidth: 700, minHeight: 620)
    }
}
