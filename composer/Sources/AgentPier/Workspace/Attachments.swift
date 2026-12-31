import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// A file or folder of a message, by its path. A pasted image is a file in
/// AgentPier's own folder until no unsent message needs it.
struct Attachment: Codable, Hashable, Identifiable, Sendable {
    var path: String
    /// The file that AgentPier copied or converted to make this one.
    var original: String?

    var id: String { path }
    var name: String { (path as NSString).lastPathComponent }
    /// Goes to the agent as an image. Other pictures, such as SVG, are files.
    var isImage: Bool { UTType(filenameExtension: (path as NSString).pathExtension).map(Self.kinds.contains) ?? false }

    private static let kinds: [UTType] = [.png, .jpeg, .gif, .webP, .heic, .heif]
    /// Codex cannot look at these.
    private static let converted: [UTType] = [.heic, .heif, .tiff]
    static let imageLimit = 20 * 1024 * 1024

    /// Changed only by the self-check.
    nonisolated(unsafe) static var folder = StateFile.folder.appendingPathComponent("attachments")

    struct Issue: LocalizedError {
        let text: String
        var errorDescription: String? { text }
    }

    /// Why it cannot be sent. Never opens a file that is not an image.
    var problem: String? {
        let files = FileManager.default
        guard files.fileExists(atPath: path) else { return "“\(name)” can't be found." }
        guard files.isReadableFile(atPath: path) else { return "AgentPier has no permission to read “\(name)”." }
        if path.contains(where: \.isNewline) { return "“\(name)” has a line break in its path, so it can't be attached." }
        guard isImage else { return nil }
        let size = (try? files.attributesOfItem(atPath: (path as NSString).resolvingSymlinksInPath)[.size] as? Int) ?? 0
        if size == 0 { return "“\(name)” is empty." }
        if size > Self.imageLimit { return "“\(name)” is larger than 20 MB, the limit for an image." }
        return imageType == nil ? "“\(name)” can't be read as an image." : nil
    }

    /// By its content, because the name can be wrong.
    private var imageType: UTType? {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let type = (CGImageSourceGetType(source) as String?).flatMap({ UTType($0) }), Self.kinds.contains(type),
              CGImageSourceCopyPropertiesAtIndex(source, 0, nil) != nil else { return nil }
        return type
    }

    /// Claude takes images inside the message. Reads the file, so not for the main thread.
    func claudeBlock() throws -> [String: Any] {
        guard let type = imageType?.preferredMIMEType else { throw Issue(text: problem ?? "“\(name)” can't be read as an image.") }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        return ["type": "image", "source": ["type": "base64", "media_type": type, "data": data.base64EncodedString()]]
    }

    /// Names that tell files with the same name apart.
    static func labels(_ list: [Attachment]) -> [String] {
        list.map { item in
            let same = list.filter { $0.name == item.name }
            if same.count == 1 { return item.name }
            func short(_ item: Attachment) -> String { (item.path as NSString).pathComponents.suffix(2).joined(separator: "/") }
            return same.filter { short($0) == short(item) }.count == 1 ? short(item) : (item.path as NSString).abbreviatingWithTildeInPath
        }
    }

    // MARK: Adding

    enum Source {
        case file(URL)
        case image(Data, UTType)
    }

    /// Adds what can be attached. Returns why the rest cannot.
    /// ponytail: copies and converts on the main thread; move it off if a paste is ever felt.
    static func add(_ sources: [Source], to list: inout [Attachment]) -> String? {
        var issues: [String] = []
        for source in sources {
            do {
                if let new = try make(source, beside: list) { list.append(new) }
            } catch {
                issues.append(error.localizedDescription)
            }
        }
        return issues.isEmpty ? nil : issues.joined(separator: "\n")
    }

