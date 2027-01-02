import Foundation

/// A chat as Markdown, for copying a message or carrying a conversation into a new chat.
enum ChatMarkdown {
    /// The message as it was written. Nil for rows that are not messages.
    static func text(of item: ChatItem) -> String? {
        switch item.kind {
        case .user:
            let files = item.attachments.map { "- \($0)" }.joined(separator: "\n")
            let parts = [item.text, files].filter { !$0.isEmpty }
            return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
        case .assistant:
            return item.text.isEmpty ? nil : item.text
        default:
            return nil
        }
    }

    /// The messages up to and including `id`, each under the name of its author.
    static func transcript(_ items: [ChatItem], through id: UUID?, agent: String) -> String {
        let end = items.firstIndex { $0.id == id }.map { $0 + 1 } ?? items.count
        return items[..<end].compactMap { item in
            text(of: item).map { "**\(item.kind == .user ? "User" : agent):**\n\n\($0)" }
        }.joined(separator: "\n\n---\n\n")
    }

    /// The first message of a fork: the conversation so far, and room to go on.
    static func forkPrompt(transcript: String) -> String {
        """
        This conversation continues an earlier one. Here is what was said so far:

        \(transcript)

        ---

        """
    }
}
