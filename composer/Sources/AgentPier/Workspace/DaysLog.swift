import Foundation

/// The days on which a message was sent, one local `yyyy-MM-dd` per line.
enum DaysLog {
    static var fileURL: URL {
        PreferencesStore.fileURL.deletingLastPathComponent().appendingPathComponent("days.txt")
    }

    /// Adds the day once. Errors are ignored: the log must never block a message.
    static func record(_ date: Date = Date(), in file: URL = fileURL) {
        let day = date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        var text = ""
        if FileManager.default.fileExists(atPath: file.path) {
            // Never overwrite a log that cannot be read.
            guard let old = try? String(contentsOf: file, encoding: .utf8) else { return }
            text = old
        }
        guard !text.split(whereSeparator: \.isNewline).contains(Substring(day)) else { return }
        if !text.isEmpty, !text.hasSuffix("\n") { text += "\n" }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (text + day + "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}
