import Foundation

/// A new chat that continues a copy of another conversation, cut after `at`: a
/// message of Claude's transcript, or a turn of Codex.
struct ForkPoint: Codable, Equatable, Sendable {
    var source: String
    var at: String
}

/// Where to cut a saved conversation for a fork from a message of the chat.
enum ChatFork {
    /// A message of the user, and the id that cuts after its answer.
    struct Segment: Equatable {
        var text: String
        var anchor: String?
    }

    /// The user message that a row belongs to, counted from the end among those with
    /// the same text, because a long conversation does not show its start.
    struct Pick: Equatable {
        var text: String
        var later: Int
        /// True for an answer, which the fork keeps with its message.
        var through: Bool
    }

    enum Cut: Equatable {
        /// Nothing comes before the message, so the new chat is empty.
        case start
        case after(String)
    }

    static func pick(_ items: [ChatItem], _ id: UUID) -> Pick? {
        guard let row = items.firstIndex(where: { $0.id == id }),
              let asked = items[...row].lastIndex(where: { $0.kind == .user }) else { return nil }
        let text = items[asked].text
        let later = items[(asked + 1)...].filter { $0.kind == .user && $0.text == text }.count
        return Pick(text: text, later: later, through: items[row].kind != .user)
    }

    /// Nil if the saved conversation does not have the message.
    /// ponytail: a message that the agent saved with another text is not found.
    static func cut(_ segments: [Segment], _ pick: Pick) -> Cut? {
        let same = segments.indices.filter { segments[$0].text == pick.text }
        guard same.count > pick.later else { return nil }
        let index = same[same.count - 1 - pick.later]
        // A message that joined a running turn shares its anchor.
        let anchor = pick.through ? segments[...index].last { $0.anchor != nil }?.anchor
            : segments[..<index].last { $0.anchor != nil && $0.anchor != segments[index].anchor }?.anchor
        return anchor.map(Cut.after) ?? .start
    }
}
