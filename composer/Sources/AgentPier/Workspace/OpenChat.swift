import Foundation

/// The tool with which an agent asks for a new chat tab. Claude gets it as an
/// MCP server inside the app, Codex as a dynamic tool. Every call shows a card,
/// whatever the permission level.
enum OpenChat {
    static let server = "agentpier"
    static let tool = "open_chat"
    /// The `toolName` of its card.
    static let card = "agentpier.open_chat"
    static let declined = "The user declined. No new chat was opened."
    static let unavailable = "This chat cannot open new chats."
    static let opened = "The new chat is open and has the message."
    static let description = """
        Open a new chat tab in AgentPier and start a task there. Use it only when the user asks to start or \
        continue something in a new chat, session or tab, in any words or language. Never use it on your own.
        """
    static var schema: [String: Any] {
        ["type": "object", "required": ["message"], "properties": ["message": [
            "type": "string",
            "description": "The first message of the new chat. It does not see this conversation, so describe the task completely.",
        ]]]
    }

    static func message(_ arguments: Any?) -> String? {
        let text = ((arguments as? [String: Any])?["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return text?.isEmpty == false ? text : nil
    }

    static func request(id: String, message: String) -> ApprovalRequest {
        ApprovalRequest(id: id, toolName: card, input: ["message": message], suggestions: [],
                        title: "Open a new chat and send this message?",
                        reason: "Same account, folder, model and permissions as this chat.",
                        blocks: [ApprovalRequest.Block(text: message)])
    }
}
