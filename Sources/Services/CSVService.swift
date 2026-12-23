import Foundation

enum CSVError: LocalizedError, Equatable {
    case notATimeLog
    case brokenQuotes(row: Int)
    case unreadableRow(Int)

    var errorDescription: String? {
        switch self {
        case .notATimeLog: "it is not a time log"
        case .brokenQuotes(let row): "the quotes in row \(row) do not match up"
        case .unreadableRow(let row): "row \(row) is not a valid entry"
        }
    }
}

/// Reads and writes TimeEntry arrays as CSV, compatible with the Python app's format.
///
/// Reading is strict about anything that would be lost when the log is written back: a row
/// that cannot be kept is an error, never skipped. Times are kept as they are written.
enum CSVService {
    private static let columns = [
        "date", "start_time", "end_time", "duration", "is_off_day", "is_overtime_taken", "note",
    ]
    /// The oldest files end after `is_off_day`.
    private static let requiredColumns = 5

    // MARK: - Reading

    static func parse(_ data: Data) throws -> [TimeEntry] {
        guard var text = String(data: data, encoding: .utf8) else { throw CSVError.notATimeLog }
        if text.unicodeScalars.first == "\u{FEFF}" { text.unicodeScalars.removeFirst() }

        let rows = try records(in: text)
        guard let header = rows.first?.map({ $0.lowercased() }),
              header.count >= requiredColumns,
              header == Array(columns.prefix(header.count)) else { throw CSVError.notATimeLog }

        return try rows.enumerated().dropFirst().map { index, fields in
            guard let entry = entry(from: fields, columnCount: header.count) else {
                throw CSVError.unreadableRow(index + 1)
            }
            return entry
        }
    }

    private static func entry(from fields: [String], columnCount: Int) -> TimeEntry? {
        guard (requiredColumns...columnCount).contains(fields.count),
              let date = DateFormatter.isoDate.date(from: fields[0]),
              let isOffDay = bool(fields[4]),
              let isOvertimeTaken = bool(fields.count > 5 ? fields[5] : "") else { return nil }
        return TimeEntry(
            date: date,
            startTime: fields[1],
            endTime: fields[2],
            duration: fields[3],
            isOffDay: isOffDay,
            isOvertimeTaken: isOvertimeTaken,
            note: fields.count > 6 ? fields[6] : ""
        )
    }

    private static func bool(_ field: String) -> Bool? {
        switch field.lowercased() {
        case "true": true
        case "false", "": false
        default: nil
        }
    }

    /// Splits CSV text into rows of fields. Quoted fields may hold commas, doubled quotes and
    /// line breaks, and keep their spaces. Blank lines are skipped.
    private static func records(in text: String) throws -> [[String]] {
        enum Place { case plain, quoted, afterQuote }

        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var place = Place.plain

        func endField() {
            let value = String(field)
            row.append(place == .afterQuote ? value : value.trimmingCharacters(in: .whitespaces))
            field = String.UnicodeScalarView()
            place = .plain
        }
        func endRow() {
            let isBlank = row.isEmpty && place == .plain && !field.contains { !$0.properties.isWhitespace }
            endField()
            if !isBlank { rows.append(row) }
            row = []
        }

        // Scalars, not characters: Swift reads "\r\n" as one character.
        for scalar in text.unicodeScalars {
            switch (place, scalar) {
            case (.quoted, "\""):
                place = .afterQuote
            case (.quoted, _):
                field.append(scalar)
            case (.afterQuote, "\""):
                field.append(scalar)
                place = .quoted
            case (_, ","):
                endField()
            case (_, "\n"), (_, "\r"):
                endRow()
            case (.afterQuote, _):
                guard scalar.properties.isWhitespace else { throw CSVError.brokenQuotes(row: rows.count + 1) }
            case (.plain, "\"") where !field.contains { !$0.properties.isWhitespace }:
                field = String.UnicodeScalarView()
                place = .quoted
            case (.plain, _):
                field.append(scalar)
            }
        }
        if place == .quoted { throw CSVError.brokenQuotes(row: rows.count + 1) }
        endRow()
        return rows
    }

    // MARK: - Writing

    static func encode(_ entries: [TimeEntry]) -> Data {
        var lines = [columns.joined(separator: ",")]
        for entry in entries {
            lines.append([
                entry.dateString,
                escape(entry.startTime),
                escape(entry.endTime),
                escape(entry.duration),
                String(entry.isOffDay),
                String(entry.isOvertimeTaken),
                escape(entry.note),
            ].joined(separator: ","))
        }
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    /// Quotes a field that would not read back the same without it.
    private static func escape(_ field: String) -> String {
        let needsQuotes = field.unicodeScalars.contains { [",", "\"", "\n", "\r"].contains($0) }
            || field != field.trimmingCharacters(in: .whitespaces)
        return needsQuotes ? "\"\(field.replacingOccurrences(of: "\"", with: "\"\""))\"" : field
    }
}