    /// Nil when it is attached already.
    private static func make(_ source: Source, beside list: [Attachment]) throws -> Attachment? {
        switch source {
        case .file(let url):
            let found = Attachment(path: url.standardizedFileURL.path)
            if list.contains(where: { $0.path == found.path || $0.original == found.path }) { return nil }
            if let problem = found.problem { throw Issue(text: problem) }
            guard found.isImage, let type = found.imageType else { return found }
            if converted.contains(type) {
                let name = (found.name as NSString).deletingPathExtension + ".jpeg"
                return try keep(name, original: found.path) {
                    try convert(CGImageSourceCreateWithURL(url as CFURL, nil), to: .jpeg, at: $0)
                }
            }
            // macOS deletes these soon, for example the preview of a new screenshot.
            guard found.path.contains("/TemporaryItems/") else { return found }
            return try keep(found.name, original: found.path) { try FileManager.default.copyItem(at: url, to: $0) }

        case .image(let data, let type):
            let taken = Set(list.map { ($0.name as NSString).deletingPathExtension })
            let stem = (["Pasted image"] + (2...list.count + 2).map { "Pasted image \($0)" }).first { !taken.contains($0) }!
            let kind: UTType = type == .tiff ? .png : converted.contains(type) ? .jpeg : type
            return try keep("\(stem).\(kind.preferredFilenameExtension ?? "png")") {
                if kind == type { try data.write(to: $0) } else { try convert(CGImageSourceCreateWithData(data as CFData, nil), to: kind, at: $0) }
            }
        }
    }

    private static func convert(_ source: CGImageSource?, to type: UTType, at url: URL) throws {
        guard let source, let target = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImageFromSource(target, source, 0, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw CocoaError(.fileWriteUnknown) }
    }

    /// A file of AgentPier's own that only the user can read. Each has its own
    /// folder, so its name can stay as it is.
    private static func keep(_ name: String, original: String? = nil, write: (URL) throws -> Void) throws -> Attachment {
        let files = FileManager.default, place = folder.appendingPathComponent(UUID().uuidString), file = place.appendingPathComponent(name)
        do {
            try files.createDirectory(at: place, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try write(file)
            try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        } catch {
            try? files.removeItem(at: place)
            throw Issue(text: "“\(name)” could not be saved: \(error.localizedDescription)")
        }
        let kept = Attachment(path: file.path, original: original)
        if let problem = kept.problem {
            try? files.removeItem(at: place)
            throw Issue(text: problem)
        }
        return kept
    }

    /// Deletes AgentPier's own copies that no unsent message uses, and nothing else.
    static func sweep(_ folder: URL, keeping used: [Attachment]) {
        let files = FileManager.default, used = Set(used.map(\.path))
        for name in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] where UUID(uuidString: name) != nil {
            let place = folder.appendingPathComponent(name)
            if !used.contains(where: { $0.hasPrefix(place.path + "/") }) { try? files.removeItem(at: place) }
        }
    }

    // MARK: Paste, drop and choose

    private static let imageTypes: [UTType] = [.png, .jpeg, .gif, .webP, .heic, .tiff]

    private static func files(on board: NSPasteboard) -> [Source] {
        let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [NSURL] ?? []
        return urls.map { .file($0.filePathURL ?? $0 as URL) }
    }

    private static func images(on board: NSPasteboard) -> [Source] {
        (board.pasteboardItems ?? []).compactMap { item in
            for type in imageTypes {
                if let data = item.data(forType: .init(type.identifier)), !data.isEmpty { return .image(data, type) }
            }
            return nil
        }
    }

    /// Text wins: spreadsheets and web pages add a picture of what was copied.
    /// The address that some browsers add to an image is no such text.
    static func pasted(from board: NSPasteboard) -> [Source] {
        let files = files(on: board)
        guard files.isEmpty else { return files }
        let text = board.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let isAddress = !text.contains(where: \.isWhitespace) && ["http", "https", "file", "data", "blob"].contains(URL(string: text)?.scheme)
        return text.isEmpty || isAddress ? images(on: board) : []
    }

