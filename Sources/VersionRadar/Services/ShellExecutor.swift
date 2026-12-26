import Foundation

struct ShellResult: Sendable {
    let exitCode: Int32
    let stdout: String
    let stderr: String

    var combinedOutput: String {
        let out = stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let err = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.isEmpty { return err }
        if err.isEmpty { return out }
        return "\(out)\n\(err)"
    }
}

final class ShellExecutor: @unchecked Sendable {
    static let shared = ShellExecutor()

    private let lock = NSLock()
    private var cachedPATH: String?

    private init() {}

    /// Builds a comprehensive PATH that works even when launched as a GUI .app from Finder.
    func resolvedPATH() -> String {
        lock.lock()
        if let cached = cachedPATH {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var candidates: [String] = []

        // Prefer the user's actual login zsh PATH order so detected binaries match Terminal
        if let shellPATH = probeLoginShellPATH() {
            candidates.append(contentsOf: shellPATH.split(separator: ":").map(String.init))
        }

        candidates.append(contentsOf: [
            "/opt/homebrew/bin",
            "/opt/homebrew/sbin",
            "/usr/local/bin",
            "\(home)/.local/bin",
            "\(home)/.bun/bin",
            "\(home)/.deno/bin",
            "\(home)/.cargo/bin",
            "\(home)/go/bin",
            "\(home)/.volta/bin",
            "\(home)/.pyenv/shims",
            "\(home)/.rbenv/shims",
            "\(home)/.fnm/aliases/default/bin",
            "\(home)/.local/share/mise/shims"
        ])

        // Discover Homebrew python libexec & nvm versions
        let fm = FileManager.default
        if let brewOpt = try? fm.contentsOfDirectory(atPath: "/opt/homebrew/opt") {
            for item in brewOpt where item.hasPrefix("python@") {
                candidates.append("/opt/homebrew/opt/\(item)/libexec/bin")
            }
        }
        let nvmVersionsDir = "\(home)/.nvm/versions/node"
        if let nvmDirs = try? fm.contentsOfDirectory(atPath: nvmVersionsDir) {
            for dir in nvmDirs.sorted().reversed() {
                candidates.append("\(nvmVersionsDir)/\(dir)/bin")
            }
        }

        candidates.append(contentsOf: ["/usr/bin", "/bin", "/usr/sbin", "/sbin"])

        var seen = Set<String>()
        var unique: [String] = []
        for path in candidates where !path.isEmpty {
            if seen.insert(path).inserted {
                unique.append(path)
            }
        }
        let finalPATH = unique.joined(separator: ":")

        lock.lock()
        cachedPATH = finalPATH
        lock.unlock()
        return finalPATH
    }

    func refreshPATH() {
        lock.lock()
        cachedPATH = nil
        lock.unlock()
        _ = resolvedPATH()
    }

    private func probeLoginShellPATH() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-l", "-c", "printf '%s' \"$PATH\""]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        let semaphore = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in semaphore.signal() }

        do {
            try process.run()
            if semaphore.wait(timeout: .now() + 2.5) == .timedOut {
                process.terminate()
                return nil
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }

    func run(
        _ command: String,
        timeout: TimeInterval = 15,
        extraEnv: [String: String] = [:],
        onOutput: (@Sendable (String) -> Void)? = nil
    ) async -> ShellResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                process.arguments = ["-c", command]

                var env = ProcessInfo.processInfo.environment
                env["PATH"] = self.resolvedPATH()
                env["TERM"] = "dumb"
                env["NO_COLOR"] = "1"
                for (k, v) in extraEnv {
                    env[k] = v
                }
                process.environment = env

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                let outputQueue = DispatchQueue(label: "com.versionradar.app.shellOutput")
                var outData = Data()
                var errData = Data()

                stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                    let chunk = handle.availableData
                    guard !chunk.isEmpty else { return }
                    outputQueue.async {
                        outData.append(chunk)
                        if let onOutput, let str = String(data: chunk, encoding: .utf8) {
                            onOutput(str)
                        }
                    }
                }

                stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                    let chunk = handle.availableData
                    guard !chunk.isEmpty else { return }
                    outputQueue.async {
                        errData.append(chunk)
                        if let onOutput, let str = String(data: chunk, encoding: .utf8) {
                            onOutput(str)
                        }
                    }
                }

                let doneSemaphore = DispatchSemaphore(value: 0)
                process.terminationHandler = { _ in
                    doneSemaphore.signal()
                }

                do {
                    try process.run()
                    let waitResult = doneSemaphore.wait(timeout: .now() + timeout)
                    if waitResult == .timedOut {
                        process.terminate()
                        _ = doneSemaphore.wait(timeout: .now() + 1.0)
                    }

                    stdoutPipe.fileHandleForReading.readabilityHandler = nil
                    stderrPipe.fileHandleForReading.readabilityHandler = nil

                    let remainingOut = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    let remainingErr = stderrPipe.fileHandleForReading.readDataToEndOfFile()

                    outputQueue.sync {
                        outData.append(remainingOut)
                        errData.append(remainingErr)
                    }

                    let outStr = String(data: outData, encoding: .utf8) ?? ""
                    let errStr = String(data: errData, encoding: .utf8) ?? ""
                    let code: Int32 = waitResult == .timedOut ? -1 : process.terminationStatus

                    continuation.resume(returning: ShellResult(exitCode: code, stdout: outStr, stderr: errStr))
                } catch {
                    continuation.resume(returning: ShellResult(exitCode: -1, stdout: "", stderr: error.localizedDescription))
                }
            }
        }
    }

    func resolveExecutableInfo(forLocalCommand command: String) async -> (path: String?, hint: String?) {
        // Extract primary executable token (skipping env prefixes like VAR=1)
        let tokens = command.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard let bin = tokens.first(where: { !$0.contains("=") }) else {
            return (nil, nil)
        }

        // File-based checks (e.g. `cat .../package.json`, `ls .../Cellar/x`) – report the target path instead of /bin/cat.
        if bin == "cat" || bin == "ls",
           let target = tokens.first(where: { $0.hasPrefix("/") || $0.hasPrefix("'/") }) {
            let path = target.trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
            guard FileManager.default.fileExists(atPath: path) else { return (nil, nil) }
            let hint: String
            if path.contains("node_modules") {
                hint = "npm global"
            } else if path.contains("/Caskroom/") {
                hint = "Homebrew Cask"
            } else if path.contains("/Cellar/") {
                hint = "Homebrew"
            } else {
                hint = URL(fileURLWithPath: path).deletingLastPathComponent().path
            }
            return (path, hint)
        }

        let res = await run("command -v \(shellQuoted(bin)) 2>/dev/null")
        let rawPath = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawPath.isEmpty else { return (nil, nil) }

        let resolved = URL(fileURLWithPath: rawPath).resolvingSymlinksInPath().path
        let hint = detectInstallSource(path: rawPath, resolvedPath: resolved)
        return (rawPath, hint)
    }

    func detectInstallSource(path: String, resolvedPath: String) -> String {
        let combined = "\(path) \(resolvedPath)"
        if combined.contains("/opt/homebrew/") || combined.contains("/usr/local/Cellar/") {
            return "Homebrew"
        }
        if combined.contains("/.nvm/") { return "nvm" }
        if combined.contains("/.fnm/") { return "fnm" }
        if combined.contains("/.volta/") { return "Volta" }
        if combined.contains("/.pyenv/") { return "pyenv" }
        if combined.contains("/.rbenv/") { return "rbenv" }
        if combined.contains("/.cargo/") { return "Cargo / Rustup" }
        if combined.contains("/.bun/") { return "Bun" }
        if combined.contains("/.deno/") { return "Deno" }
        if combined.contains("mise") { return "mise" }
        if combined.contains("/.local/bin/") { return "~/.local/bin" }
        if combined.hasPrefix("/usr/bin/") { return "macOS System" }
        return URL(fileURLWithPath: path).deletingLastPathComponent().path
    }

    func shellQuoted(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
