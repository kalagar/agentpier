import Foundation
import Network

/// AgentPier's tools as an MCP server for one Copilot chat, the browser and the
/// chat beside it: HTTP on this computer only, and nothing without the chat's own token.
@MainActor
final class BrowserServer {
    typealias Use = (_ action: AgentBrowser.Action, _ tool: String, _ input: [String: Any], _ call: String?,
                     _ request: String) async -> AgentBrowser.Answer

    /// Copilot gave up on a request.
    var onCancel: ((String) -> Void)?
    private let token = UUID().uuidString
    private let use: Use
    private let sendToOther: (String) -> String?
    private let listener: NWListener
    private var connections: [NWConnection] = []

    init(sendToOther: @escaping (String) -> String? = { _ in SendToOther.unavailable }, use: @escaping Use) throws {
        self.use = use
        self.sendToOther = sendToOther
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated {
                guard let self else { return connection.cancel() }
                self.connections.append(connection)
                connection.start(queue: .main)
                self.read(connection, Data())
            }
        }
        listener.start(queue: .main)
    }

    /// For `mcpServers`, once it listens. Nil if it never does.
    func entry() async -> [String: Any]? {
        for _ in 0..<200 {
            if case .ready = listener.state, let port = listener.port?.rawValue {
                return ["type": "http", "name": OpenChat.server, "url": "http://127.0.0.1:\(port)/mcp",
                        "headers": [["name": "Authorization", "value": "Bearer \(token)"]]]
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return nil
    }

    func close() {
        listener.cancel()
        connections.forEach { $0.cancel() }
        connections = []
    }

    private func drop(_ connection: NWConnection) {
        connection.cancel()
        connections.removeAll { $0 === connection }
    }

    private func read(_ connection: NWConnection, _ buffer: Data) {
        if let end = buffer.range(of: Data("\r\n\r\n".utf8)) {
            let head = String(decoding: buffer[..<end.lowerBound], as: UTF8.self).components(separatedBy: "\r\n")
            var headers: [String: String] = [:]
            for line in head.dropFirst() {
                let parts = line.split(separator: ":", maxSplits: 1)
                if parts.count == 2 { headers[parts[0].lowercased()] = parts[1].trimmingCharacters(in: .whitespaces) }
            }
            guard headers["authorization"] == "Bearer \(token)" else { return send(connection, "401 Unauthorized") }
            guard head[0].hasPrefix("POST ") else { return send(connection, "405 Method Not Allowed") }
            guard let length = headers["content-length"].flatMap(Int.init), (0...1 << 20).contains(length) else {
                return drop(connection)
            }
            if buffer.endIndex - end.upperBound >= length {
                let body = buffer[end.upperBound..<end.upperBound + length]
                let rest = Data(buffer[(end.upperBound + length)...])
                guard let message = try? JSONSerialization.jsonObject(with: Data(body)) as? [String: Any] else {
                    return send(connection, "400 Bad Request")
                }
                Task {
                    let reply = await answer(message)
                    send(connection, reply == nil ? "202 Accepted" : "200 OK", reply, then: rest)
                }
                return
            }
        }
        guard buffer.count < 2 << 20 else { return drop(connection) }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) { [weak self] data, _, ended, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let data, !data.isEmpty { return self.read(connection, buffer + data) }
                if ended || error != nil { self.drop(connection) }
            }
        }
    }

    /// Without `rest`, the connection ends.
    private func send(_ connection: NWConnection, _ status: String, _ reply: [String: Any]? = nil, then rest: Data? = nil) {
        let body = reply.flatMap { try? JSONSerialization.data(withJSONObject: $0) } ?? Data()
        let head = "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(body.count)\r\n\r\n"
        connection.send(content: Data(head.utf8) + body, completion: .contentProcessed { [weak self] error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let rest, error == nil { self.read(connection, rest) } else { self.drop(connection) }
            }
        })
    }

    /// Nil for a notification, which has no reply.
    private func answer(_ message: [String: Any]) async -> [String: Any]? {
        let params = message["params"] as? [String: Any] ?? [:]
        let method = message["method"] as? String
        guard let id = message["id"] else {
            if method == "notifications/cancelled", let cancelled = params["requestId"] { onCancel?("\(cancelled)") }
            return nil
        }
        let result: [String: Any]
        switch method {
        case "initialize":
            result = ["protocolVersion": params["protocolVersion"] ?? "2025-06-18", "capabilities": ["tools": [String: Any]()],
                      "serverInfo": ["name": OpenChat.server, "version": "1.0"]]
        case "tools/list":
            result = ["tools": AgentBrowser.tools
                + [["name": SendToOther.tool, "description": SendToOther.description, "inputSchema": SendToOther.schema]]]
        case "tools/call":
            let name = params["name"] as? String ?? ""
            let input = params["arguments"] as? [String: Any] ?? [:]
            let call = (params["_meta"] as? [String: Any])?["com.github.copilot/toolCallId"] as? String
            if name == SendToOther.tool {
                let problem = if let message = OpenChat.message(input) { sendToOther(message) } else { "A message is needed." as String? }
                result = ["content": [["type": "text", "text": problem ?? SendToOther.sent]], "isError": problem != nil]
                break
            }
            let found = if let action = AgentBrowser.Action(tool: name, arguments: input) {
                await use(action, name, input, call, "\(id)")
            } else {
                AgentBrowser.unavailable
            }
            result = ["content": found.content, "isError": found.failed]
        case "ping":
            result = [:]
        default:
            return ["jsonrpc": "2.0", "id": id, "error": ["code": -32601, "message": "Unsupported request."]]
        }
        return ["jsonrpc": "2.0", "id": id, "result": result]
    }
}
