import AppKit
import AVFoundation
import Observation
import WhisperKit

// Lets the load task hand its instance back. Only `Voice`, on the main actor, holds one.
extension WhisperKit: @unchecked @retroactive Sendable {}

struct VoiceModel: Identifiable {
    let id: String
    let name: String
    /// Download size, from the repository's file list.
    let megabytes: Int
    let note: String
    var tinyASR: TinyASR? = nil

    var displayName: String { "\(tinyASR == nil ? "Whisper" : "TinyASR") \(name)" }
}

/// What one chat dictates with. Nil follows the default in Voice Settings.
@MainActor @Observable
final class VoiceChoice {
    var id: String?
}

/// The mic button uses macOS Dictation or a downloaded model.
/// Audio is transcribed on this Mac and the recording is deleted after.
@MainActor @Observable
final class Voice: NSObject, AVAudioRecorderDelegate {
    static let shared = Voice()

    static let whisperModels = [
        VoiceModel(id: "openai_whisper-base", name: "Base", megabytes: 147, note: "Fastest, least accurate"),
        VoiceModel(id: "openai_whisper-small_216MB", name: "Small", megabytes: 217, note: "Good on 8 GB Macs"),
        VoiceModel(id: "openai_whisper-large-v3-v20240930_626MB", name: "Large v3 Turbo", megabytes: 627, note: "Best balance"),
        VoiceModel(id: "openai_whisper-large-v3-v20240930", name: "Large v3 Turbo, full", megabytes: 1620, note: "Nearly as accurate, much faster"),
        VoiceModel(id: "openai_whisper-large-v3", name: "Large v3", megabytes: 3090, note: "Most accurate, slowest, needs memory"),
    ]
    static let models = whisperModels + TinyASR.models

    static var recommended: VoiceModel {
        whisperModels[ProcessInfo.processInfo.physicalMemory > 8 << 30 ? 2 : 1]
    }

    enum State: Equatable { case idle, recording(since: Date), preparing, transcribing }
    private(set) var state = State.idle
    /// Fraction done, by model id. 1 while Whisper prepares or TinyASR downloads.
    private(set) var downloads: [String: Double] = [:]
    private(set) var errorMessage: String?
    /// Models fully on disk.
    private(set) var installed = Set(models.filter {
        $0.tinyASR?.installed ?? FileManager.default.fileExists(atPath: marker($0.id).path)
    }.map(\.id))
    var diskMegabytes: Int {
        Self.models.filter { installed.contains($0.id) }.reduce(0) {
            $0 + ($1.tinyASR?.diskMegabytes ?? $1.megabytes)
        }
    }
    /// macOS dictation as a chat's choice, where nil means the default.
    static let system = "macos"
    /// A chat's model, or the default once that model is deleted.
    func resolved(_ choice: String?) -> String? {
        guard let choice, choice == Self.system || installed.contains(choice) else { return selected }
        return choice
    }

    /// The default for chats without a choice. nil is macOS dictation.
    var selected: String? = UserDefaults.standard.string(forKey: "voiceModel") {
        didSet { UserDefaults.standard.set(selected, forKey: "voiceModel") }
    }

    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var loaded: (id: String, kit: WhisperKit)?
    /// A load under way, so that whoever asks meanwhile waits for it.
    @ObservationIgnored private var loading: (id: String, task: Task<WhisperKit, Error>)?
    @ObservationIgnored private var recording: (recorder: AVAudioRecorder, model: VoiceModel)?
    @ObservationIgnored private var requestingMic = false
    @ObservationIgnored private weak var target: NSTextView?
    /// Return was pressed while at work: send the prompt once the text is in.
    @ObservationIgnored private var sends = false
    @ObservationIgnored private var returnKey: Any?
    /// TinyASR's words while recording, and why they stopped, if they failed.
    @ObservationIgnored private var live: LiveDictation?
    @ObservationIgnored private var liveFailure: String?
    private var editor: PromptEditor.Coordinator? { target?.delegate as? PromptEditor.Coordinator }

    private static let base = URL.applicationSupportDirectory.appending(path: "AgentPier/Whisper")
    private static let repo = base.appending(path: "models/argmaxinc/whisperkit-coreml")
    private static func folder(_ id: String) -> URL { repo.appending(path: id) }
    /// Written last, so a half finished download never counts.
    private static func marker(_ id: String) -> URL { folder(id).appending(path: ".ready") }

    // MARK: Models

