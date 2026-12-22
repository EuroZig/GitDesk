import Foundation

/// The environment of the person's login shell, which git runs with as it does in a terminal
/// (docs/adr/0310-git-runs-with-the-environment-a-terminal-has.md), as GitHub Desktop asks for it
/// (`shellNeedsPatching` and `updateEnvironmentForProcess` of `app/src/lib/shell.ts`).
enum LoginShell {
    /// Hands `read` on the main thread `environment(over:)` of the app's environment, which is
    /// read on another thread: a slow profile holds up the app's first window five seconds at
    /// most, and its main thread not at all.
    static func read(_ read: @escaping @MainActor @Sendable ([String: String]) -> Void) {
        let environment = ProcessInfo.processInfo.environment
        DispatchQueue.global(qos: .userInitiated).async {
            let gits = Self.environment(over: environment)
            DispatchQueue.main.async { read(gits) }
        }
    }

    /// `environment`, the app's, where the app was started from a terminal, which gave it a `PWD`.
    /// Started from the Finder or the Dock, without one: the variables the login shell, `SHELL`
    /// else `/bin/bash`, prints when run as `-ilc`, over the app's, each that is not empty; the
    /// app's alone where the shell fails or doesn't end in five seconds.
    private static func environment(over environment: [String: String]) -> [String: String] {
        guard environment["PWD"]?.isEmpty ?? true,
            let printed = printed(by: environment["SHELL"] ?? "/bin/bash")
        else { return environment }
        return environment.merging(printed) { _, shells in shells }
    }

    /// What the shell runs: awk, by its absolute path, which every shell starts alike, prints each
    /// variable between two NULs, so that a value may hold a line break and what the profile
    /// prints before is left out.
    private static let command =
        "/usr/bin/awk 'BEGIN{for(k in ENVIRON) printf(\"%c%s=%s%c\", 0, k, ENVIRON[k], 0)}'"

    /// The variables the shell at the path `shell` prints, or nil where it fails or doesn't end in
    /// five seconds, and is killed: an interactive shell ignores SIGTERM. Its output goes to a file,
    /// which no wait for its end can fill.
    private static func printed(by shell: String) -> [String: String]? {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        guard FileManager.default.createFile(atPath: output.path, contents: nil),
            let handle = try? FileHandle(forWritingTo: output)
        else { return nil }
        defer {
            try? handle.close()
            try? FileManager.default.removeItem(at: output)
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-ilc", command]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = handle
        process.standardError = FileHandle.nullDevice
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        guard (try? process.run()) != nil else { return nil }
        guard ended.wait(timeout: .now() + 5) == .success else {
            kill(process.processIdentifier, SIGKILL)
            return nil
        }
        guard process.terminationStatus == 0, let data = try? Data(contentsOf: output) else { return nil }
        return variables(data)
    }

    /// The variables of `data`, each `<name>=<value>` between two NULs: the pieces between NULs at
    /// odd places, after what came before the first NUL.
    private static func variables(_ data: Data) -> [String: String] {
        let pieces = data.split(separator: 0, omittingEmptySubsequences: false)
        var variables: [String: String] = [:]
        for index in stride(from: 1, to: pieces.count - 1, by: 2) {
            guard let text = String(data: pieces[index], encoding: .utf8),
                let equals = text.firstIndex(of: "=")
            else { continue }
            let name = String(text[..<equals])
            let value = String(text[text.index(after: equals)...])
            if !name.isEmpty, !value.isEmpty { variables[name] = value }
        }
        return variables
    }
}
