import Foundation

/// The days on which a message was sent, one local `yyyy-MM-dd` per line.
enum DaysLog {
    /// Changed only by the self-check, which must not touch the real log.
    nonisolated(unsafe) static var fileURL = StateFile.folder.appendingPathComponent("days.txt")

    /// Adds the day once. Errors are ignored: the log must never block a message.
    static func record(_ date: Date = Date(), in file: URL = fileURL) {
        append(date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()), to: file)
    }

    /// Adds the line unless the file already has it.
    static func append(_ line: String, to file: URL) {
        var text = ""
        if FileManager.default.fileExists(atPath: file.path) {
            // Never overwrite a log that cannot be read.
            guard let old = try? String(contentsOf: file, encoding: .utf8) else { return }
            text = old
        }
        guard !text.split(whereSeparator: \.isNewline).contains(Substring(line)) else { return }
        if !text.isEmpty, !text.hasSuffix("\n") { text += "\n" }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (text + line + "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}

/// How many tabs came back at each start. Holds counts and file names only.
enum RestoreLog {
    /// Changed only by the self-check.
    nonisolated(unsafe) static var fileURL = StateFile.folder.appendingPathComponent("restores.txt")

    static func record(_ text: String) {
        DaysLog.append("\(Date().formatted(Date.ISO8601FormatStyle(timeZone: .current))) \(text)",
                       to: fileURL)
    }
}
