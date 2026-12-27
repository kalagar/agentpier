import Darwin
import Foundation

/// A command that a shell runs, in front or in the background.
struct ShellJob: Equatable {
    let name: String
    let inFront: Bool

    static func all(of shell: pid_t) -> [ShellJob] {
        guard let own = processes(KERN_PROC_PID, shell).first?.kp_eproc else { return [] }
        // A prompt's own helpers stay in the shell's group or leave the shell.
        let children = processes(KERN_PROC_TTY, own.e_tdev).filter {
            $0.kp_eproc.e_ppid == shell && $0.kp_eproc.e_pgid != shell && Int32($0.kp_proc.p_stat) != SZOMB
        }
        return Dictionary(grouping: children, by: \.kp_eproc.e_pgid).sorted { $0.key < $1.key }.map { group, members in
            // The first program of a pipe may have ended already.
            let process = members.first { $0.kp_proc.p_pid == group } ?? members[0]
            var comm = process.kp_proc.p_comm
            let short = withUnsafeBytes(of: &comm) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            return ShellJob(name: name(of: arguments(of: process.kp_proc.p_pid)) ?? short, inFront: group == own.e_tpgid)
        }.sorted { $0.inFront && !$1.inFront }
    }

    /// What the user would call the program: `npm`, although Node runs it. Only
    /// ever a name, because arguments may hold anything.
    static func name(of arguments: [String]) -> String? {
        func last(_ path: String) -> String { (path as NSString).lastPathComponent }
        guard let first = arguments.first, !first.isEmpty else { return nil }
        // Programs may replace their arguments by a title, such as "npm run dev".
        var name = last(first.hasPrefix("/") ? first : String(first.split(separator: " ").first ?? ""))
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "-:"))
        if arguments.count > 1, !arguments[1].isEmpty, !arguments[1].hasPrefix("-") {
            let script = last(arguments[1])
            let shell = ["sh", "bash", "zsh", "dash"].contains(name)
            let interpreter = ["node", "ruby", "perl"].contains(name) || name.lowercased().hasPrefix("python")
            if shell || interpreter && !script.contains(".") { name = script }
        }
        return name.isEmpty ? nil : name
    }

    private static func processes(_ kind: Int32, _ value: Int32) -> [kinfo_proc] {
        var query = [CTL_KERN, KERN_PROC, kind, value], size = 0
        let stride = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&query, 4, nil, &size, nil, 0) == 0 else { return [] }
        var list = [kinfo_proc](repeating: kinfo_proc(), count: size / stride + 8) // Some may start meanwhile.
        size = list.count * stride
        guard sysctl(&query, 4, &list, &size, nil, 0) == 0 else { return [] }
        return Array(list.prefix(size / stride))
    }

    /// Empty for a process of another user, such as `sudo`.
    private static func arguments(of pid: pid_t) -> [String] {
        var query = [CTL_KERN, KERN_PROCARGS2, pid], size = 0
        guard sysctl(&query, 3, nil, &size, nil, 0) == 0, size > 4 else { return [] }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctl(&query, 3, &bytes, &size, nil, 0) == 0, size > 4 else { return [] }
        // The number of arguments, the program's path, zeros, then the arguments.
        let count = bytes.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
        let rest = bytes[4..<size].drop { $0 != 0 }.drop { $0 == 0 }
        return rest.split(separator: 0, maxSplits: Int(max(count, 0)), omittingEmptySubsequences: false)
            .prefix(Int(max(count, 0))).map { String(decoding: $0, as: UTF8.self) }
    }
}
