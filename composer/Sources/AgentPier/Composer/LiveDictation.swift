import AVFoundation

/// The words so far, from the events of the TinyASR helper's live mode.
struct LiveTranscript {
    private var committed: [String] = []
    private var open: [String] = []

    /// One line is a JSON array of events. The result is the whole text.
    mutating func read(_ line: Data) -> String {
        struct Word: Decodable { let text: String }
        struct Event: Decodable { let type: String; let words, open, tail: [Word]? }
        for event in (try? JSONDecoder().decode([Event].self, from: line)) ?? [] {
            switch event.type {
            case "commit":
                committed += (event.words ?? []).map(\.text)
                open = []
            case "partial":
                open = ((event.open ?? []) + (event.tail ?? [])).map(\.text)
            default: break
            }
        }
        return (committed + open).joined(separator: " ")
    }
}

/// Feeds the microphone to the helper while the recorder writes its file, for a
/// preview of the words. The final text still comes from the whole recording.
/// Not on the main actor: the audio tap and the pipe call back on their own threads.
final class LiveDictation: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let process = Process()
    private let input = Pipe(), output = Pipe(), errors = Pipe()
    private let writing = DispatchQueue(label: "AgentPier.LiveDictation")
    private var transcript = LiveTranscript() // Only the output handler uses these two.
    private var pending = Data()
    @MainActor private var stopped = false

    init(helper: URL, arguments: [String], onText: @escaping @MainActor @Sendable (String) -> Void) throws {
        let microphone = engine.inputNode
        let format = microphone.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let wanted = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: format, to: wanted) else {
            throw ProcessError.failed("The microphone's audio format cannot be read.")
        }
        process.executableURL = helper
        process.arguments = arguments
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        // A helper that has stopped must not take the app with it.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return handle.readabilityHandler = nil }
            guard let self else { return }
            pending += data
            while let end = pending.firstIndex(of: 0x0A) {
                let text = transcript.read(Data(pending[..<end]))
                pending = Data(pending[(end + 1)...])
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { if !self.stopped { onText(text) } }
                }
            }
        }
        try process.run()
        microphone.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * wanted.sampleRate / format.sampleRate) + 32
            guard let self, let samples = AVAudioPCMBuffer(pcmFormat: wanted, frameCapacity: capacity) else { return }
            var given = false
            converter.convert(to: samples, error: nil) { _, status in
                status.pointee = given ? .noDataNow : .haveData
                defer { given = true }
                return given ? nil : buffer
            }
            guard samples.frameLength > 0, let channel = samples.floatChannelData?[0] else { return }
            let data = Data(bytes: channel, count: Int(samples.frameLength) * MemoryLayout<Float>.size)
            writing.async { try? self.input.fileHandleForWriting.write(contentsOf: data) }
        }
        do {
            try engine.start()
        } catch {
            end()
            throw error
        }
    }

    /// Why the preview stopped by itself, if it did.
    @MainActor func stop() -> String? {
        stopped = true
        var failure: String?
        if !process.isRunning, process.terminationStatus != 0 {
            let data = (try? errors.fileHandleForReading.readToEnd()) ?? nil
            let reason = String(decoding: data ?? Data(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            failure = reason.isEmpty ? "The TinyASR process stopped." : reason
        }
        end()
        return failure
    }

    private func end() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        output.fileHandleForReading.readabilityHandler = nil
        // Ends a write that waits for the helper, before the pipe is closed.
        if process.isRunning { process.terminate() }
        writing.async { [input] in try? input.fileHandleForWriting.close() }
    }
}
