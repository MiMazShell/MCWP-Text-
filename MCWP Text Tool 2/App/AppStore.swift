// AppStore.swift
// Central state management. All views read from and write to this object.

import SwiftUI
import Combine

@MainActor
class AppStore: ObservableObject {

    // ── Persisted data ────────────────────────────────────────────────────────
    @Published var participants: [Participant]      = []
    @Published var assessments: [AssessmentRecord] = []
    @Published var monthlyCheckIns: [MonthlyCheckIn] = []
    @Published var carePlans: [CarePlan]            = []
    @Published var carePlanReviews: [CarePlanReview] = []
    @Published var standaloneScales: [StandaloneScaleRecord] = []

    // ── Navigation ────────────────────────────────────────────────────────────
    @Published var activeAssessmentID: UUID?
    @Published var activeCheckInID: UUID?

    // ── Persistence keys ──────────────────────────────────────────────────────
    private let participantsKey     = "mcwp_participants"
    private let assessmentsKey      = "mcwp_assessments"
    private let checkInsKey         = "mcwp_checkins"
    private let carePlansKey        = "mcwp_careplans"
    private let reviewsKey          = "mcwp_careplan_reviews"
    private let standaloneScalesKey = "mcwp_standalone_scales"

    init() {
        load()
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Participant CRUD (soft delete)
    // ─────────────────────────────────────────────────────────────────────────

    func newParticipant() -> Participant {
        let p = Participant()
        participants.append(p)
        save()
        return p
    }

    func update(_ participant: Participant) {
        if let idx = participants.firstIndex(where: { $0.id == participant.id }) {
            participants[idx] = participant

            // Keep non-finalized assessments aligned with the participant profile,
            // including participant-level medical history and HIV summary edits made outside an assessment.
            for aIdx in assessments.indices where assessments[aIdx].participantID == participant.id && !assessments[aIdx].isDeleted && assessments[aIdx].status != .finalized {
                assessments[aIdx].medicalHistory = participant.medicalHistory
                assessments[aIdx].hivInfo.cd4Count = participant.cd4
                assessments[aIdx].hivInfo.viralLoad = participant.viralLoad
                assessments[aIdx].hivInfo.virallySuppressed = participant.virallySuppressed
                assessments[aIdx].hivInfo.onART = participant.onART
                assessments[aIdx].hivInfo.artRegimen = participant.artSummary
                if let latestLab = participant.hivLabHistory.sorted(by: { participantLabDate($0.collectedDate) > participantLabDate($1.collectedDate) }).first {
                    assessments[aIdx].hivInfo.cd4Date = latestLab.collectedDate
                    assessments[aIdx].hivInfo.viralLoadDate = latestLab.collectedDate
                }
                assessments[aIdx].updatedAt = Date()
            }

            save()
        }
    }

    func delete(_ participant: Participant) {
        if let idx = participants.firstIndex(where: { $0.id == participant.id }) {
            participants[idx].isDeleted = true
            participants[idx].deletedAt = Date()
            for i in assessments.indices where assessments[i].participantID == participant.id {
                assessments[i].isDeleted = true; assessments[i].deletedAt = Date()
            }
            for i in monthlyCheckIns.indices where monthlyCheckIns[i].participantID == participant.id {
                monthlyCheckIns[i].isDeleted = true; monthlyCheckIns[i].deletedAt = Date()
            }
            for i in carePlans.indices where carePlans[i].participantID == participant.id {
                carePlans[i].isDeleted = true; carePlans[i].deletedAt = Date()
            }
            save()
        }
    }

    func restore(_ participant: Participant) {
        if let idx = participants.firstIndex(where: { $0.id == participant.id }) {
            participants[idx].isDeleted = false; participants[idx].deletedAt = nil
            for i in assessments.indices where assessments[i].participantID == participant.id {
                assessments[i].isDeleted = false; assessments[i].deletedAt = nil
            }
            for i in monthlyCheckIns.indices where monthlyCheckIns[i].participantID == participant.id {
                monthlyCheckIns[i].isDeleted = false; monthlyCheckIns[i].deletedAt = nil
            }
            save()
        }
    }

    func permanentlyDelete(_ participant: Participant) {
        participants.removeAll    { $0.id == participant.id }
        assessments.removeAll     { $0.participantID == participant.id }
        monthlyCheckIns.removeAll { $0.participantID == participant.id }
        carePlans.removeAll       { $0.participantID == participant.id }
        save()
    }

    func participant(for id: UUID) -> Participant? {
        participants.first { $0.id == id && !$0.isDeleted }
    }

    private func participantLabDate(_ raw: String) -> Date {
        let short = DateFormatter()
        short.dateFormat = "MM/dd/yyyy"
        if let d = short.date(from: raw) { return d }
        let full = DateFormatter()
        full.dateStyle = .full
        if let d = full.date(from: raw) { return d }
        return .distantPast
    }


    /// Sync a participant's quick-access fields from a completed assessment
    func syncParticipantFromAssessment(_ assessment: AssessmentRecord) {
        guard var p = participant(for: assessment.participantID) else { return }
        let d = assessment.demographics
        if !d.firstName.isEmpty       { p.firstName       = d.firstName }
        if !d.lastName.isEmpty        { p.lastName        = d.lastName }
        if !d.preferredName.isEmpty   { p.preferredName   = d.preferredName }
        if !d.dateOfBirth.isEmpty     { p.dateOfBirth     = d.dateOfBirth }
        if !d.mediCalID.isEmpty       { p.mediCalID       = d.mediCalID }
        if !d.primaryPhone.isEmpty    { p.primaryPhone    = d.primaryPhone }
        if !d.email.isEmpty           { p.email           = d.email }
        if !d.livingSituation.isEmpty { p.livingSituation = d.livingSituation }
        let h = assessment.hivInfo
        if !h.diagnosisDate.isEmpty { p.hivDxDate = h.diagnosisDate }
        if !h.cd4Count.isEmpty      { p.cd4       = h.cd4Count }
        if !h.viralLoad.isEmpty     { p.viralLoad = h.viralLoad }
        p.onART             = h.onART
        p.virallySuppressed = h.virallySuppressed
        if !h.cd4Count.isEmpty || !h.viralLoad.isEmpty {
            let labDate = !h.viralLoadDate.isEmpty ? h.viralLoadDate : h.cd4Date
            let candidate = HIVLabEntry(
                collectedDate: labDate,
                cd4: h.cd4Count,
                viralLoad: h.viralLoad,
                virallySuppressed: h.virallySuppressed,
                notes: "Imported from assessment dated \(assessment.assessDate)."
            )
            if !p.hivLabHistory.contains(where: { $0.collectedDate == candidate.collectedDate && $0.cd4 == candidate.cd4 && $0.viralLoad == candidate.viralLoad && $0.virallySuppressed == candidate.virallySuppressed }) {
                p.hivLabHistory.insert(candidate, at: 0)
            }
        }
        if !h.artRegimen.isEmpty    { p.artRegimen = h.artRegimen }
        if !assessment.nurseName.isEmpty { p.primaryNurseName = assessment.nurseName }
        if !assessment.providers.hivSpecialist.name.isEmpty {
            p.hivSpecialistName = assessment.providers.hivSpecialist.name
        }

        // Keep participant medical history aligned with the assessment copy.
        if medicalHistoryHasContent(assessment.medicalHistory) {
            p.medicalHistory = assessment.medicalHistory
        }

        // Sync functional data from scales
        if assessment.scales.katzCompleted {
            p.lastKatzTotal = assessment.scales.katz.total
            p.lastKatzInterpretation = assessment.scales.katz.interpretation
            p.lastScalesDate = assessment.assessDate
        }
        if assessment.scales.lawtonCompleted {
            p.lastLawtonTotal = assessment.scales.lawton.total
            p.lastLawtonInterpretation = assessment.scales.lawton.interpretation
            if p.lastScalesDate.isEmpty { p.lastScalesDate = assessment.assessDate }
        }
        update(p)
    }

    private func medicalHistoryHasContent(_ history: MedicalHistory) -> Bool {
        !history.systems.isEmpty ||
        !history.additionalConditions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !history.additionalProcedures.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !history.hospitalizations.isEmpty ||
        !history.finalNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Linked record creation (tied to a participant)
    // ─────────────────────────────────────────────────────────────────────────

    
    private func latestLabEntry(for participant: Participant) -> HIVLabEntry? {
        participant.hivLabHistory
            .sorted { lhs, rhs in
                let ld = lhs.collectedDate.trimmingCharacters(in: .whitespacesAndNewlines)
                let rd = rhs.collectedDate.trimmingCharacters(in: .whitespacesAndNewlines)
                if ld == rd { return lhs.createdAt > rhs.createdAt }
                if ld.isEmpty { return false }
                if rd.isEmpty { return true }
                return ld > rd
            }
            .first
    }

func newAssessment(for participant: Participant? = nil) -> AssessmentRecord {
        var a = AssessmentRecord()
        a.assessDate = formattedToday()
        if let p = participant {
            a.participantID = p.id
            // Pre-fill demographics from participant profile
            a.demographics.firstName      = p.firstName
            a.demographics.lastName       = p.lastName
            a.demographics.preferredName  = p.preferredName
            a.demographics.dateOfBirth    = p.dateOfBirth
            a.demographics.mediCalID      = p.mediCalID
            a.demographics.primaryPhone   = p.primaryPhone
            a.demographics.email          = p.email
            a.demographics.livingSituation = p.livingSituation
            a.hivInfo.diagnosisDate       = p.hivDxDate
            a.hivInfo.cd4Count            = p.cd4
            a.hivInfo.viralLoad           = p.viralLoad
            a.hivInfo.onART               = p.onART
            a.hivInfo.artRegimen          = p.artSummary
            a.hivInfo.virallySuppressed   = p.virallySuppressed
            if let latestLab = latestLabEntry(for: p) {
                a.hivInfo.cd4Date = latestLab.collectedDate
                a.hivInfo.viralLoadDate = latestLab.collectedDate
            }
            a.nurseName                   = p.primaryNurseName
            a.providers.hivSpecialist.name = p.hivSpecialistName
            a.medicalHistory               = p.medicalHistory
        }
        assessments.append(a)
        save()
        return a
    }

    func newCheckIn(for participant: Participant? = nil) -> MonthlyCheckIn {
        var c = MonthlyCheckIn()
        c.contactDate = formattedToday()
        c.nutritionVoucherNote = MonthlyCheckIn.defaultNutritionVoucher
        c.transportVoucherNote = MonthlyCheckIn.defaultTransportVoucher
        if let p = participant {
            c.participantID    = p.id
            c.participantName  = p.fullName
            c.nurseName        = p.primaryNurseName
            // Pre-fill HIV labs from most recent assessment or participant profile
            if let latestAssessment = assessments(for: p).first {
                c.cd4Count    = latestAssessment.hivInfo.cd4Count
                c.cd4Date     = latestAssessment.hivInfo.cd4Date
                c.viralLoad   = latestAssessment.hivInfo.viralLoad
                c.viralLoadDate = latestAssessment.hivInfo.viralLoadDate
                c.onART       = latestAssessment.hivInfo.onART
                c.artRegimen  = latestAssessment.hivInfo.artRegimen
            } else {
                c.cd4Count    = p.cd4
                c.viralLoad   = p.viralLoad
                c.onART       = p.onART
                c.artRegimen  = p.artSummary
            }
            c.calFreshExpireDate = p.calFreshExpireDate
            c.calFreshAwardAmount = p.calFreshAwardAmount
            c.supplementalFoodCardAmount = p.supplementalFoodCardAmount
            c.transportationSupport = p.transportationSupport
            c.voucherDispenseMethod = "Deliver"
        }
        monthlyCheckIns.append(c)
        save()
        return c
    }

    // Records linked to a participant
    func assessments(for participant: Participant) -> [AssessmentRecord] {
        assessments.filter { $0.participantID == participant.id && !$0.isDeleted }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func checkIns(for participant: Participant) -> [MonthlyCheckIn] {
        monthlyCheckIns.filter { $0.participantID == participant.id && !$0.isDeleted }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func carePlans(for participant: Participant) -> [CarePlan] {
        carePlans.filter { $0.participantID == participant.id && !$0.isDeleted }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Care Plan CRUD
    // ─────────────────────────────────────────────────────────────────────────

    func newCarePlan(for participant: Participant? = nil) -> CarePlan {
        var cp = CarePlan()
        cp.planStartDate = formattedToday()
        if let p = participant {
            cp.participantID = p.id
            cp.rnCaseManager = p.primaryNurseName
        }
        carePlans.append(cp)
        save()
        return cp
    }

    func update(_ carePlan: CarePlan) {
        if let idx = carePlans.firstIndex(where: { $0.id == carePlan.id }) {
            var updated = carePlan
            updated.updatedAt = Date()
            carePlans[idx] = updated
            save()
        }
    }

    func delete(_ carePlan: CarePlan) {
        if let idx = carePlans.firstIndex(where: { $0.id == carePlan.id }) {
            carePlans[idx].isDeleted = true
            carePlans[idx].deletedAt = Date()
            save()
        }
    }

    func permanentlyDelete(_ carePlan: CarePlan) {
        carePlans.removeAll { $0.id == carePlan.id }
        carePlanReviews.removeAll { $0.carePlanID == carePlan.id }
        save()
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Care Plan Review CRUD
    // ─────────────────────────────────────────────────────────────────────────

    func newCarePlanReview(for participant: Participant, carePlan: CarePlan) -> CarePlanReview {
        var review = CarePlanReview()
        review.participantID = participant.id
        review.carePlanID    = carePlan.id
        review.reviewerName  = participant.primaryNurseName

        // Pre-populate with all active/ongoing problems from the care plan
        review.problemReviews = carePlan.problems
            .filter { $0.status == .active || $0.status == .ongoing }
            .map { problem in
                CarePlanReview.ProblemReview(
                    problemID:      problem.id,
                    problemTitle:   problem.title,
                    previousStatus: problem.status,
                    newStatus:      problem.status,
                    priorityRawValue: ProblemPriorityLevel.moderate.rawValue,
                    progressRawValue: ProblemProgressLevel.limited.rawValue
                )
            }
        carePlanReviews.append(review)
        save()
        return review
    }

    func update(_ review: CarePlanReview) {
        if let idx = carePlanReviews.firstIndex(where: { $0.id == review.id }) {
            var updated = review
            updated.updatedAt = Date()
            carePlanReviews[idx] = updated
            save()
        }
    }

    func delete(_ review: CarePlanReview) {
        if let idx = carePlanReviews.firstIndex(where: { $0.id == review.id }) {
            carePlanReviews[idx].isDeleted = true
            carePlanReviews[idx].deletedAt = Date()
            save()
        }
    }

    func restore(_ review: CarePlanReview) {
        if let idx = carePlanReviews.firstIndex(where: { $0.id == review.id }) {
            carePlanReviews[idx].isDeleted = false
            carePlanReviews[idx].deletedAt = nil
            save()
        }
    }

    func permanentlyDelete(_ review: CarePlanReview) {
        carePlanReviews.removeAll { $0.id == review.id }
        save()
    }

    func duplicate(_ review: CarePlanReview) -> CarePlanReview {
        var copy = review
        copy.id        = UUID()
        copy.createdAt = Date()
        copy.updatedAt = Date()
        copy.reviewDate = formattedToday()
        carePlanReviews.append(copy)
        save()
        return copy
    }

    func reviews(for participant: Participant) -> [CarePlanReview] {
        carePlanReviews
            .filter { $0.participantID == participant.id && !$0.isDeleted }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func reviews(for carePlan: CarePlan) -> [CarePlanReview] {
        carePlanReviews
            .filter { $0.carePlanID == carePlan.id && !$0.isDeleted }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func carePlanReview(for id: UUID) -> CarePlanReview? {
        carePlanReviews.first { $0.id == id && !$0.isDeleted }
    }

    func duplicate(_ carePlan: CarePlan) -> CarePlan {
        var copy = carePlan
        copy.id          = UUID()
        copy.createdAt   = Date()
        copy.updatedAt   = Date()
        copy.planStartDate = formattedToday()
        copy.seriesNumber = ""
        carePlans.append(copy)
        save()
        return copy
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Assessment CRUD (soft delete)
    // ─────────────────────────────────────────────────────────────────────────

    func newAssessment() -> AssessmentRecord { newAssessment(for: nil) }

    func update(_ assessment: AssessmentRecord) {
        if let idx = assessments.firstIndex(where: { $0.id == assessment.id }) {
            var updated = assessment
            updated.updatedAt = Date()
            assessments[idx] = updated
            syncParticipantFromAssessment(updated)
            save()
        }
    }

    func delete(_ assessment: AssessmentRecord) {
        if let idx = assessments.firstIndex(where: { $0.id == assessment.id }) {
            assessments[idx].isDeleted = true
            assessments[idx].deletedAt = Date()
            save()
        }
    }

    func restore(_ assessment: AssessmentRecord) {
        if let idx = assessments.firstIndex(where: { $0.id == assessment.id }) {
            assessments[idx].isDeleted = false
            assessments[idx].deletedAt = nil
            save()
        }
    }

    func permanentlyDelete(_ assessment: AssessmentRecord) {
        assessments.removeAll { $0.id == assessment.id }
        save()
    }

    func assessment(for id: UUID) -> AssessmentRecord? {
        assessments.first { $0.id == id && !$0.isDeleted }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Monthly Check-In CRUD (soft delete)
    // ─────────────────────────────────────────────────────────────────────────

    func newCheckIn() -> MonthlyCheckIn { newCheckIn(for: nil) }

    func update(_ checkIn: MonthlyCheckIn) {
        if let idx = monthlyCheckIns.firstIndex(where: { $0.id == checkIn.id }) {
            monthlyCheckIns[idx] = checkIn
            save()
        }
    }

    func delete(_ checkIn: MonthlyCheckIn) {
        if let idx = monthlyCheckIns.firstIndex(where: { $0.id == checkIn.id }) {
            monthlyCheckIns[idx].isDeleted = true
            monthlyCheckIns[idx].deletedAt = Date()
            save()
        }
    }

    func restore(_ checkIn: MonthlyCheckIn) {
        if let idx = monthlyCheckIns.firstIndex(where: { $0.id == checkIn.id }) {
            monthlyCheckIns[idx].isDeleted = false
            monthlyCheckIns[idx].deletedAt = nil
            save()
        }
    }

    func permanentlyDelete(_ checkIn: MonthlyCheckIn) {
        monthlyCheckIns.removeAll { $0.id == checkIn.id }
        save()
    }

    /// Convenience: mutate a participant by ID then save
    func update(withParticipant id: UUID, _ transform: (inout Participant) -> Void) {
        guard let idx = participants.firstIndex(where: { $0.id == id }) else { return }
        transform(&participants[idx])
        save()
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Medications (Participant-level)
    // ─────────────────────────────────────────────────────────────────────────

    func addMedication(_ med: MedicationEntry, participantID: UUID) {
        update(withParticipant: participantID) { $0.medications.append(med) }
    }

    func updateMedication(_ med: MedicationEntry, participantID: UUID) {
        update(withParticipant: participantID) { p in
            if let idx = p.medications.firstIndex(where: { $0.id == med.id }) {
                p.medications[idx] = med
            }
        }
    }

    func discontinueMedication(_ medID: UUID, participantID: UUID, date: String = "") {
        update(withParticipant: participantID) { p in
            if let idx = p.medications.firstIndex(where: { $0.id == medID }) {
                p.medications[idx].isActive = false
                p.medications[idx].discontinuedDate = date.isEmpty ? formattedToday() : date
            }
        }
    }

    func removeMedication(_ medID: UUID, participantID: UUID) {
        update(withParticipant: participantID) { $0.medications.removeAll { $0.id == medID } }
    }

    // MARK: – Medical History (Participant-level)

    /// Add or update a diagnosis on the participant's standalone medical history.
    /// If the system doesn't exist yet, it creates one.
    func addDiagnosis(_ name: String, status: String = "Active", toSystem systemName: String, participantID: UUID) {
        guard let idx = participants.firstIndex(where: { $0.id == participantID }) else { return }
        var p = participants[idx]
        if let sysIdx = p.medicalHistory.systems.firstIndex(where: { $0.systemName == systemName }) {
            // Only add if not already present
            if !p.medicalHistory.systems[sysIdx].diagnoses.contains(where: { $0.name == name }) {
                p.medicalHistory.systems[sysIdx].diagnoses.append(DiagnosisEntry(name: name, status: status))
            } else {
                // Update status if already present
                if let dIdx = p.medicalHistory.systems[sysIdx].diagnoses.firstIndex(where: { $0.name == name }) {
                    p.medicalHistory.systems[sysIdx].diagnoses[dIdx].status = status
                }
            }
        } else {
            var sys = BodySystemRecord()
            sys.systemName = systemName
            sys.diagnoses = [DiagnosisEntry(name: name, status: status)]
            p.medicalHistory.systems.append(sys)
        }
        participants[idx] = p
        save()
    }

    /// Remove a diagnosis from the participant's medical history
    func removeDiagnosis(_ diagnosisID: UUID, participantID: UUID) {
        guard let idx = participants.firstIndex(where: { $0.id == participantID }) else { return }
        var p = participants[idx]
        for sysIdx in p.medicalHistory.systems.indices {
            p.medicalHistory.systems[sysIdx].diagnoses.removeAll { $0.id == diagnosisID }
        }
        participants[idx] = p
        save()
    }

    /// Update a diagnosis status on the participant's medical history
    func updateDiagnosisStatus(_ diagnosisID: UUID, status: String, participantID: UUID) {
        guard let idx = participants.firstIndex(where: { $0.id == participantID }) else { return }
        var p = participants[idx]
        for sysIdx in p.medicalHistory.systems.indices {
            if let dIdx = p.medicalHistory.systems[sysIdx].diagnoses.firstIndex(where: { $0.id == diagnosisID }) {
                p.medicalHistory.systems[sysIdx].diagnoses[dIdx].status = status
            }
        }
        participants[idx] = p
        save()
    }

    // MARK: – Finalize / Unfinalize

    // ── Assessments ───────────────────────────────────────────────────────────
    func finalizeAssessment(_ a: AssessmentRecord, by nurseName: String) {
        if let idx = assessments.firstIndex(where: { $0.id == a.id }) {
            assessments[idx].status = .finalized
            assessments[idx].finalizedAt = Date()
            assessments[idx].finalizedBy = nurseName
            assessments[idx].updatedAt = Date()
            save()
        }
    }
    func unfinalizeAssessment(_ a: AssessmentRecord) {
        if let idx = assessments.firstIndex(where: { $0.id == a.id }) {
            assessments[idx].status = .inProgress
            assessments[idx].finalizedAt = nil
            assessments[idx].finalizedBy = ""
            assessments[idx].updatedAt = Date()
            save()
        }
    }
    /// Returns the in-progress assessment for a participant, if any
    func inProgressAssessment(for participantID: UUID) -> AssessmentRecord? {
        assessments.first {
            $0.participantID == participantID &&
            $0.status != .finalized &&
            !$0.isDeleted
        }
    }

    // ── Monthly Check-Ins ─────────────────────────────────────────────────────
    func finalizeCheckIn(_ c: MonthlyCheckIn, by nurseName: String) {
        if let idx = monthlyCheckIns.firstIndex(where: { $0.id == c.id }) {
            monthlyCheckIns[idx].isFinalized = true
            monthlyCheckIns[idx].finalizedAt = Date()
            monthlyCheckIns[idx].finalizedBy = nurseName
            save()
        }
    }
    func unfinalizeCheckIn(_ c: MonthlyCheckIn) {
        if let idx = monthlyCheckIns.firstIndex(where: { $0.id == c.id }) {
            monthlyCheckIns[idx].isFinalized = false
            monthlyCheckIns[idx].finalizedAt = nil
            monthlyCheckIns[idx].finalizedBy = ""
            save()
        }
    }
    /// Returns the in-progress check-in for a participant, if any
    func inProgressCheckIn(for participantID: UUID) -> MonthlyCheckIn? {
        monthlyCheckIns.first {
            $0.participantID == participantID &&
            !$0.isFinalized &&
            !$0.isDeleted
        }
    }

    // ── Care Plan Reviews ─────────────────────────────────────────────────────
    func finalizeReview(_ r: CarePlanReview, by nurseName: String) {
        if let idx = carePlanReviews.firstIndex(where: { $0.id == r.id }) {
            carePlanReviews[idx].isFinalized = true
            carePlanReviews[idx].finalizedAt = Date()
            carePlanReviews[idx].finalizedBy = nurseName
            carePlanReviews[idx].updatedAt = Date()
            save()
        }
    }
    func unfinalizeReview(_ r: CarePlanReview) {
        if let idx = carePlanReviews.firstIndex(where: { $0.id == r.id }) {
            carePlanReviews[idx].isFinalized = false
            carePlanReviews[idx].finalizedAt = nil
            carePlanReviews[idx].finalizedBy = ""
            carePlanReviews[idx].updatedAt = Date()
            save()
        }
    }
    /// Returns the in-progress care plan review for a participant, if any
    func inProgressReview(for participantID: UUID) -> CarePlanReview? {
        carePlanReviews.first {
            $0.participantID == participantID &&
            !$0.isFinalized &&
            !$0.isDeleted
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Recently Deleted
    // ─────────────────────────────────────────────────────────────────────────

    var recentlyDeletedParticipants: [Participant] {
        let cutoff = Date().addingTimeInterval(-10 * 86400)
        return participants.filter { $0.isDeleted && ($0.deletedAt ?? .distantPast) > cutoff }
    }
    var recentlyDeletedAssessments: [AssessmentRecord] {
        let cutoff = Date().addingTimeInterval(-10 * 86400)
        return assessments.filter { $0.isDeleted && ($0.deletedAt ?? .distantPast) > cutoff }
    }
    var recentlyDeletedCheckIns: [MonthlyCheckIn] {
        let cutoff = Date().addingTimeInterval(-10 * 86400)
        return monthlyCheckIns.filter { $0.isDeleted && ($0.deletedAt ?? .distantPast) > cutoff }
    }
    var hasRecentlyDeleted: Bool {
        !recentlyDeletedParticipants.isEmpty || !recentlyDeletedAssessments.isEmpty || !recentlyDeletedCheckIns.isEmpty
    }

    func purgeExpiredDeleted() {
        let cutoff = Date().addingTimeInterval(-10 * 86400)
        participants.removeAll    { $0.isDeleted && ($0.deletedAt ?? .distantPast) <= cutoff }
        assessments.removeAll     { $0.isDeleted && ($0.deletedAt ?? .distantPast) <= cutoff }
        monthlyCheckIns.removeAll { $0.isDeleted && ($0.deletedAt ?? .distantPast) <= cutoff }
        carePlans.removeAll       { $0.isDeleted && ($0.deletedAt ?? .distantPast) <= cutoff }
        save()
    }

    // Active (non-deleted) lists
    var activeParticipants: [Participant]     { participants.filter { !$0.isDeleted } }
    var activeAssessments: [AssessmentRecord] { assessments.filter { !$0.isDeleted } }
    var activeCheckIns: [MonthlyCheckIn]      { monthlyCheckIns.filter { !$0.isDeleted } }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Persistence
    // ─────────────────────────────────────────────────────────────────────────

    func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(participants) {
            UserDefaults.standard.set(data, forKey: participantsKey)
        }
        if let data = try? encoder.encode(assessments) {
            UserDefaults.standard.set(data, forKey: assessmentsKey)
        }
        if let data = try? encoder.encode(monthlyCheckIns) {
            UserDefaults.standard.set(data, forKey: checkInsKey)
        }
        if let data = try? encoder.encode(carePlans) {
            UserDefaults.standard.set(data, forKey: carePlansKey)
        }
        if let data = try? encoder.encode(carePlanReviews) {
            UserDefaults.standard.set(data, forKey: reviewsKey)
        }
        if let data = try? encoder.encode(standaloneScales) {
            UserDefaults.standard.set(data, forKey: standaloneScalesKey)
        }
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: participantsKey),
           let saved = try? decoder.decode([Participant].self, from: data) {
            participants = saved
        }
        if let data = UserDefaults.standard.data(forKey: assessmentsKey),
           let saved = try? decoder.decode([AssessmentRecord].self, from: data) {
            assessments = saved
        }
        if let data = UserDefaults.standard.data(forKey: checkInsKey),
           let saved = try? decoder.decode([MonthlyCheckIn].self, from: data) {
            monthlyCheckIns = saved
        }
        if let data = UserDefaults.standard.data(forKey: carePlansKey),
           let saved = try? decoder.decode([CarePlan].self, from: data) {
            carePlans = saved
        }
        if let data = UserDefaults.standard.data(forKey: reviewsKey),
           let saved = try? decoder.decode([CarePlanReview].self, from: data) {
            carePlanReviews = saved
        }
        if let data = UserDefaults.standard.data(forKey: standaloneScalesKey),
           let saved = try? decoder.decode([StandaloneScaleRecord].self, from: data) {
            standaloneScales = saved
        }
    }

    // MARK: – Standalone Scale CRUD
    func newStandaloneScale(for participant: Participant, scaleType: String) -> StandaloneScaleRecord {
        var r = StandaloneScaleRecord()
        r.participantID = participant.id
        r.scaleType = scaleType
        r.completedDate = formattedToday()
        standaloneScales.append(r)
        save()
        return r
    }

    func update(_ record: StandaloneScaleRecord) {
        if let idx = standaloneScales.firstIndex(where: { $0.id == record.id }) {
            standaloneScales[idx] = record
            save()
        }
    }

    func standaloneScales(for participant: Participant) -> [StandaloneScaleRecord] {
        standaloneScales.filter { $0.participantID == participant.id }
            .sorted { $0.completedDate > $1.completedDate }
    }



    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Participant Task Tracking
    // ─────────────────────────────────────────────────────────────────────────

    func tasks(for participantID: UUID) -> [ParticipantTask] {
        participant(for: participantID)?.tasks.sorted(by: { lhs, rhs in
            let ld = parseShortDate(lhs.dueDate) ?? .distantFuture
            let rd = parseShortDate(rhs.dueDate) ?? .distantFuture
            if ld == rd { return lhs.createdAt > rhs.createdAt }
            return ld < rd
        }) ?? []
    }

    func outstandingTasks(for participantID: UUID) -> [ParticipantTask] {
        tasks(for: participantID).filter { $0.status != .completed }
    }

    func addTask(for participantID: UUID, assignedTo: ParticipantTaskAssignee = .staff) -> ParticipantTask {
        guard var p = participant(for: participantID) else { return ParticipantTask() }
        var task = ParticipantTask()
        task.participantID = participantID
        task.assignedTo = assignedTo
        task.dueDate = formattedToday()
        p.tasks.insert(task, at: 0)
        update(p)
        return task
    }

    func updateTask(_ task: ParticipantTask) {
        guard var p = participant(for: task.participantID), let idx = p.tasks.firstIndex(where: { $0.id == task.id }) else { return }
        var t = task
        t.updatedAt = Date()
        p.tasks[idx] = t
        update(p)
    }

    func deleteTask(_ task: ParticipantTask) {
        guard var p = participant(for: task.participantID) else { return }
        p.tasks.removeAll { $0.id == task.id }
        update(p)
    }

    func task(participantID: UUID, taskID: UUID) -> ParticipantTask? {
        participant(for: participantID)?.tasks.first(where: { $0.id == taskID })
    }

    private func parseShortDate(_ raw: String) -> Date? {
        let f = DateFormatter()
        f.dateFormat = "MM/dd/yyyy"
        return f.date(from: raw)
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Serial Problem Progress History
    // ─────────────────────────────────────────────────────────────────────────

    /// One entry in a problem's chronological progress thread
    struct ProblemProgressEntry: Identifiable {
        let id: UUID
        let date: String
        let source: String          // "Check-In" / "Care Plan Review"
        let sourceID: UUID
        let note: String
        let status: String          // e.g. "Active", "Resolved", or ""
        let priority: Int?
        let progress: Int?
        let problemID: UUID
        let deferred: Bool
        let addressedAbove: Bool
    }

    /// All documented progress for a given problem ID across check-ins and care plan reviews,
    /// sorted chronologically (oldest first).
    func problemProgressHistory(problemID: UUID, participantID: UUID) -> [ProblemProgressEntry] {
        var entries = [ProblemProgressEntry]()
        let pid = problemID.uuidString

        // From monthly check-ins
        for ci in monthlyCheckIns where ci.participantID == participantID && !ci.isDeleted {
            let note   = ci.problemProgressNotes[pid] ?? ""
            let defer_ = ci.problemDeferred[pid] ?? false
            let above  = ci.problemAddressedAbove[pid] ?? false
            guard !note.isEmpty || defer_ || above else { continue }
            entries.append(ProblemProgressEntry(
                id: UUID(), date: ci.contactDate, source: "Check-In",
                sourceID: ci.id, note: note, status: "",
                priority: ci.problemPriority[pid], progress: ci.problemProgressScale[pid], problemID: problemID,
                deferred: defer_, addressedAbove: above
            ))
        }

        // From care plan reviews
        for review in carePlanReviews where review.participantID == participantID && !review.isDeleted {
            if let pr = review.problemReviews.first(where: { $0.problemID == problemID }) {
                guard !pr.progressNote.isEmpty || pr.deferred || pr.addressedAbove else { continue }
                entries.append(ProblemProgressEntry(
                    id: UUID(), date: review.reviewDate, source: "Care Plan Review",
                    sourceID: review.id, note: pr.progressNote,
                    status: pr.newStatus.rawValue,
                    priority: pr.priority.rawValue, progress: pr.progress.rawValue, problemID: problemID,
                    deferred: pr.deferred, addressedAbove: pr.addressedAbove
                ))
            }
        }

        // Sort chronologically
        let df = DateFormatter()
        df.dateFormat = "MM/dd/yyyy"
        return entries.sorted {
            let d1 = df.date(from: $0.date) ?? .distantPast
            let d2 = df.date(from: $1.date) ?? .distantPast
            return d1 < d2
        }
    }


    func deleteProblemProgressEntry(_ entry: ProblemProgressEntry) {
        let pid = entry.problemID.uuidString
        if entry.source == "Check-In", let idx = monthlyCheckIns.firstIndex(where: { $0.id == entry.sourceID }) {
            monthlyCheckIns[idx].problemProgressNotes[pid] = nil
            monthlyCheckIns[idx].problemPriority[pid] = nil
            monthlyCheckIns[idx].problemProgressScale[pid] = nil
            monthlyCheckIns[idx].problemDeferred[pid] = nil
            monthlyCheckIns[idx].problemAddressedAbove[pid] = nil
            save()
            return
        }
        if entry.source == "Care Plan Review", let idx = carePlanReviews.firstIndex(where: { $0.id == entry.sourceID }), let prIdx = carePlanReviews[idx].problemReviews.firstIndex(where: { $0.problemID == entry.problemID }) {
            carePlanReviews[idx].problemReviews[prIdx].progressNote = ""
            carePlanReviews[idx].problemReviews[prIdx].deferred = false
            carePlanReviews[idx].problemReviews[prIdx].addressedAbove = false
            carePlanReviews[idx].problemReviews[prIdx].priority = .moderate
            carePlanReviews[idx].problemReviews[prIdx].progress = .limited
            carePlanReviews[idx].updatedAt = Date()
            save()
        }
    }

    func duplicate(_ assessment: AssessmentRecord) -> AssessmentRecord {
        var copy = assessment
        copy.id        = UUID()
        copy.createdAt = Date()
        copy.updatedAt = Date()
        copy.status    = .inProgress
        // Bump the date to today so it's clear this is a new record
        copy.assessDate = formattedToday()
        assessments.append(copy)
        save()
        return copy
    }

    func duplicate(_ checkIn: MonthlyCheckIn) -> MonthlyCheckIn {
        var copy = checkIn
        copy.id          = UUID()
        copy.createdAt   = Date()
        copy.contactDate = formattedToday()
        // Clear the month name so the nurse fills in the new month
        copy.monthName   = ""
        monthlyCheckIns.append(copy)
        save()
        return copy
    }

    private func formattedToday() -> String {
        let f = DateFormatter()
        f.dateFormat = "MM/dd/yyyy"
        return f.string(from: Date())
    }

    func formattedDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: date)
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Score Suggestion Engine
    // ─────────────────────────────────────────────────────────────────────────

    /// Returns (suggestedScore, [reasoning strings]) for a given domain,
    /// drawing from scales, functional status, and medical history active diagnoses.
    func suggestCFAScore(
        domain: String,
        assessment: AssessmentRecord
    ) -> (CFAScore, [String]) {
        let scales  = assessment.scales
        let fn      = assessment.functionalStatus
        var score   = 11
        var reasons = [String]()

        switch domain {

        case "NUTRITION":
            if scales.katzCompleted && scales.katz.feeding == 0 {
                score = min(score, 3)
                reasons.append("Katz ADL: Dependent in feeding.")
            }
            if fn.adlNeeds.contains("Eating") {
                score = min(score, 3)
                reasons.append("Intake ADL: assistance needed with eating.")
            }
            if scales.lawtonCompleted && scales.lawton.foodPreparation == 0 {
                score = min(score, 5)
                reasons.append("Lawton IADL: Needs meals prepared/served.")
            }
            if scales.lawtonCompleted && scales.lawton.shopping == 0 {
                score = min(score, 7)
                reasons.append("Lawton IADL: Cannot shop independently.")
            }
            if scales.sdohCompleted && (scales.sdoh.worriedFood || scales.sdoh.foodNotLast) {
                score = min(score, 5)
                reasons.append("SDOH: Food insecurity reported.")
            }
            if scales.phq9Completed && scales.phq9.total >= 10 {
                score = min(score, 7)
                reasons.append("PHQ-9 \(scales.phq9.total): Depression may impact nutritional self-care.")
            }
            // SF-36: poor general health or fatigue affects nutritional self-care
            if scales.sf36Completed {
                let sf = scales.sf36
                if sf.gh >= 0 && sf.gh < 40 {
                    score = min(score, 5)
                    reasons.append("SF-36 General Health score \(sf.gh)/100: Poor self-rated health indicates nutritional vulnerability.")
                } else if sf.gh >= 0 && sf.gh < 60 {
                    score = min(score, 7)
                    reasons.append("SF-36 General Health score \(sf.gh)/100: Below-average health perception may affect nutrition.")
                }
                if sf.vt >= 0 && sf.vt < 35 {
                    score = min(score, 7)
                    reasons.append("SF-36 Vitality score \(sf.vt)/100: Severe fatigue likely limits meal preparation.")
                }
                if sf.q5 == "Yes, limited a lot" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q5: Significantly limited carrying groceries.")
                }
            }
            let activeGI = activeDiagnoses(in: assessment, system: "GASTROINTESTINAL")
            let gi = ["Crohn's Disease","Ulcerative Colitis","Cirrhosis","Pancreatitis","Esophageal Varices"]
            if let match = gi.first(where: { activeGI.contains($0) }) {
                score = min(score, 5)
                reasons.append("Active GI condition: \(match).")
            }
            let activeEndo = activeDiagnoses(in: assessment, system: "ENDOCRINE/METABOLIC")
            if activeEndo.contains("Diabetes Mellitus Type 1") || activeEndo.contains("Diabetes Mellitus Type 2") {
                score = min(score, 7)
                reasons.append("Active diabetes requiring dietary management.")
            }

        case "HYGIENE":
            if scales.katzCompleted {
                if scales.katz.bathing == 0 && scales.katz.dressing == 0 {
                    score = min(score, 3)
                    reasons.append("Katz ADL: Dependent in both bathing and dressing.")
                } else if scales.katz.bathing == 0 || scales.katz.dressing == 0 {
                    score = min(score, 5)
                    let dep = scales.katz.bathing == 0 ? "bathing" : "dressing"
                    reasons.append("Katz ADL: Dependent in \(dep).")
                }
            }
            if fn.adlNeeds.contains("Bathing")  { score = min(score, 5); reasons.append("Intake: ADL assist needed for bathing.") }
            if fn.adlNeeds.contains("Dressing") { score = min(score, 5); reasons.append("Intake: ADL assist needed for dressing.") }
            // SF-36: bathing/dressing item (Q12) and role-physical map directly to hygiene independence
            if scales.sf36Completed {
                let sf = scales.sf36
                if sf.q9 == "Yes, limited a lot" || sf.q10 == "Yes, limited a lot" || sf.q11 == "Yes, limited a lot" || sf.q6 == "Yes, limited a lot" || sf.q7 == "Yes, limited a lot" {
                    score = min(score, 3)
                    reasons.append("SF-36 Q3/Q4: Significantly limited in walking or climbing stairs (affects hygiene access).")
                } else if sf.q9 == "Yes, limited a little" || sf.q6 == "Yes, limited a little" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q3/Q4: Somewhat limited in walking or stairs (affects hygiene access).")
                }
                if sf.rp >= 0 && sf.rp < 30 {
                    score = min(score, 5)
                    reasons.append("SF-36 Role-Physical score \(sf.rp)/100: Severe physical role limitations affecting self-care tasks.")
                }
                if sf.bp >= 0 && sf.bp < 35 {
                    score = min(score, 7)
                    reasons.append("SF-36 Bodily Pain score \(sf.bp)/100: Significant pain may limit hygiene performance.")
                }
                if sf.vt >= 0 && sf.vt < 30 {
                    score = min(score, 7)
                    reasons.append("SF-36 Vitality score \(sf.vt)/100: Severe fatigue likely reduces hygiene initiation.")
                }
                if sf.q5 == "Yes, limited a lot" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q5: Significantly limited in lifting/carrying — affects lower-body hygiene care.")
                }
            }
            let activeNeuro = activeDiagnoses(in: assessment, system: "NEUROLOGICAL")
            if let match = ["Stroke/CVA","Parkinson's Disease","Multiple Sclerosis"].first(where: { activeNeuro.contains($0) }) {
                score = min(score, 5); reasons.append("Active neuro condition: \(match).")
            }
            let activeMSK = activeDiagnoses(in: assessment, system: "MUSCULOSKELETAL")
            if let match = ["Rheumatoid Arthritis","Lupus (SLE)","Avascular Necrosis"].first(where: { activeMSK.contains($0) }) {
                score = min(score, 7); reasons.append("Active MSK condition: \(match).")
            }
            if scales.phq9Completed && scales.phq9.total >= 10 {
                score = min(score, 7)
                reasons.append("PHQ-9 \(scales.phq9.total): MH symptoms may reduce hygiene motivation.")
            }
            if scales.sdohCompleted && scales.sdoh.utilityShutoff {
                score = min(score, 5)
                reasons.append("SDOH: Utility shutoff risk — affects hygiene access.")
            }

        case "EXCRETION":
            if scales.katzCompleted {
                if scales.katz.continence == 0 {
                    score = min(score, 3); reasons.append("Katz ADL: Dependent in continence.")
                }
                if scales.katz.toileting == 0 {
                    score = min(score, 5); reasons.append("Katz ADL: Dependent in toileting.")
                }
            }
            if fn.adlNeeds.contains("Continence") { score = min(score, 3); reasons.append("Intake: ADL assist needed for continence.") }
            if fn.adlNeeds.contains("Toileting")  { score = min(score, 5); reasons.append("Intake: ADL assist needed for toileting.") }
            // SF-36: walking/stair items indicate ability to access bathroom; pain worsens urgency management
            if scales.sf36Completed {
                let sf = scales.sf36
                if sf.q9 == "Yes, limited a lot" || sf.q10 == "Yes, limited a lot" || sf.q11 == "Yes, limited a lot" {
                    score = min(score, 5)
                    reasons.append("SF-36 Q3: Significantly limited in walking — bathroom access compromised.")
                } else if sf.q9 == "Yes, limited a little" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q3: Somewhat limited in walking — affects toileting access.")
                }
                if sf.q6 == "Yes, limited a lot" || sf.q7 == "Yes, limited a lot" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q4: Significantly limited on stairs — bathroom may not be accessible.")
                }
                if sf.bp >= 0 && sf.bp < 30 {
                    score = min(score, 5)
                    reasons.append("SF-36 Bodily Pain score \(sf.bp)/100: Severe pain limits timely toileting response.")
                }
                if sf.sf >= 0 && sf.sf < 35 {
                    score = min(score, 7)
                    reasons.append("SF-36 Social Functioning score \(sf.sf)/100: May indicate social restrictions related to incontinence.")
                }
            }
            let activeRenal = activeDiagnoses(in: assessment, system: "RENAL/UROLOGICAL")
            if activeRenal.contains("Neurogenic Bladder") { score = min(score, 5); reasons.append("Active diagnosis: Neurogenic Bladder.") }
            if activeRenal.contains("Urinary Incontinence") { score = min(score, 5); reasons.append("Active diagnosis: Urinary Incontinence.") }
            if activeRenal.contains("End-Stage Renal Disease (ESRD)") { score = min(score, 5); reasons.append("Active ESRD — complex urological management.") }

        case "ACTIVITY":
            if scales.katzCompleted && scales.katz.transferring == 0 {
                score = min(score, 3); reasons.append("Katz ADL: Dependent in transfers.")
            }
            if fn.adlNeeds.contains("Transferring") { score = min(score, 3); reasons.append("Intake: ADL assist needed for transfers.") }

            let mob = fn.mobilityStatus
            if mob == "Bedbound"        { score = 1;              reasons.append("Intake mobility: Bedbound.") }
            else if mob == "Uses Wheelchair" { score = min(score, 5); reasons.append("Intake mobility: Uses wheelchair.") }
            else if mob == "Uses Cane/Walker" { score = min(score, 7); reasons.append("Intake mobility: Uses cane or walker.") }

            if scales.lawtonCompleted {
                let depCount = scales.lawton.dependentDomains.count
                if depCount >= 4      { score = min(score, 3); reasons.append("Lawton IADL: Dependent in \(depCount) of 8 domains.") }
                else if depCount >= 2 { score = min(score, 5); reasons.append("Lawton IADL: Dependent in \(scales.lawton.dependentDomains.joined(separator: ", ")).") }
                else if depCount == 1 { score = min(score, 7); reasons.append("Lawton IADL: Dependent in \(scales.lawton.dependentDomains[0]).") }
            }

            if fn.iadlNeeds.count >= 4      { score = min(score, 3); reasons.append("Intake IADL: Assistance in \(fn.iadlNeeds.count) areas.") }
            else if fn.iadlNeeds.count >= 2 { score = min(score, 5); reasons.append("Intake IADL: \(fn.iadlNeeds.joined(separator: ", ")).") }
            else if fn.iadlNeeds.count == 1 { score = min(score, 7); reasons.append("Intake IADL: \(fn.iadlNeeds[0]).") }

            // SF-36 Physical Functioning is the most direct mapping to the ACTIVITY domain
            if scales.sf36Completed {
                let sf = scales.sf36
                // PF score: overall physical functioning
                if sf.pf >= 0 && sf.pf < 25 {
                    score = min(score, 3)
                    reasons.append("SF-36 Physical Functioning score \(sf.pf)/100: Very severely limited — consistent with considerable or total assistance needed.")
                } else if sf.pf >= 0 && sf.pf < 50 {
                    score = min(score, 5)
                    reasons.append("SF-36 Physical Functioning score \(sf.pf)/100: Significantly limited physical function.")
                } else if sf.pf >= 0 && sf.pf < 70 {
                    score = min(score, 7)
                    reasons.append("SF-36 Physical Functioning score \(sf.pf)/100: Moderate physical limitations.")
                }
                // Walking items — most specific for ACTIVITY
                if sf.pf >= 0 && sf.pf < 25 {
                    score = min(score, 3)
                    reasons.append("SF-36 PF score: Very severely limited at all physical activities.")
                } else if sf.pf >= 0 && sf.pf < 50 {
                    score = min(score, 5)
                    reasons.append("SF-36 PF score: Significantly limited in physical functioning.")
                } else if sf.pf >= 0 && sf.pf < 70 {
                    score = min(score, 7)
                    reasons.append("SF-36 PF score: Moderately limited physical functioning.")
                }
                // Vigorous / moderate activity
                if sf.pf >= 0 && sf.pf < 40 {
                    score = min(score, 5)
                    reasons.append("SF-36 PF score: Significantly limited in physical activities.")
                }
                // Role-Physical: limitations affecting daily tasks
                if sf.rp >= 0 && sf.rp < 25 {
                    score = min(score, 5)
                    reasons.append("SF-36 Role-Physical score \(sf.rp)/100: Severe role limitations due to physical health.")
                } else if sf.rp >= 0 && sf.rp < 50 {
                    score = min(score, 7)
                    reasons.append("SF-36 Role-Physical score \(sf.rp)/100: Moderate role limitations.")
                }
                // Bodily Pain limiting activity
                if sf.bp >= 0 && sf.bp < 30 {
                    score = min(score, 5)
                    reasons.append("SF-36 Bodily Pain score \(sf.bp)/100: Severe pain significantly restricts physical activity.")
                } else if sf.bp >= 0 && sf.bp < 50 {
                    score = min(score, 7)
                    reasons.append("SF-36 Bodily Pain score \(sf.bp)/100: Moderate pain limits activity range.")
                }
                // Vitality / energy
                if sf.vt >= 0 && sf.vt < 25 {
                    score = min(score, 5)
                    reasons.append("SF-36 Vitality score \(sf.vt)/100: Severe fatigue substantially limits physical activity.")
                } else if sf.vt >= 0 && sf.vt < 40 {
                    score = min(score, 7)
                    reasons.append("SF-36 Vitality score \(sf.vt)/100: Low energy limits sustained activity.")
                }
                // Stairs
                if sf.q6 == "Yes, limited a lot" || sf.q7 == "Yes, limited a lot" {
                    score = min(score, 5)
                    reasons.append("SF-36 Q4: Significantly limited on stairs.")
                }
                // Bending
                if sf.q5 == "Yes, limited a lot" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q5: Significantly limited in lifting/carrying (functional limitation).")
                }
            }

            if scales.sdohCompleted && scales.sdoh.transportBarrier {
                score = min(score, 7); reasons.append("SDOH: Transportation barriers limiting community access.")
            }
            let activeNeuro = activeDiagnoses(in: assessment, system: "NEUROLOGICAL")
            if let match = ["Stroke/CVA","Parkinson's Disease","HIV-Associated Neurocognitive Disorder"].first(where: { activeNeuro.contains($0) }) {
                score = min(score, 5); reasons.append("Active neuro condition: \(match).")
            }
            if scales.phq9Completed && scales.phq9.total >= 10 {
                score = min(score, 7); reasons.append("PHQ-9 \(scales.phq9.total): MH may reduce activity participation.")
            }

        case "TREATMENT":
            if scales.pam13Completed {
                if scales.pam13.activationLevel == 1 {
                    score = min(score, 5)
                    reasons.append("PAM-13 Level 1 (\(scales.pam13.pamScore)/100): Disengaged from self-management.")
                } else if scales.pam13.activationLevel == 2 {
                    score = min(score, 7)
                    reasons.append("PAM-13 Level 2 (\(scales.pam13.pamScore)/100): Becoming aware but lacks confidence.")
                }
            }
            if scales.lawtonCompleted && scales.lawton.medications == 0 {
                score = min(score, 3); reasons.append("Lawton IADL: Not capable of managing own medications.")
            }
            if fn.iadlNeeds.contains("Medication Management") {
                score = min(score, 5); reasons.append("Intake IADL: Assistance needed with medication management.")
            }
            if !assessment.hivInfo.onART {
                score = min(score, 5); reasons.append("Not on ART — medication engagement concern.")
            }
            if assessment.hivInfo.virallySuppressed == "No" {
                score = min(score, 5); reasons.append("Not virally suppressed — ART adherence concern.")
            }
            if scales.phq9Completed && scales.phq9.total >= 15 {
                score = min(score, 5); reasons.append("PHQ-9 \(scales.phq9.total): Severe depression — high medication non-adherence risk.")
            } else if scales.phq9Completed && scales.phq9.total >= 10 {
                score = min(score, 7); reasons.append("PHQ-9 \(scales.phq9.total): Moderate depression — adherence at risk.")
            }
            // SF-36: mental health and role-emotional scores reflect capacity for self-management
            if scales.sf36Completed {
                let sf = scales.sf36
                // Mental Health score — low MH increases medication non-adherence risk
                if sf.mh >= 0 && sf.mh < 30 {
                    score = min(score, 5)
                    reasons.append("SF-36 Mental Health score \(sf.mh)/100: Severely poor mental health — high risk for medication non-adherence.")
                } else if sf.mh >= 0 && sf.mh < 50 {
                    score = min(score, 7)
                    reasons.append("SF-36 Mental Health score \(sf.mh)/100: Below-average mental health may affect treatment adherence.")
                }
                // Role-Emotional: emotional problems limiting daily function
                if sf.mh >= 0 && sf.mh < 30 {
                    score = min(score, 5)
                    reasons.append("SF-36 Role-Emotional score \(sf.mh)/100: Severely poor mental health — self-management compromised.")
                } else if sf.mh >= 0 && sf.mh < 50 {
                    score = min(score, 7)
                    reasons.append("SF-36 Role-Emotional score \(sf.mh)/100: Mental health moderately limiting daily activities including treatment tasks.")
                }
                // Vitality — fatigue affects ability to manage complex treatment regimens
                if sf.vt >= 0 && sf.vt < 30 {
                    score = min(score, 7)
                    reasons.append("SF-36 Vitality score \(sf.vt)/100: Severe fatigue may prevent timely medication administration.")
                }
                // General health perception — low GH correlates with poorer treatment engagement
                if sf.gh >= 0 && sf.gh < 35 {
                    score = min(score, 7)
                    reasons.append("SF-36 General Health score \(sf.gh)/100: Very poor health self-perception may reduce treatment motivation.")
                }
                // Q2: health worse than a year ago — signals declining engagement
                if sf.q2 == "Much worse now than one year ago" {
                    score = min(score, 7)
                    reasons.append("SF-36 Q2: Participant reports health much worse than one year ago — engagement concern.")
                }
            }
            let activePsych = activeDiagnoses(in: assessment, system: "PSYCHIATRIC/MENTAL HEALTH")
            let psychRisk = ["Major Depressive Disorder","Bipolar Disorder","Schizophrenia","Opioid Use Disorder","Substance Use Disorder"]
            if let match = psychRisk.first(where: { activePsych.contains($0) }) {
                score = min(score, 7); reasons.append("Active psychiatric/SUD dx: \(match).")
            }
            if scales.sdohCompleted && scales.sdoh.medVsNecessities {
                score = min(score, 5); reasons.append("SDOH: Had to choose between medications and basic necessities.")
            }

        default:
            break
        }

        if reasons.isEmpty {
            reasons.append("No impairments identified from available data — independent function assumed.")
        }

        let cfaScore = CFAScore.allCases.first { $0.rawValue >= score } ?? .independent
        return (cfaScore, reasons)
    }

    // ─────────────────────────────────────────────────────────────────────────
    // MARK: – Helpers for score engine
    // ─────────────────────────────────────────────────────────────────────────

    private func activeDiagnoses(in assessment: AssessmentRecord, system: String) -> [String] {
        assessment.medicalHistory.systems
            .first(where: { $0.systemName == system })?
            .diagnoses
            .filter { $0.status == "Active" || $0.status == "Active & Historical" }
            .map { $0.name } ?? []
    }
}
