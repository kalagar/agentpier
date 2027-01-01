import SwiftUI

/// What the mic button uses, and the models on disk.
struct VoiceSettingsView: View {
    private var voice = Voice.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Choose what the mic button uses. Audio stays on this Mac.")
                    .font(Theme.Typeface.control)
                    .foregroundStyle(Theme.Palette.textSecondary)
                row(nil, name: "macOS Dictation", note: "Built in. No download. Words appear as you speak.") {}
                ForEach(Voice.models) { model in
                    row(model.id, name: model.displayName, note: model.note,
                        recommended: model.id == Voice.recommended.id) { controls(model) }
                }
                Text("Models use disk space: \(Self.size(voice.diskMegabytes))")
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.textMuted)
                if let error = voice.errorMessage {
                    Text(error).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.error)
                }
            }
            .padding(.horizontal, Theme.Space.xl)
            .padding(.vertical, Theme.Space.lg)
        }
    }

    private static func size(_ megabytes: Int) -> String {
        megabytes < 1000 ? "\(megabytes) MB" : String(format: "%.1f GB", Double(megabytes) / 1000)
    }

    /// `id` is nil for macOS dictation. Only what is on disk can be picked.
    private func row(_ id: String?, name: String, note: String, recommended: Bool = false,
                     @ViewBuilder trailing: () -> some View) -> some View {
        let on = voice.selected == id
        let ready = id.map(voice.installed.contains) ?? true
        return HStack(spacing: Theme.Space.sm) {
            Button { voice.selected = id } label: {
                HStack(spacing: Theme.Space.sm) {
                    Image(systemName: on ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(on ? Theme.Palette.focus : Theme.Palette.borderStrong)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2.zoomed) {
                        HStack(spacing: Theme.Space.xs) {
                            Text(name).font(Theme.Typeface.controlMedium).foregroundStyle(Theme.Palette.textPrimary)
                            if recommended {
                                Text("Recommended")
                                    .font(Theme.Typeface.sectionLabel)
                                    .foregroundStyle(Theme.Palette.focus)
                                    .padding(.horizontal, 6.zoomed)
                                    .background(Theme.Palette.selection, in: RoundedRectangle(cornerRadius: Theme.Radius.key))
                            }
                        }
                        Text(note).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!ready)
            .accessibilityAddTraits(on ? .isSelected : [])
            trailing()
        }
        .padding(.horizontal, 14.zoomed)
        .padding(.vertical, 10.zoomed)
        .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.row))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.row)
            .strokeBorder(on ? Theme.Palette.focus : Theme.Palette.border))
    }

    @ViewBuilder private func controls(_ model: VoiceModel) -> some View {
        if let done = voice.downloads[model.id] {
            if done < 1 {
                VStack(alignment: .trailing, spacing: Theme.Space.xxs) {
                    ProgressView(value: done).tint(Theme.Palette.focus).frame(width: 160.zoomed)
                    Text("\(Self.size(Int(done * Double(model.megabytes)))) of \(Self.size(model.megabytes)) · \(Int(done * 100))%")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            } else {
                ProgressView().controlSize(.small).zoomedControl()
                Text(model.tinyASR == nil ? "Preparing model…" : "Downloading…")
                    .font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textSecondary)
            }
            button("Cancel", model) { voice.cancel(model.id) }
        } else {
            let size = voice.installed.contains(model.id) ? model.tinyASR?.diskMegabytes ?? model.megabytes : model.megabytes
            Text(Self.size(size)).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted)
            if voice.installed.contains(model.id) {
                Label("Installed", systemImage: "checkmark.circle")
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.success)
                button("Delete", model) { voice.delete(model.id) }
            } else {
                button("Download", model) { voice.download(model) }
            }
        }
    }

    private func button(_ title: String, _ model: VoiceModel, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(AccountButtonStyle(agent: .fallback, secondary: true, height: 26))
            .accessibilityLabel("\(title) \(model.displayName)")
    }
}

/// The mic button while recording or transcribing, `idle` otherwise.
struct MicSlot<Idle: View>: View {
    @ViewBuilder var idle: Idle
    private var voice = Voice.shared

    init(@ViewBuilder idle: () -> Idle) { self.idle = idle() }

    var body: some View {
        switch voice.state {
        case .idle: idle
        case .recording(let since):
            Button { voice.toggle() } label: {
                chip(Theme.Palette.error) {
                    Image(systemName: "stop.fill").foregroundStyle(Theme.Palette.error)
                    Text(since, style: .timer).monospacedDigit()
                }
            }
            .buttonStyle(.plain)
            .keyboardShortcut("d", modifiers: [.command, .shift])
            .help("Stop recording (⇧⌘D)")
            .accessibilityLabel("Stop recording")
        case .preparing: busy("Preparing model…")
        case .transcribing: busy("Transcribing…")
        }
    }

    private func busy(_ title: String) -> some View {
        chip(Theme.Palette.border) {
            ProgressView().controlSize(.small).zoomedControl()
            Text(title)
        }
    }

    private func chip(_ stroke: Color, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 6.zoomed, content: content)
            .font(Theme.Typeface.secondary)
            .foregroundStyle(Theme.Palette.textSecondary)
            .padding(.horizontal, 10.zoomed)
            .frame(height: 28.zoomed)
            .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(stroke))
            .fixedSize()
    }
}