    static let dropTypes: [NSPasteboard.PasteboardType] = [.fileURL] + imageTypes.map { .init($0.identifier) }
        + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) }

    static func canTake(_ board: NSPasteboard) -> Bool { board.availableType(from: dropTypes) != nil }

    /// Files that another app still has to write come later, one by one.
    @MainActor
    static func dropped(from board: NSPasteboard, _ add: @escaping @MainActor ([Source]) -> Void) -> Bool {
        let now = files(on: board), found = now.isEmpty ? images(on: board) : now
        guard found.isEmpty else { add(found); return true }
        let promises = board.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
        // Its name makes `make` keep a copy of an image.
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("TemporaryItems/AgentPier-\(UUID().uuidString)")
        guard !promises.isEmpty, (try? FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)) != nil else { return false }
        for promise in promises {
            promise.receivePromisedFiles(atDestination: place, operationQueue: .main) { url, error in
                MainActor.assumeIsolated {
                    guard error == nil else { return NSSound.beep() }
                    add([.file(url)])
                    // An image was copied. The agent still has to read any other file, and macOS deletes it later.
                    if Attachment(path: url.path).isImage { try? FileManager.default.removeItem(at: url) }
                }
            }
        }
        return true
    }

    /// The Mac's file window. `done` also runs after Cancel.
    @MainActor
    static func choose(in directory: String?, _ add: @escaping @MainActor ([Source]) -> Void, done: @escaping @MainActor () -> Void) {
        guard let window = NSApp.keyWindow, window.attachedSheet == nil else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Attach"
        panel.message = "Choose files to attach"
        panel.directoryURL = directory.map { URL(fileURLWithPath: $0, isDirectory: true) }
        panel.beginSheetModal(for: window) { response in
            MainActor.assumeIsolated {
                if response == .OK { add(panel.urls.map { .file($0) }) }
                done()
            }
        }
    }
}

/// A Codex skill that the user chose from the list. Several can have the same
/// name, so its path always goes with it. Never saved.
struct Skill: Hashable, Sendable {
    let name: String
    let path: String

    /// `$name` is in the text as a whole word. A sentence can go on after it,
    /// but `$name-more`, `$name:more` and `$name.more` are other names.
    func isNamed(in text: String) -> Bool {
        let word = NSRegularExpression.escapedPattern(for: "$" + name)
        return text.range(of: #"(?<![^\s(\[{])"# + word + #"(?=[.,;:!?)\]}]*(?:\s|$))"#, options: .regularExpression) != nil
    }
}

extension [Skill] {
    /// A message holds one skill per name: a later choice replaces the earlier one.
    func choosing(_ skill: Skill) -> [Skill] { filter { $0.name != skill.name } + [skill] }
}

/// A message as the user wrote it.
struct Draft: Equatable, Sendable {
    var text: String
    var attachments: [Attachment] = []
    /// Chosen from the list for this message. One whose name is removed stays,
    /// and counts again if the name is back.
    var skills: [Skill] = []

    /// The skills to send: those whose name the text holds.
    var namedSkills: [Skill] { skills.filter { $0.isNamed(in: text) } }

    /// Several messages as one. Of one name, the skill further down counts,
    /// and a named one before one whose name was removed.
    static func joined(_ drafts: [Draft]) -> Draft {
        let written = drafts.filter { !$0.text.isEmpty }
        let removed = drafts.flatMap { draft in draft.skills.filter { !$0.isNamed(in: draft.text) } }
        return Draft(text: written.map(\.text).joined(separator: "\n\n"), attachments: drafts.flatMap(\.attachments),
                     skills: (removed + drafts.flatMap(\.namedSkills)).reduce(into: []) { $0 = $0.choosing($1) })
    }

    var isEmpty: Bool { attachments.isEmpty && text.allSatisfy(\.isWhitespace) }
    var images: [Attachment] { attachments.filter(\.isImage) }
    /// Why it cannot be sent.
    var problem: String? {
        let problems = attachments.compactMap(\.problem)
        return problems.isEmpty ? nil : problems.joined(separator: "\n")
    }
    /// Its text in the chat, or else its attachments.
    var title: String { text.allSatisfy(\.isWhitespace) ? attachments.map(\.name).joined(separator: ", ") : text }

    private static let heading = "Attached files:"

    /// The title of a conversation that began with such a message.
    static func title(of message: String) -> String {
        let (text, files) = read(message)
        return text.isEmpty ? files.joined(separator: ", ") : text
    }