    func download(_ model: VoiceModel) {
        guard tasks[model.id] == nil, !installed.contains(model.id) else { return }
        if let tinyASR = model.tinyASR {
            downloads[model.id] = 1
            errorMessage = nil
            tasks[model.id] = Task {
                defer {
                    downloads[model.id] = nil
                    tasks[model.id] = nil
                }
                do {
                    try await tinyASR.download()
                    installed.insert(model.id)
                    selected = model.id
                } catch {
                    if !Task.isCancelled { errorMessage = "Download failed: \(error.localizedDescription)" }
                }
            }
            return
        }
        downloads[model.id] = 0
        errorMessage = nil
        tasks[model.id] = Task {
            // The library's progress counts files, not bytes, so read the disk.
            let meter = Task {
                while !Task.isCancelled, (downloads[model.id] ?? 1) < 1 {
                    let bytes = Self.size(Self.folder(model.id))
                        + Self.size(Self.repo.appending(path: ".cache/huggingface/download/\(model.id)"))
                    if !Task.isCancelled {
                        downloads[model.id] = min(0.99, Double(bytes) / Double(model.megabytes * 1_000_000))
                    }
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            defer {
                meter.cancel()
                downloads[model.id] = nil
                tasks[model.id] = nil
            }
            do {
                _ = try await WhisperKit.download(variant: model.id, downloadBase: Self.base)
                meter.cancel()
                downloads[model.id] = 1
                // Fetches the tokenizer and compiles for this chip, so the first use is quick.
                _ = try await kit(model.id)
                try Task.checkCancellation()
                try Data().write(to: Self.marker(model.id))
                installed.insert(model.id)
                selected = model.id
            } catch {
                if Task.isCancelled {
                    remove(model.id)
                } else {
                    errorMessage = "Download failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func cancel(_ id: String) { tasks[id]?.cancel() }

    func delete(_ id: String) {
        if let tinyASR = TinyASR.models.first(where: { $0.id == id })?.tinyASR {
            do {
                try tinyASR.delete()
                installed.remove(id)
                if selected == id { selected = nil }
            } catch {
                errorMessage = "Could not delete the model: \(error.localizedDescription)"
            }
            return
        }
        if selected == id { selected = nil }
        remove(id)
    }

    private func remove(_ id: String) {
        if loaded?.id == id { loaded = nil }
        if loading?.id == id { loading = nil }
        installed.remove(id)
        try? FileManager.default.removeItem(at: Self.folder(id))
        try? FileManager.default.removeItem(at: Self.repo.appending(path: ".cache/huggingface/download/\(id)"))
    }

    private static func size(_ url: URL) -> Int {
        let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
        var total = 0
        while let file = files?.nextObject() as? URL {
            total += (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return total
    }

    /// Loads a Whisper model ahead of its use. A failure shows when it is used.
    func warm(_ id: String? = nil) {
        guard let id = id ?? selected, installed.contains(id),
              Self.whisperModels.contains(where: { $0.id == id }) else { return }
        Task { _ = try? await kit(id) }
    }

    private func kit(_ id: String) async throws -> WhisperKit {
        if let loaded, loaded.id == id { return loaded.kit }
        if let loading, loading.id == id { return try await loading.task.value }
        let task = Task {
            try await WhisperKit(WhisperKitConfig(
                downloadBase: Self.base, modelFolder: Self.folder(id).path,
                // The Neural Engine takes minutes to compile the large encoder, and
                // does it again whenever macOS drops its cache. The GPU takes seconds.
                computeOptions: ModelComputeOptions(audioEncoderCompute: .cpuAndGPU),
                verbose: false, load: true, download: false))
        }
        loading = (id, task)
        do {
            let kit = try await task.value
            // Not kept if the model was deleted, or another one asked for, meanwhile.
            if loading?.task == task { (loaded, loading) = ((id, kit), nil) }
            return kit
        } catch {
            if loading?.task == task { loading = nil }
            throw error
        }
    }

    // MARK: Mic

    private static func text(of path: String, with kit: WhisperKit) async throws -> String {
        let results = try await kit.transcribe(
            audioPath: path, decodeOptions: DecodingOptions(detectLanguage: true, skipSpecialTokens: true))
        return results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Starts or stops dictation into the focused prompt.
    func toggle(_ choice: VoiceChoice? = nil) {
        if case .recording = state { return finish() }
        guard state == .idle, !requestingMic else { return }
        let model = Self.models.first { $0.id == resolved(choice?.id) }
        if let model, let tinyASR = model.tinyASR, !tinyASR.installed {
            installed.remove(model.id)
            return fail("The TinyASR \(model.name) model is missing. Download it again in Voice Settings.")
        }
        guard let model, installed.contains(model.id) else {
            NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil)
            return
        }
        target = NSApp.keyWindow?.firstResponder as? NSTextView
        errorMessage = nil
        if model.tinyASR != nil, !(target is PromptTextView) {
            return fail("Focus the message box to start dictation.")
        }
        requestingMic = true
        Task {
            defer { requestingMic = false }
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                fail("Allow the microphone in System Settings > Privacy & Security.")
                return
            }
            guard state == .idle else { return }
            let file = FileManager.default.temporaryDirectory.appending(path: "agentpier-voice-\(UUID()).wav")
            do {
                let recorder = try AVAudioRecorder(url: file, settings: [
                    AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1,
                ])
                recorder.delegate = self
                guard recorder.record() else { throw CocoaError(.fileWriteUnknown) }
                recording = (recorder, model)
                state = .recording(since: Date())
                watchReturn()
                // Loads while the user talks.
                warm(model.id)
                listen(with: model)
            } catch {
                try? FileManager.default.removeItem(at: file)
                fail("Could not record: \(error.localizedDescription)")
            }
        }
    }

    /// For a Send while `draft` still shows live words: the final text is sent
    /// instead, as with Return.
    func holdSend(_ draft: String) -> Bool {
        guard let editor, editor.isDictating, editor.markdown == draft else { return false }
        sends = true
        if case .recording = state { finish() }
        return true
    }

    /// Without the preview, the recording still gives its text at the end.
    private func listen(with model: VoiceModel) {
        liveFailure = nil
        guard let tinyASR = model.tinyASR, let editor else { return }
        editor.beginDictation()
        do {
            live = try tinyASR.listen { [weak editor] in editor?.showDictation($0) }
        } catch {
            liveFailure = error.localizedDescription
        }
    }

    private func stopListening() {
        if let failure = live?.stop() { liveFailure = failure }
        live = nil
    }

    private func fail(_ message: String) {
        errorMessage = message
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }

    /// Return stops the recording and sends. Shift-Return stays a new line.
    private func watchReturn() {
        sends = false
        returnKey = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // 36 is Return, 76 the keypad's Enter.
            guard let self, [36, 76].contains(event.keyCode),
                  event.modifierFlags.isDisjoint(with: [.shift, .command, .option, .control]),
                  let target, event.window === target.window, target === event.window?.firstResponder
            else { return event }
            sends = true
            if case .recording = state { finish() }
            return nil
        }
    }

    private func unwatchReturn() {
        returnKey.map(NSEvent.removeMonitor)
        returnKey = nil
    }

    private func finish() {
        guard let (recorder, model) = recording else {
            unwatchReturn()
            return state = .idle
        }
        guard recorder.isRecording else {
            return recordingFailedOnMain(at: recorder.url, reason: "The recording was interrupted.")
        }
        state = model.tinyASR != nil || loaded?.id == model.id ? .transcribing : .preparing
        recorder.stop()
        // The live words stay until the final text takes their place.
        stopListening()
    }

    private func transcribe(_ recorder: AVAudioRecorder, with model: VoiceModel) {
        recording = nil
        Task {
            defer {
                recorder.deleteRecording()
                unwatchReturn()
                state = .idle
            }
            do {
                let text: String
                if let tinyASR = model.tinyASR {
                    text = try await tinyASR.text(of: recorder.url)
                    guard !text.isEmpty else { throw ProcessError.failed("No speech was detected.") }
                    guard let editor, editor.insertDictation(text, send: sends) else {
                        throw ProcessError.failed("The message box is no longer ready for dictation.")
                    }
                } else {
                    let kit = try await kit(model.id)
                    state = .transcribing
                    text = try await Self.text(of: recorder.url.path, with: kit)
                    if !text.isEmpty { target?.insertText(text, replacementRange: target?.selectedRange() ?? NSRange()) }
                    // Through the text view's delegate, as a typed Return would go.
                    if sends { target?.doCommand(by: #selector(NSResponder.insertNewline(_:))) }
                }
                if let liveFailure { fail("Live words did not work: \(liveFailure)") }
            } catch {
                // The draft goes back to how it was before.
                editor?.endDictation()
                fail("Could not transcribe: \(error.localizedDescription)")
            }
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        recordingFailed(at: recorder.url, reason: error?.localizedDescription ?? "The audio could not be saved.")
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        let url = recorder.url
        Task { @MainActor in
            guard let (current, model) = recording, current.url == url else { return }
            if flag, state == .transcribing || state == .preparing {
                transcribe(current, with: model)
            } else {
                recordingFailedOnMain(at: url, reason: "The recording ended unexpectedly.")
            }
        }
    }

    nonisolated private func recordingFailed(at url: URL, reason: String) {
        Task { @MainActor in
            recordingFailedOnMain(at: url, reason: reason)
        }
    }

    private func recordingFailedOnMain(at url: URL, reason: String) {
        guard let recorder = recording?.recorder, recorder.url == url else { return }
        recording = nil
        recorder.stop()
        recorder.deleteRecording()
        unwatchReturn()
        stopListening()
        editor?.endDictation()
        state = .idle
        fail("Could not record: \(reason)")
    }
}
