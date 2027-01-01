import CryptoKit
import Foundation

struct TinyASR {
    let language: String
    private let pack: String
    private let digest: String

    static let models: [VoiceModel] = [
        model("en", "English", 35, "en-ru-uk.tzf",
              "78ab8bfdf294829dcc804ec9403283bb9ce4e69483ea59812c49ea5934b7ee69"),
        model("de", "German", 34, "fr-de.tzf",
              "18d414e8063fc51930fde88790432d1072043f8a23962c494371471d3cdbb4dc"),
        model("fa", "Persian", 32, "en-fa.tzf",
              "35464d05b0f542c898a1194fb7d5abcb99f2743760abcf4dc48934e08a0583c8"),
    ]

    private static let revision = "e536ec4abc61625b162a37275b9bdb6b23c1cc5d"
    private static let vad = "silero_vad.onnx"
    private static let vadDigest = "f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31"
    private static let base = URL.applicationSupportDirectory.appending(path: "AgentPier/TinyASR")

    private static func model(_ code: String, _ name: String, _ mb: Int, _ pack: String, _ digest: String) -> VoiceModel {
        VoiceModel(id: "tinyasr-\(code)", name: name, megabytes: mb, note: "On-device dictation",
                   tinyASR: TinyASR(language: code, pack: pack, digest: digest))
    }

    private var folder: URL { Self.base.appending(path: language) }

    var installed: Bool {
        [pack, Self.vad].allSatisfy {
            FileManager.default.fileExists(atPath: folder.appending(path: $0).path)
        }
    }

    var diskMegabytes: Int {
        let bytes = [pack, Self.vad].reduce(0) { total, name in
            let values = try? folder.appending(path: name).resourceValues(forKeys: [.fileSizeKey])
            return total + (values?.fileSize ?? 0)
        }
        return bytes / 1_000_000
    }

    func delete() throws {
        if FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
    }

    @MainActor func download() async throws {
        let files = FileManager.default
        // Publish both checked files together, after the last cancellation check.
        let stage = Self.base.appending(path: ".\(UUID().uuidString)")
        try files.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: stage) }
        try await Self.fetch(pack, digest: digest, into: stage)
        try await Self.fetch(Self.vad, digest: Self.vadDigest, into: stage)
        try Task.checkCancellation()
        if files.fileExists(atPath: folder.path) {
            _ = try files.replaceItemAt(folder, withItemAt: stage)
        } else {
            try files.moveItem(at: stage, to: folder)
        }
    }

    private static func fetch(_ name: String, digest: String, into stage: URL) async throws {
        let url = URL(string: "https://huggingface.co/TelegramMessenger/TinyASR/resolve/\(revision)/models/\(name).gz")!
        let (download, response) = try await URLSession.shared.download(from: url)
        defer { try? FileManager.default.removeItem(at: download) }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ProcessError.failed("TinyASR could not download \(name) (HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)).")
        }
        try Task.checkCancellation()
        let gzip = stage.appending(path: "\(name).gz")
        try FileManager.default.moveItem(at: download, to: gzip)
        let result = try await ProcessRunner.run("/usr/bin/gzip", ["-d", gzip.path])
        guard result.status == 0 else {
            throw ProcessError.failed("TinyASR could not unpack \(name).")
        }
        let bytes = try Data(contentsOf: stage.appending(path: name), options: .mappedIfSafe)
        let actual = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        guard actual == digest else {
            throw ProcessError.failed("The downloaded TinyASR file \(name) is damaged.")
        }
    }

    private static func helper() throws -> URL {
        guard let helper = Bundle.main.url(forAuxiliaryExecutable: "tinyasr-transcribe") else {
            throw ProcessError.notFound("tinyasr-transcribe")
        }
        return helper
    }

    /// `recording` is a file, or "-" for live audio.
    private func arguments(_ recording: String) -> [String] {
        [folder.appending(path: pack).path, folder.appending(path: Self.vad).path, language, recording]
    }

    /// The words while the user speaks.
    func listen(_ onText: @escaping @MainActor @Sendable (String) -> Void) throws -> LiveDictation {
        try LiveDictation(helper: Self.helper(), arguments: arguments("-"), onText: onText)
    }

    func text(of recording: URL) async throws -> String {
        let result = try await ProcessRunner.run(Self.helper().path, arguments(recording.path), timeout: 300)
        guard result.status == 0 else {
            let reason = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ProcessError.failed(reason.isEmpty ? "The TinyASR process stopped." : reason)
        }
        return try Self.transcript(result.stdout)
    }

    static func transcript(_ output: String) throws -> String {
        struct Word: Decodable { let text: String }
        let decoder = JSONDecoder()
        return try output.split(separator: "\n").flatMap { line in
            try decoder.decode([Word].self, from: Data(line.utf8)).map(\.text)
        }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
