import Foundation

struct Project: Identifiable, Hashable, Sendable {
    let path: String
    var lastOpened: Date?
    var isFavorite: Bool

    var id: String { path }
    var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    var name: String {
        let name = url.lastPathComponent
        return name.isEmpty ? path : name
    }

    /// "~/Code/acme-api" style path; keeps the user's real Unicode characters.
    var abbreviatedPath: String { (path as NSString).abbreviatingWithTildeInPath }

    var exists: Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    var missingText: String { "Folder not found: \(abbreviatedPath)" }

    /// Git detection: only looks for a `.git` entry in the folder itself.
    var isGitRepository: Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent(".git").path)
    }

    var isHomeDirectory: Bool {
        url.standardizedFileURL.path == FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
    }

    static func normalizedPath(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }
}

enum RelativeTime {
    private static let formatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    static func string(_ date: Date?) -> String {
        guard let date else { return "" }
        if Date().timeIntervalSince(date) < 60 { return "just now" }
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    /// Short, for lists of conversations: "5m", "2h", "Yesterday", "Mon", "3 Dec".
    static func age(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return "Now" }
        if minutes < 60 { return "\(minutes)m" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        // Late in the evening is not "yesterday" yet shortly after midnight.
        if days == 0 || minutes < 6 * 60 { return "\(minutes / 60)h" }
        if days == 1 { return "Yesterday" }
        var style = Date.FormatStyle(timeZone: calendar.timeZone)
        if days < 7 { return date.formatted(style.weekday(.abbreviated)) }
        style = style.day().month(.abbreviated)
        return date.formatted(calendar.isDate(date, equalTo: now, toGranularity: .year) ? style : style.year())
    }

    /// The same where there is room for words: "3 days ago", "last week".
    static func longAge(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return switch days {
        case 2..<7: "\(days) days ago"
        case 7..<14: "last week"
        default: age(date, now: now, calendar: calendar)
        }
    }
}
