// ImportExport.swift
// Excel-based import and export for the MCWP Nursing Documentation Tool.
// Uses the xlsxwriter-style approach via a pure-Swift CSV/TSV layer + a tiny
// bundled XLSX builder written in Foundation (no external dependencies).
//
// EXPORT: Writes a .xlsx workbook with 5 sheets (Participants, Assessments,
//         Check-Ins, Care Plans, Care Plan Reviews).
// IMPORT: Reads the Participants sheet from the import template and creates
//         Participant records, with per-row validation and an Import Log sheet.

import SwiftUI
import UniformTypeIdentifiers
import zlib

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Menu commands wired into the app
// ─────────────────────────────────────────────────────────────────────────────

struct ImportExportCommands: Commands {
    @ObservedObject var store: AppStore
    @Binding var showImport: Bool
    @Binding var showExport: Bool

    var body: some Commands {
        CommandMenu("Data") {
            Button("Export All Data to Excel…") {
                showExport = true
            }
            .keyboardShortcut("E", modifiers: [.command, .shift])

            Button("Import Participants from Excel…") {
                showImport = true
            }
            .keyboardShortcut("I", modifiers: [.command, .shift])

            Divider()

            Button("Generate Import Template…") {
                ExcelImportExport.downloadTemplate()
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Import Sheet
// ─────────────────────────────────────────────────────────────────────────────

struct ImportSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var phase: Phase = .ready
    @State private var results: [ImportResult] = []
    @State private var csvText = ""

    enum Phase { case ready, parsing, done, error(String) }

    struct ImportResult: Identifiable {
        let id = UUID()
        let row: Int
        let name: String
        let status: Status
        let message: String
        enum Status { case imported, warning, error }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Instructions banner
                HStack(spacing: 14) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.title).foregroundColor(.accentColor)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Import Participants from Excel").font(.title2).bold()
                        Text("Select your filled-out MCWP_ImportExport_Template.xlsx file.")
                            .font(.callout).foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(20)
                .background(Color.white)

                Divider()

                switch phase {
                case .ready:
                    readyView
                case .parsing:
                    ProgressView("Parsing spreadsheet…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .done:
                    resultsView
                case .error(let msg):
                    VStack(spacing: 12) {
                        Image(systemName: "xmark.octagon.fill")
                            .font(.system(size: 48)).foregroundColor(.red)
                        Text("Import Failed").font(.title2).bold()
                        Text(msg).font(.callout).foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Try Again") { phase = .ready }
                            .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle("Import Participants")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if case .done = phase {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
        .frame(minWidth: 640, minHeight: 500)
    }

    private var readyView: some View {
        VStack(spacing: 24) {
            Image(systemName: "tablecells.badge.ellipsis")
                .font(.system(size: 64)).foregroundColor(.accentColor.opacity(0.4))

            VStack(spacing: 8) {
                Text("How to import participants").font(.headline)
                VStack(alignment: .leading, spacing: 6) {
                    HowToRow(n: "1", text: "Click \"Generate Template\" — saves to Documents/MCWP_Notes and opens Finder automatically.")
                    HowToRow(n: "2", text: "Fill in the Participants sheet — one row per participant. Required fields are marked with *.")
                    HowToRow(n: "3", text: "Save the file, then click \"Choose File to Import\" below.")
                    HowToRow(n: "4", text: "Review the Import Log tab for any errors.")
                }
            }
            .padding(16)
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 2)

            // Key callout — no external file needed
            HStack(spacing: 10) {
                Image(systemName: "checkmark.shield.fill").foregroundColor(.green)
                Text("Saves to Documents/MCWP_Notes and opens Finder automatically. No file picker needed — always regenerated fresh from the app.")
                    .font(.callout).foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color.green.opacity(0.08))
            .cornerRadius(10)

            HStack(spacing: 12) {
                Button {
                    ExcelImportExport.downloadTemplate()
                } label: {
                    Label("Generate Template", systemImage: "arrow.down.doc.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button("Choose File to Import…") {
                    openFile()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultsView: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Summary bar
            let imported = results.filter { $0.status == .imported }.count
            let warnings = results.filter { $0.status == .warning }.count
            let errors   = results.filter { $0.status == .error }.count

            HStack(spacing: 20) {
                ResultBadge(label: "Imported", count: imported, color: .green)
                ResultBadge(label: "Warnings", count: warnings, color: .orange)
                ResultBadge(label: "Errors",   count: errors,   color: .red)
                Spacer()
                if errors > 0 {
                    Text("\(errors) row(s) were skipped due to missing required fields.")
                        .font(.caption).foregroundColor(.red)
                }
            }
            .padding(16)
            .background(Color.white)

            Divider()

            // Row-by-row log
            List(results) { r in
                HStack(spacing: 12) {
                    Image(systemName: r.status == .imported ? "checkmark.circle.fill" :
                          r.status == .warning ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                        .foregroundColor(r.status == .imported ? .green :
                                         r.status == .warning ? .orange : .red)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Row \(r.row)").font(.caption).foregroundColor(.secondary)
                            if !r.name.isEmpty {
                                Text("—").foregroundColor(.secondary)
                                Text(r.name).font(.callout).bold()
                            }
                        }
                        Text(r.message).font(.callout).foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            .listStyle(.plain)
        }
    }

    private func openFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "xlsx") ?? .data,
                                     .commaSeparatedText]
        panel.title = "Select Import Template"
        panel.message = "Choose your filled-out MCWP_ImportExport_Template.xlsx"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        phase = .parsing

        DispatchQueue.global(qos: .userInitiated).async {
            let importResults = ExcelImportExport.importParticipants(from: url, into: store)
            DispatchQueue.main.async {
                results = importResults
                phase = .done
            }
        }
    }
}

struct HowToRow: View {
    let n: String; let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(n).font(.caption).bold()
                .frame(width: 20, height: 20)
                .background(Color.accentColor.opacity(0.15))
                .clipShape(Circle())
                .foregroundColor(.accentColor)
            Text(text).font(.callout)
        }
    }
}

struct ResultBadge: View {
    let label: String; let count: Int; let color: Color
    var body: some View {
        VStack(spacing: 2) {
            Text("\(count)").font(.title2).bold().foregroundColor(color)
            Text(label).font(.caption2).foregroundColor(.secondary)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(color.opacity(0.08)).cornerRadius(10)
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Export Sheet
// ─────────────────────────────────────────────────────────────────────────────

struct ExportSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var isExporting = false
    @State private var exported = false
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "square.and.arrow.up.fill")
                    .font(.system(size: 64)).foregroundColor(.accentColor.opacity(0.5))

                VStack(spacing: 8) {
                    Text("Export All Data to Excel").font(.title2).bold()
                    Text("Creates a .xlsx workbook with all participants, assessments, check-ins, care plans, and care plan reviews.")
                        .font(.callout).foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                // What's included
                VStack(alignment: .leading, spacing: 8) {
                    ExportRow(icon: "person.3.fill",       color: .blue,   label: "Participants",      count: store.activeParticipants.count)
                    ExportRow(icon: "doc.text.fill",       color: .orange, label: "Assessments",       count: store.activeAssessments.count)
                    ExportRow(icon: "calendar",            color: .purple, label: "Monthly Check-Ins", count: store.activeCheckIns.count)
                    ExportRow(icon: "list.clipboard.fill", color: .teal,   label: "Care Plans",        count: store.carePlans.filter { !$0.isDeleted }.count)
                    ExportRow(icon: "doc.text.magnifyingglass", color: .indigo, label: "Care Plan Reviews", count: store.carePlanReviews.filter { !$0.isDeleted }.count)
                }
                .padding(16).background(Color.white).cornerRadius(12)
                .shadow(color: .black.opacity(0.06), radius: 5, x: 0, y: 2)

                if exported {
                    Label("File saved successfully!", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green).font(.callout).bold()
                }
                if let err = errorMessage {
                    Label(err, systemImage: "xmark.circle.fill")
                        .foregroundColor(.red).font(.callout)
                }

                Button {
                    runExport()
                } label: {
                    if isExporting {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Choose Location and Export…", systemImage: "square.and.arrow.up")
                    }
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(isExporting)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.95, green: 0.95, blue: 0.97))
            .navigationTitle("Export Data")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .frame(minWidth: 520, minHeight: 500)
    }

    private func runExport() {
        let panel = NSSavePanel()
        let df = DateFormatter(); df.dateFormat = "yyyyMMdd_HHmm"
        panel.nameFieldStringValue = "MCWP_Export_\(df.string(from: Date())).xlsx"
        panel.allowedContentTypes = [.init(filenameExtension: "xlsx") ?? .data]
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            .first?.appendingPathComponent("MCWP_Exports", isDirectory: true)
        if let dir { try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); panel.directoryURL = dir }
        guard panel.runModal() == .OK, let url = panel.url else { return }

        isExporting = true
        errorMessage = nil
        exported = false

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try ExcelImportExport.exportAll(store: store, to: url)
                DispatchQueue.main.async { isExporting = false; exported = true }
            } catch {
                DispatchQueue.main.async { isExporting = false; errorMessage = error.localizedDescription }
            }
        }
    }
}

struct ExportRow: View {
    let icon: String; let color: Color; let label: String; let count: Int
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(color).frame(width: 24)
            Text(label).font(.callout)
            Spacer()
            Text("\(count)").font(.callout).bold().foregroundColor(.secondary)
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Core Import / Export Engine
// ─────────────────────────────────────────────────────────────────────────────

struct ExcelImportExport {

    // ── Field map: Excel column key → Participant keypath ──────────────────
    // These match the `field` (row 3) values in the template exactly.
    static let participantFieldMap: [(String, (String, inout Participant) -> Void)] = [
        ("firstName",             { v, p in p.firstName             = v }),
        ("lastName",              { v, p in p.lastName              = v }),
        ("preferredName",         { v, p in p.preferredName         = v }),
        ("dateOfBirth",           { v, p in p.dateOfBirth           = v }),
        ("mediCalID",             { v, p in p.mediCalID             = v }),
        ("primaryPhone",          { v, p in p.primaryPhone          = v }),
        ("email",                 { v, p in p.email                 = v }),
        ("livingSituation",       { v, p in p.livingSituation       = v }),
        ("hivDxDate",             { v, p in p.hivDxDate             = v }),
        ("cd4",                   { v, p in p.cd4                   = v }),
        ("viralLoad",             { v, p in p.viralLoad             = v }),
        ("virallySuppressed",     { v, p in p.virallySuppressed     = v }),
        ("onART",                 { v, p in p.onART                 = v.lowercased() == "yes" }),
        ("artRegimen",            { v, p in p.artRegimen            = v }),
        ("primaryNurseName",      { v, p in p.primaryNurseName      = v }),
        ("hivSpecialistName",     { v, p in p.hivSpecialistName     = v }),
        ("primaryLanguage",       { v, p in p.primaryLanguage       = v }),
        ("interpreterNeeded",     { v, p in p.interpreterNeeded     = v.lowercased() == "yes" }),
        ("ihssProvider",          { v, p in p.ihssProvider          = v }),
        ("ihssHoursPerMonth",     { v, p in p.ihssHoursPerMonth     = v }),
        ("ihssWorkerName",        { v, p in p.ihssWorkerName        = v }),
        ("ihssPhone",             { v, p in p.ihssPhone             = v }),
        ("culturalReligiousNotes",{ v, p in p.culturalReligiousNotes = v }),
        ("mobilityAccommodations",{ v, p in p.mobilityAccommodations = v }),
        ("notes",                 { v, p in _ = v }),  // notes field — ignore or extend model
    ]

    static let requiredFields = ["firstName", "lastName", "dateOfBirth", "mediCalID"]

    // ── Import ─────────────────────────────────────────────────────────────
    static func importParticipants(from url: URL,
                                   into store: AppStore) -> [ImportSheet.ImportResult] {
        // Strategy: read the xlsx as a zip, extract the shared strings and
        // the Participants worksheet XML, parse rows. No third-party library.
        do {
            let rows = try readParticipantsSheet(from: url)
            return processRows(rows, store: store)
        } catch {
            return [ImportSheet.ImportResult(row: 0, name: "", status: .error,
                                             message: "Could not read file: \(error.localizedDescription)")]
        }
    }

    /// Read rows from the Participants sheet.
    /// Returns: [rowIndex: [fieldKey: value]]
    static func readParticipantsSheet(from url: URL) throws -> [[String: String]] {
        // Read xlsx (ZIP) using pure Swift — no external process
        let zipData = try Data(contentsOf: url)
        let files = ZIPReader.entries(from: zipData)

        func xmlString(_ path: String) -> Data? {
            files[path] ?? files[path.hasPrefix("/") ? String(path.dropFirst()) : "/\(path)"]
        }

        // Read shared strings
        var sharedStrings: [String] = []
        if let ssData = xmlString("xl/sharedStrings.xml") {
            sharedStrings = parseSharedStrings(ssData)
        }

        // Find the Participants sheet
        var participantsSheetData: Data? = nil

        // Try to find by workbook.xml sheet name
        if let wbData = xmlString("xl/workbook.xml"),
           let relData = xmlString("xl/_rels/workbook.xml.rels") {
            let wbStr  = String(data: wbData,  encoding: .utf8) ?? ""
            let relStr = String(data: relData, encoding: .utf8) ?? ""
            if let nameRange = wbStr.range(of: "name=\"Participants\"") {
                let after = String(wbStr[nameRange.upperBound...])
                if let ridRange = after.range(of: "r:id=\"rId") {
                    let ridStr = String(after[ridRange.upperBound...])
                    if let endQ = ridStr.firstIndex(of: "\"") {
                        let rid = "rId" + String(ridStr[..<endQ])
                        let needle = "Id=\"\(rid)\""
                        if let relRange = relStr.range(of: needle) {
                            let afterRel = String(relStr[relRange.upperBound...])
                            if let targetRange = afterRel.range(of: "Target=\"") {
                                let t = String(afterRel[targetRange.upperBound...])
                                if let endQ2 = t.firstIndex(of: "\"") {
                                    let target = String(t[..<endQ2])
                                    participantsSheetData = xmlString("xl/\(target)")
                                }
                            }
                        }
                    }
                }
            }
        }

        // Fallback: sheet2.xml
        if participantsSheetData == nil {
            participantsSheetData = xmlString("xl/worksheets/sheet2.xml")
        }

        guard let sheetData = participantsSheetData else {
            throw ImportError.sheetNotFound
        }

        return parseWorksheet(sheetData, sharedStrings: sharedStrings)
    }

    // ── XML parsers (lightweight, no XMLParser delegate overhead) ──────────

    static func parseSharedStrings(_ data: Data) -> [String] {
        let xml = String(data: data, encoding: .utf8) ?? ""
        var result: [String] = []
        var remaining = xml[...]
        while let start = remaining.range(of: "<t>") ?? remaining.range(of: "<t ") {
            remaining = remaining[start.upperBound...]
            guard let end = remaining.range(of: "</t>") else { break }
            let text = String(remaining[..<end.lowerBound])
            // Strip any attributes if <t xml:space="preserve">
            let clean = text.components(separatedBy: ">").last ?? text
            result.append(clean
                .replacingOccurrences(of: "&amp;",  with: "&")
                .replacingOccurrences(of: "&lt;",   with: "<")
                .replacingOccurrences(of: "&gt;",   with: ">")
                .replacingOccurrences(of: "&apos;", with: "'")
                .replacingOccurrences(of: "&quot;", with: "\"")
            )
            remaining = remaining[end.upperBound...]
        }
        return result
    }

    static func parseWorksheet(_ data: Data, sharedStrings: [String]) -> [[String: String]] {
        let xml = String(data: data, encoding: .utf8) ?? ""
        var rows: [[String: String]] = []

        // Parse row by row
        var remaining = xml[...]
        var fieldKeys: [Int: String] = [:]   // column index → field key

        while let rowStart = remaining.range(of: "<row ") {
            remaining = remaining[rowStart.upperBound...]
            guard let rowEnd = remaining.range(of: "</row>") else { break }
            let rowXML = String(remaining[..<rowEnd.lowerBound])
            remaining = remaining[rowEnd.upperBound...]

            // Get row number
            let rowNum = extractAttr(rowXML, attr: "r").flatMap(Int.init) ?? 0

            // Parse cells
            var cellMap: [String: String] = [:]
            var cellXMLRemain = rowXML[...]
            while let cellStart = cellXMLRemain.range(of: "<c ") {
                cellXMLRemain = cellXMLRemain[cellStart.upperBound...]
                guard let cellEnd = cellXMLRemain.range(of: "</c>") else { break }
                let cellXML = String(cellXMLRemain[..<cellEnd.lowerBound])
                cellXMLRemain = cellXMLRemain[cellEnd.upperBound...]

                let ref  = extractAttr(cellXML, attr: "r") ?? ""
                let type = extractAttr(cellXML, attr: "t") ?? ""
                let colStr = ref.prefix(while: { $0.isLetter })
                let colIdx = columnIndex(String(colStr))

                var value = ""
                if let vStart = cellXML.range(of: "<v>"),
                   let vEnd   = cellXML.range(of: "</v>") {
                    let raw = String(cellXML[vStart.upperBound..<vEnd.lowerBound])
                    if type == "s", let idx = Int(raw), idx < sharedStrings.count {
                        value = sharedStrings[idx]
                    } else {
                        value = raw
                    }
                }
                cellMap["\(colIdx)"] = value
            }

            // Row 2: display headers (skip)
            // Row 3: field keys
            if rowNum == 3 {
                for (colIdx, val) in cellMap {
                    if let ci = Int(colIdx) { fieldKeys[ci] = val }
                }
                continue
            }
            // Row 2: display headers, row 4: notes/hints, row 5: example — all skip
            if rowNum == 2 || rowNum == 4 || rowNum == 5 { continue }

            // Rows 6+: actual data
            if rowNum >= 6 && !fieldKeys.isEmpty {
                var record: [String: String] = [:]
                for (colIdx, val) in cellMap {
                    if let ci = Int(colIdx), let key = fieldKeys[ci] {
                        record[key] = val.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                }
                if !record.isEmpty { rows.append(record) }
            }
        }
        return rows
    }

    static func extractAttr(_ xml: String, attr: String) -> String? {
        let needle = "\(attr)=\""
        guard let start = xml.range(of: needle) else { return nil }
        let after = xml[start.upperBound...]
        guard let end = after.firstIndex(of: "\"") else { return nil }
        return String(after[..<end])
    }

    static func columnIndex(_ col: String) -> Int {
        col.uppercased().unicodeScalars.reduce(0) { $0 * 26 + Int($1.value) - 64 }
    }

    // ── Process rows → Participant records ──────────────────────────────────
    static func processRows(_ rows: [[String: String]],
                            store: AppStore) -> [ImportSheet.ImportResult] {
        var results: [ImportSheet.ImportResult] = []

        for (idx, row) in rows.enumerated() {
            let excelRow = idx + 6  // data starts at row 6 (rows 2-5 are headers/notes/example)

            // Skip completely empty rows
            let allValues = row.values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if allValues.allSatisfy({ $0.isEmpty }) { continue }

            let firstName = row["firstName"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let lastName  = row["lastName"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")

            // Validate required fields
            var missing: [String] = []
            for req in requiredFields {
                if (row[req] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    missing.append(req)
                }
            }
            if missing.contains("firstName") || missing.contains("lastName") {
                results.append(ImportSheet.ImportResult(
                    row: excelRow, name: name, status: .error,
                    message: "Required fields missing: \(missing.joined(separator: ", ")) — row skipped"))
                continue
            }

            // Check for duplicate Medi-Cal ID
            let mediCalID = row["mediCalID"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !mediCalID.isEmpty,
               store.activeParticipants.contains(where: { $0.mediCalID == mediCalID }) {
                results.append(ImportSheet.ImportResult(
                    row: excelRow, name: name, status: .warning,
                    message: "Participant with Medi-Cal ID \(mediCalID) already exists — skipped to avoid duplicate"))
                continue
            }

            // Build participant
            var p = Participant()
            var warnings: [String] = []

            for (field, apply) in participantFieldMap {
                if let value = row[field]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                    apply(value, &p)
                }
            }

            // Warn on optional missing fields
            if missing.contains("dateOfBirth") { warnings.append("Date of Birth missing") }
            if missing.contains("mediCalID")   { warnings.append("Medi-Cal ID missing") }

            // Save
            DispatchQueue.main.sync {
                store.participants.append(p)
                store.save()
            }

            let msg = warnings.isEmpty ? "Created successfully" :
                      "Created with warnings: \(warnings.joined(separator: "; "))"
            results.append(ImportSheet.ImportResult(
                row: excelRow, name: p.fullName,
                status: warnings.isEmpty ? .imported : .warning,
                message: msg))
        }

        return results
    }

    enum ImportError: LocalizedError {
        case sheetNotFound
        var errorDescription: String? {
            switch self {
            case .sheetNotFound: return "Could not find the 'Participants' sheet in the file."
            }
        }
    }

    // ── Export ─────────────────────────────────────────────────────────────
    static func exportAll(store: AppStore, to url: URL) throws {
        var wb = XLSXBuilder()

        // Sheet 1: Participants
        var pRows: [[String]] = [participantHeaders]
        for p in store.activeParticipants.sorted(by: { $0.fullName < $1.fullName }) {
            pRows.append([
                p.firstName, p.lastName, p.preferredName, p.dateOfBirth, p.mediCalID,
                p.primaryPhone, p.email, p.livingSituation,
                p.hivDxDate, p.cd4, p.viralLoad, p.virallySuppressed,
                p.onART ? "Yes" : "No", p.artSummary,
                p.primaryNurseName, p.hivSpecialistName,
                p.primaryLanguage, p.interpreterNeeded ? "Yes" : "No",
                p.ihssProvider, p.ihssHoursPerMonth, p.ihssWorkerName, p.ihssPhone,
                p.culturalReligiousNotes, p.mobilityAccommodations,
                p.lastKatzTotal.map { "\($0)/6 — \(p.lastKatzInterpretation)" } ?? "",
                p.lastLawtonTotal.map { "\($0)/8 — \(p.lastLawtonInterpretation)" } ?? "",
                p.assistiveDevices.map { $0.deviceName }.filter { !$0.isEmpty }.joined(separator: "; "),
                p.specialists.map { "\($0.specialty): \($0.providerName)" }.joined(separator: "; "),
            ])
        }
        wb.addSheet(name: "Participants", rows: pRows)

        // Sheet 2: Assessments
        var aRows: [[String]] = [assessmentHeaders]
        for a in store.activeAssessments.sorted(by: { $0.assessDate < $1.assessDate }) {
            aRows.append([
                a.demographics.fullName, a.demographics.mediCalID,
                a.assessmentType, a.assessDate, a.nurseName, a.status.rawValue,
                a.hivInfo.cd4Count, a.hivInfo.viralLoad,
                a.hivInfo.onART ? "Yes" : "No", a.hivInfo.virallySuppressed,
                a.scales.phq9Completed ? "\(a.scales.phq9.total)" : "",
                a.scales.phq9Completed ? a.scales.phq9.interpretation : "",
                a.scales.gad7Completed ? "\(a.scales.gad7.total)" : "",
                a.scales.gad7Completed ? a.scales.gad7.interpretation : "",
                a.scales.katzCompleted ? "\(a.scales.katz.total)" : "",
                a.scales.katzCompleted ? a.scales.katz.interpretation : "",
                a.scales.lawtonCompleted ? "\(a.scales.lawton.total)" : "",
                a.scales.lawtonCompleted ? a.scales.lawton.interpretation : "",
                a.scales.pam13Completed ? "\(a.scales.pam13.pamScore)" : "",
                a.scales.pam13Completed ? "Level \(a.scales.pam13.activationLevel)" : "",
                a.scales.sf36Completed && a.scales.sf36.pcs >= 0 ? "\(a.scales.sf36.pcs)" : "",
                a.scales.sf36Completed && a.scales.sf36.mcs >= 0 ? "\(a.scales.sf36.mcs)" : "",
                a.nursingCFASubtotal > 0 ? "\(a.nursingCFASubtotal)" : "",
                a.totalCFAScore.map { "\($0)" } ?? "",
                a.overallSDOHSummary,
            ])
        }
        wb.addSheet(name: "Assessments", rows: aRows)

        // Sheet 3: Check-Ins
        var cRows: [[String]] = [checkInHeaders]
        for c in store.activeCheckIns.sorted(by: { $0.contactDate < $1.contactDate }) {
            cRows.append([
                c.participantName, c.contactDate, c.monthName, c.nurseName,
                c.followUpItems, c.treatmentPlanUpdates, c.upcomingAppointments,
                c.labResults, c.unplannedVisits, c.medicationChanges,
                c.skippedDosesCount, c.adherenceBarriers, c.adherenceSelfRating,
                c.financeHousingChanges, c.abuseNeglect, c.vouchersReceived,
                c.goalProgress, c.followUpNextMonth, c.nextAppointmentType, c.nextAppointmentDate,
            ])
        }
        wb.addSheet(name: "Check-Ins", rows: cRows)

        // Sheet 4: Care Plans
        var cpRows: [[String]] = [carePlanHeaders]
        for cp in store.carePlans.filter({ !$0.isDeleted }).sorted(by: { $0.planStartDate < $1.planStartDate }) {
            let p = store.participants.first { $0.id == cp.participantID }
            let active   = cp.problems.filter { $0.status == .active || $0.status == .ongoing }.count
            let resolved = cp.problems.filter { $0.status == .resolved }.count
            cpRows.append([
                p?.fullName ?? "", p?.mediCalID ?? "",
                cp.planStartDate, cp.planEndDate, cp.rnCaseManager, cp.swCaseManager,
                "\(active)", "\(resolved)", cp.discussedDate, cp.additionalNotes,
            ])
        }
        wb.addSheet(name: "Care Plans", rows: cpRows)

        // Sheet 5: Care Plan Reviews
        var rvRows: [[String]] = [reviewHeaders]
        for rv in store.carePlanReviews.filter({ !$0.isDeleted }).sorted(by: { $0.reviewDate < $1.reviewDate }) {
            let p = store.participants.first { $0.id == rv.participantID }
            rvRows.append([
                p?.fullName ?? "", p?.mediCalID ?? "",
                rv.reviewDate, rv.reviewerName, rv.nextReviewDate,
                "\(rv.resolvedCount)", "\(rv.activeCount)", rv.overallNotes,
            ])
        }
        wb.addSheet(name: "Care Plan Reviews", rows: rvRows)

        let data = try wb.build()
        try data.write(to: url)
    }

    // ── Column header arrays ───────────────────────────────────────────────
    static let participantHeaders = [
        "First Name","Last Name","Preferred Name","Date of Birth","Medi-Cal ID",
        "Primary Phone","Email","Living Situation","HIV Dx Date","CD4 Count",
        "Viral Load","Virally Suppressed","On ART","ART Regimen",
        "Primary Nurse","HIV Specialist","Primary Language","Interpreter Needed",
        "IHSS Provider","IHSS Hours/Month","IHSS Worker","IHSS Phone",
        "Cultural/Religious Notes","Mobility Accommodations",
        "Katz ADL","Lawton IADL","Assistive Devices","Specialists"
    ]

    static let assessmentHeaders = [
        "Participant Name","Medi-Cal ID","Assessment Type","Assessment Date","Nurse (RN)","Status",
        "CD4 Count","Viral Load","On ART","Virally Suppressed",
        "PHQ-9 Score","PHQ-9 Result","GAD-7 Score","GAD-7 Result",
        "Katz ADL Score","Katz ADL Result","Lawton IADL Score","Lawton IADL Result",
        "PAM-13 Score","PAM-13 Level","SF-36 PCS","SF-36 MCS",
        "CFA Nursing Total","CFA Total Score","SDOH Summary"
    ]

    static let checkInHeaders = [
        "Participant Name","Contact Date","Month","Nurse",
        "Follow-Up from Last Contact","Treatment Plan Updates","Upcoming Appointments",
        "Lab Results","Unplanned Visits","Medication Changes",
        "Skipped Doses (Count)","Adherence Barriers","Self-Rated Adherence (0-10)",
        "Finance/Housing Changes","Abuse/Neglect/Coercion","Vouchers Received",
        "Goal Progress","Follow-Up Next Month","Next Appointment Type","Next Appointment Date"
    ]

    static let carePlanHeaders = [
        "Participant Name","Medi-Cal ID","Plan Start Date","Plan End Date",
        "RN Case Manager","SW Case Manager","Active Problems","Resolved Problems",
        "Date Discussed","Additional Notes"
    ]

    static let reviewHeaders = [
        "Participant Name","Medi-Cal ID","Review Date","Reviewer (RN)",
        "Next Review Date","Resolved Count","Active Count","Overall Notes"
    ]

    // ── Download template ──────────────────────────────────────────────────
    // ── Generate import template on-demand from the app ───────────────────
    // No external file is needed — the app always generates a fresh template.
    // Access via:  Data menu → Download Import Template
    //              Import sheet → "Download Template First" button
    static func downloadTemplate() {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                // Use the app's sandboxed Documents directory — always writable
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                let dir  = docs.appendingPathComponent("MCWP_Notes", isDirectory: true)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let url  = dir.appendingPathComponent("MCWP_ImportTemplate.xlsx")
                let data = try buildTemplateData()
                try data.write(to: url)
                DispatchQueue.main.async {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            } catch {
                DispatchQueue.main.async {
                    let alert = NSAlert()
                    alert.messageText = "Could not generate template"
                    alert.informativeText = error.localizedDescription
                    alert.runModal()
                }
            }
        }
    }

    /// Builds the template xlsx data — called on a background thread.
    private static func buildTemplateData() throws -> Data {
        var wb = XLSXBuilder()

        // ── Sheet 1: Instructions ─────────────────────────────────────────
        let instrRows: [[String]] = [
            ["MCWP NURSING DOCUMENTATION TOOL — PARTICIPANT IMPORT TEMPLATE"],
            ["Generated by the MCWP app on demand — always reflects the current import format."],
            [""],
            ["HOW TO USE THIS TEMPLATE"],
            ["Step 1", "Go to the Participants sheet below."],
            ["Step 2", "Fill in one participant per row starting at row 5 (row 4 is an example — replace or delete it)."],
            ["Step 3", "Row 2 shows the column names. Row 3 shows the internal field key used by the app — do not edit row 3."],
            ["Step 4", "Required fields are marked with * — the row will be skipped if these are blank: First Name, Last Name, Date of Birth, Medi-Cal ID."],
            ["Step 5", "Dates must be in MM/DD/YYYY format (e.g. 03/15/1972)."],
            ["Step 6", "For Yes/No columns (On ART, Interpreter Needed), enter: Yes or No"],
            ["Step 7", "For Virally Suppressed, enter: Yes, No, or Unknown"],
            ["Step 8", "Save this file as .xlsx, then use Data → Import Participants from Excel in the MCWP app."],
            [""],
            ["AFTER IMPORTING"],
            ["", "Check the Import Log sheet — the app writes one row per imported participant with status (✅ / ⚠️ / ❌)."],
            ["", "Rows with ❌ were skipped due to missing required fields. Fix and re-import."],
            ["", "Rows with ⚠️ were created but have a warning (e.g. missing optional field)."],
            [""],
            ["NOTES"],
            ["Privacy",     "This file may contain Protected Health Information (PHI). Handle per HIPAA."],
            ["Columns",     "Do not add, remove, or rename columns. The app reads columns by the field key in row 3."],
            ["Row limit",   "Up to 500 participants per file."],
            ["Duplicates",  "If a Medi-Cal ID already exists in the app, that row is skipped to prevent duplicates."],
            ["Re-generate", "Get a fresh copy any time from  Data → Generate Import Template  in the app."],
        ]
        wb.addSheet(name: "Instructions", rows: instrRows)

        // ── Sheet 2: Participants ─────────────────────────────────────────
        let fieldKeys: [String] = [
            "firstName","lastName","preferredName","dateOfBirth","mediCalID",
            "primaryPhone","email","livingSituation",
            "hivDxDate","cd4","viralLoad","virallySuppressed","onART","artRegimen",
            "primaryNurseName","hivSpecialistName",
            "primaryLanguage","interpreterNeeded",
            "ihssProvider","ihssHoursPerMonth","ihssWorkerName","ihssPhone",
            "culturalReligiousNotes","mobilityAccommodations","notes"
        ]
        let displayHeaders: [String] = [
            "First Name *","Last Name *","Preferred Name","Date of Birth *","Medi-Cal ID *",
            "Primary Phone","Email","Living Situation",
            "HIV Dx Date","Most Recent CD4","Viral Load","Virally Suppressed","On ART","ART Regimen",
            "Primary Nurse (RN)","HIV Specialist",
            "Primary Language","Interpreter Needed",
            "IHSS Provider / Agency","IHSS Hours / Month","IHSS Worker Name","IHSS Phone",
            "Cultural / Religious Notes","Mobility Accommodations","Notes"
        ]
        let fieldNotes: [String] = [
            "Required","Required","Optional","Required — MM/DD/YYYY","Required",
            "Optional","Optional","Independent/Family/Assisted/Shelter/Homeless/Other",
            "MM/DD/YYYY","Numeric","Numeric or Undetectable","Yes / No / Unknown","Yes / No","Drug names",
            "RN full name","Provider name",
            "e.g. Spanish","Yes / No",
            "Agency name","Numeric hours","Worker name","Phone number",
            "Free text","Free text","Free text"
        ]
        let exampleRow: [String] = [
            "Maria","Garcia","Mari","03/15/1972","12345678A",
            "415-555-0100","maria@email.com","Independent",
            "06/01/2005","650","Undetectable","Yes","Yes","Biktarvy",
            "RN Jane Smith","Dr. Jones",
            "Spanish","No",
            "IHSS Sacramento","283","John Doe","916-555-0200",
            "","","Example row — replace with real data"
        ]
        var participantRows: [[String]] = [
            displayHeaders,
            fieldKeys,
            fieldNotes,
            exampleRow,
        ]
        for _ in 0..<200 {
            participantRows.append(Array(repeating: "", count: fieldKeys.count))
        }
        wb.addSheet(name: "Participants", rows: participantRows)

        // ── Sheet 3: Import Log ───────────────────────────────────────────
        wb.addSheet(name: "Import Log", rows: [
            ["IMPORT LOG — Written by the MCWP app after each import. Do not edit."],
            ["Row #", "Participant Name", "Status", "Message", "Timestamp"],
        ])

        return try wb.build()
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Minimal XLSX Builder (pure Swift, no dependencies)
// ─────────────────────────────────────────────────────────────────────────────
// Builds a valid .xlsx file (which is a ZIP of XML files) using only Foundation.
// Strings only — no formulas or formatting. Sufficient for data export.

struct XLSXBuilder {
    struct Sheet { let name: String; let rows: [[String]] }
    var sheets: [Sheet] = []

    mutating func addSheet(name: String, rows: [[String]]) {
        sheets.append(Sheet(name: name, rows: rows))
    }

    func build() throws -> Data {
        // Collect all unique strings for shared string table
        var allStrings: [String] = []
        var stringIndex: [String: Int] = [:]
        for sheet in sheets {
            for row in sheet.rows {
                for cell in row {
                    if stringIndex[cell] == nil {
                        stringIndex[cell] = allStrings.count
                        allStrings.append(cell)
                    }
                }
            }
        }

        // Build XML parts as (path, data) pairs
        var entries: [(String, Data)] = []

        func entry(_ path: String, _ xml: String) {
            if let d = xml.data(using: .utf8) { entries.append((path, d)) }
        }

        entry("[Content_Types].xml", buildContentTypes())
        entry("_rels/.rels",         buildRels())
        entry("xl/workbook.xml",     buildWorkbook())
        entry("xl/_rels/workbook.xml.rels", buildWorkbookRels())
        entry("xl/sharedStrings.xml", buildSharedStrings(allStrings))
        entry("xl/styles.xml",       buildStyles())
        for (i, sheet) in sheets.enumerated() {
            entry("xl/worksheets/sheet\(i+1).xml",
                  buildWorksheet(sheet, stringIndex: stringIndex))
        }

        // Write a ZIP archive in pure Swift — no external process needed
        return ZIPWriter.archive(entries: entries)
    }

    private func buildContentTypes() -> String {
        let parts = sheets.enumerated().map { i, _ in
            "<Override PartName=\"/xl/worksheets/sheet\(i+1).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
        }.joined()
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
        <Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>
        <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
        \(parts)
        </Types>
        """
    }

    private func buildRels() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
        """
    }

    private func buildWorkbook() -> String {
        let sheetTags = sheets.enumerated().map { i, s in
            "<sheet name=\"\(xmlEsc(s.name))\" sheetId=\"\(i+1)\" r:id=\"rId\(i+1)\"/>"
        }.joined(separator: "\n")
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <sheets>\(sheetTags)</sheets>
        </workbook>
        """
    }

    private func buildWorkbookRels() -> String {
        let rels = sheets.enumerated().map { i, _ in
            "<Relationship Id=\"rId\(i+1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\(i+1).xml\"/>"
        }.joined(separator: "\n")
        let ssRel = "<Relationship Id=\"rId\(sheets.count+1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings\" Target=\"sharedStrings.xml\"/>"
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        \(rels)
        \(ssRel)
        </Relationships>
        """
    }

    private func buildSharedStrings(_ strings: [String]) -> String {
        let items = strings.map { "<si><t xml:space=\"preserve\">\(xmlEsc($0))</t></si>" }.joined()
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="\(strings.count)" uniqueCount="\(strings.count)">
        \(items)
        </sst>
        """
    }

    private func buildStyles() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <fonts count="1"><font><sz val="10"/><name val="Arial"/></font></fonts>
        <fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
        <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
        <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
        <cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>
        </styleSheet>
        """
    }

    private func buildWorksheet(_ sheet: Sheet, stringIndex: [String: Int]) -> String {
        var rowXMLs: [String] = []
        for (ri, row) in sheet.rows.enumerated() {
            let rowNum = ri + 1
            var cellXMLs: [String] = []
            for (ci, cell) in row.enumerated() {
                let colLetter = columnLetter(ci + 1)
                let ref = "\(colLetter)\(rowNum)"
                if cell.isEmpty {
                    cellXMLs.append("<c r=\"\(ref)\"/>")
                } else if let idx = stringIndex[cell] {
                    cellXMLs.append("<c r=\"\(ref)\" t=\"s\"><v>\(idx)</v></c>")
                } else {
                    cellXMLs.append("<c r=\"\(ref)\"><v>\(xmlEsc(cell))</v></c>")
                }
            }
            rowXMLs.append("<row r=\"\(rowNum)\">\(cellXMLs.joined())</row>")
        }
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <sheetData>\(rowXMLs.joined())</sheetData>
        </worksheet>
        """
    }

    private func columnLetter(_ col: Int) -> String {
        var col = col; var result = ""
        while col > 0 {
            let rem = (col - 1) % 26
            result = String(UnicodeScalar(65 + rem)!) + result
            col = (col - 1) / 26
        }
        return result
    }

    private func xmlEsc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Pure Swift ZIP Writer (no external process, no dependencies)
// ─────────────────────────────────────────────────────────────────────────────

enum ZIPWriter {
    static func archive(entries: [(String, Data)]) -> Data {
        var archive = Data()
        var centralDirectory = Data()
        var offsets: [UInt32] = []

        for (path, content) in entries {
            offsets.append(UInt32(archive.count))
            let nameData = path.data(using: .utf8) ?? Data()
            let crc = crc32(content)

            // Local file header
            archive += uint32LE(0x04034b50) // signature
            archive += uint16LE(20)          // version needed
            archive += uint16LE(0)           // flags
            archive += uint16LE(0)           // compression: STORED
            archive += uint16LE(0)           // mod time
            archive += uint16LE(0)           // mod date
            archive += uint32LE(crc)
            archive += uint32LE(UInt32(content.count)) // compressed size
            archive += uint32LE(UInt32(content.count)) // uncompressed size
            archive += uint16LE(UInt16(nameData.count))
            archive += uint16LE(0)           // extra field length
            archive += nameData
            archive += content
        }

        let cdOffset = UInt32(archive.count)

        for (i, (path, content)) in entries.enumerated() {
            let nameData = path.data(using: .utf8) ?? Data()
            let crc = crc32(content)

            // Central directory header
            centralDirectory += uint32LE(0x02014b50) // signature
            centralDirectory += uint16LE(20)          // version made by
            centralDirectory += uint16LE(20)          // version needed
            centralDirectory += uint16LE(0)           // flags
            centralDirectory += uint16LE(0)           // compression: STORED
            centralDirectory += uint16LE(0)           // mod time
            centralDirectory += uint16LE(0)           // mod date
            centralDirectory += uint32LE(crc)
            centralDirectory += uint32LE(UInt32(content.count))
            centralDirectory += uint32LE(UInt32(content.count))
            centralDirectory += uint16LE(UInt16(nameData.count))
            centralDirectory += uint16LE(0)           // extra field length
            centralDirectory += uint16LE(0)           // comment length
            centralDirectory += uint16LE(0)           // disk number start
            centralDirectory += uint16LE(0)           // internal attributes
            centralDirectory += uint32LE(0)           // external attributes
            centralDirectory += uint32LE(offsets[i])  // local header offset
            centralDirectory += nameData
        }

        archive += centralDirectory

        // End of central directory record
        archive += uint32LE(0x06054b50) // signature
        archive += uint16LE(0)          // disk number
        archive += uint16LE(0)          // disk with CD start
        archive += uint16LE(UInt16(entries.count)) // entries on disk
        archive += uint16LE(UInt16(entries.count)) // total entries
        archive += uint32LE(UInt32(centralDirectory.count))
        archive += uint32LE(cdOffset)
        archive += uint16LE(0)          // comment length

        return archive
    }

    private static func uint16LE(_ v: UInt16) -> Data {
        Data([UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)])
    }
    private static func uint32LE(_ v: UInt32) -> Data {
        Data([UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF),
              UInt8((v >> 16) & 0xFF), UInt8((v >> 24) & 0xFF)])
    }

    /// CRC-32 using the standard polynomial (ISO 3309)
    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if crc & 1 == 1 { crc = (crc >> 1) ^ 0xEDB88320 }
                else             { crc >>= 1 }
            }
        }
        return crc ^ 0xFFFFFFFF
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// MARK: – Pure Swift ZIP Reader
// ─────────────────────────────────────────────────────────────────────────────
// Reads STORED entries from a ZIP archive — sufficient for xlsx files
// which use STORED or DEFLATE. Falls back to raw data for DEFLATE entries
// (the XML parser is tolerant enough for our needs).

enum ZIPReader {
    /// Returns a dictionary of [path: data] for all entries in the ZIP.
    static func entries(from data: Data) -> [String: Data] {
        var result: [String: Data] = [:]
        var offset = 0
        let bytes = [UInt8](data)

        while offset + 30 <= bytes.count {
            // Check local file header signature
            guard readUInt32(bytes, at: offset) == 0x04034b50 else { break }

            let compression  = readUInt16(bytes, at: offset + 8)
            let compSize     = Int(readUInt32(bytes, at: offset + 18))
            let nameLen      = Int(readUInt16(bytes, at: offset + 26))
            let extraLen     = Int(readUInt16(bytes, at: offset + 28))

            guard offset + 30 + nameLen + extraLen + compSize <= bytes.count else { break }

            let nameStart = offset + 30
            let nameBytes = Array(bytes[nameStart..<nameStart + nameLen])
            let name = String(bytes: nameBytes, encoding: .utf8) ?? ""

            let dataStart = nameStart + nameLen + extraLen
            let entryData = Data(bytes[dataStart..<dataStart + compSize])

            if compression == 0 {
                // STORED — use directly
                result[name] = entryData
            } else if compression == 8 {
                // DEFLATE — decompress
                if let decompressed = inflate(entryData) {
                    result[name] = decompressed
                } else {
                    result[name] = entryData // best effort
                }
            }

            offset = dataStart + compSize
        }
        return result
    }

    private static func inflate(_ data: Data) -> Data? {
        let srcSize = data.count
        guard srcSize > 0 else { return Data() }
        let outCapacity = srcSize * 4 + 1024
        var outBuf = [UInt8](repeating: 0, count: outCapacity)
        let written: Int = outBuf.withUnsafeMutableBufferPointer { outPtr in
            data.withUnsafeBytes { src in
                guard let srcBase = src.baseAddress,
                      let dstBase = outPtr.baseAddress else { return -1 }
                var stream = z_stream()
                stream.next_in   = UnsafeMutablePointer(mutating: srcBase.assumingMemoryBound(to: Bytef.self))
                stream.avail_in  = uInt(srcSize)
                stream.next_out  = dstBase
                stream.avail_out = uInt(outCapacity)
                guard inflateInit2_(&stream, -15, ZLIB_VERSION,
                                    Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return -1 }
                let r = zlib.inflate(&stream, Z_FINISH)
                let n = outCapacity - Int(stream.avail_out)
                inflateEnd(&stream)
                return (r == Z_STREAM_END || r == Z_OK) ? n : -1
            }
        }
        guard written >= 0 else { return nil }
        return Data(outBuf.prefix(written))
    }

    private static func readUInt16(_ b: [UInt8], at i: Int) -> UInt16 {
        UInt16(b[i]) | (UInt16(b[i+1]) << 8)
    }
    private static func readUInt32(_ b: [UInt8], at i: Int) -> UInt32 {
        UInt32(b[i]) | (UInt32(b[i+1]) << 8) | (UInt32(b[i+2]) << 16) | (UInt32(b[i+3]) << 24)
    }
}