    /// What the agent reads: the text, and the paths of files that are not images.
    var message: String {
        let files = attachments.filter { !$0.isImage }.map { "- \($0.path)" }
        return [text.trimmingCharacters(in: .whitespacesAndNewlines), files.isEmpty ? "" : ([Self.heading] + files).joined(separator: "\n")]
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// The user's own text in such a message, and the names of its files.
    static func read(_ message: String) -> (text: String, files: [String]) {
        guard let start = message.range(of: heading + "\n- /", options: .backwards)?.lowerBound,
              start == message.startIndex || message[..<start].hasSuffix("\n\n") else { return (message, []) }
        let lines = message[start...].split(separator: "\n").dropFirst()
        guard lines.allSatisfy({ $0.hasPrefix("- /") }) else { return (message, []) }
        return (message[..<start].trimmingCharacters(in: .whitespacesAndNewlines), lines.map { (String($0.dropFirst(2)) as NSString).lastPathComponent })
    }
}

// MARK: Views

/// Figma's "Attachment".
struct AttachmentChip: View {
    let label: String
    var missing = false
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: missing ? "exclamationmark.triangle" : "doc.text")
                .font(Theme.font(13))
                .foregroundStyle(missing ? Theme.Palette.warning : Theme.Palette.textSecondary)
                .frame(width: 16.zoomed, height: 16.zoomed)
                .accessibilityLabel(missing ? "Missing" : "File")
            Text(label.directed)
                .font(Theme.Typeface.path)
                .foregroundStyle(Theme.Palette.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark").font(Theme.font(10)).frame(width: 14.zoomed, height: 14.zoomed).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.Palette.textSecondary)
                .help("Remove")
                .accessibilityLabel("Remove \(label)")
            }
        }
        .padding(.horizontal, Theme.Space.xs)
        .frame(height: 32.zoomed)
        .frame(maxWidth: 260.zoomed)
        .background(Theme.Palette.popoverBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.Palette.border))
        .fixedSize() // As wide as the name.
    }
}

/// The attachments of an unsent message, above its text. Scrolls after three lines.
struct AttachmentList: View {
    @Binding var attachments: [Attachment]

    var body: some View {
        if !attachments.isEmpty {
            ScrollView {
                WrappingRow(spacing: Theme.Space.xs, lastAtEdge: false) {
                    ForEach(Array(zip(attachments, Attachment.labels(attachments))), id: \.0.id) { item, label in
                        let missing = !FileManager.default.fileExists(atPath: item.path)
                        AttachmentChip(label: label, missing: missing) { attachments.removeAll { $0.id == item.id } }
                            .help(missing ? "\(item.path) can't be found" : item.original ?? item.path)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 112.zoomed)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Over a message box while something is dragged onto it.
struct DropHint: View {
    let text: String
    let icon: String
    let accent: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(Theme.Typeface.controlMedium)
            .foregroundStyle(accent)
            .padding(.horizontal, 14.zoomed).padding(.vertical, 8.zoomed)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.corner(24), style: .circular).fill(Theme.Palette.popoverBackground))
            .allowsHitTesting(false)
    }
}

extension View {
    /// Takes files that are dropped beside the text; the text view takes its own.
    func dropsFiles(_ on: Bool = true, targeted: Binding<Bool>, _ add: @escaping @MainActor ([Attachment.Source]) -> Void) -> some View {
        modifier(FileDrop(on: on, targeted: targeted, add: add))
    }
}

private struct FileDrop: ViewModifier {
    let on: Bool
    @Binding var targeted: Bool
    let add: @MainActor ([Attachment.Source]) -> Void
    @Environment(\.isEnabled) private var enabled

    /// Exists only while it takes files: a hidden tab's, or one for no types, would take them from the view below.
    func body(content: Content) -> some View {
        content.background {
            if on, enabled {
                Color.clear.contentShape(Rectangle())
                    .onDrop(of: Attachment.dropTypes.compactMap { UTType($0.rawValue) }, isTargeted: $targeted) { _ in
                        Attachment.dropped(from: NSPasteboard(name: .drag), add)
                    }
            }
        }
    }
}
