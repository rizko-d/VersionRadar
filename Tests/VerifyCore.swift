import Foundation

@main
struct VerifyCore {
    static func main() async {
        var failures = 0

        func assert(_ condition: Bool, _ message: String) {
            if !condition {
                fputs("FAIL: \(message)\n", stderr)
                failures += 1
            } else {
                print("PASS: \(message)")
            }
        }

        // 1. SemVer extraction
        assert(SemVer.extractVersion(from: "v22.12.0\n") == "22.12.0", "Extract Node version")
        assert(SemVer.extractVersion(from: "10.9.2\n") == "10.9.2", "Extract npm version")
        assert(SemVer.extractVersion(from: "Python 3.13.1\n") == "3.13.1", "Extract Python version")
        assert(SemVer.extractVersion(from: "git version 2.47.1 (Apple Git-150)") == "2.47.1", "Extract Git version")
        assert(SemVer.extractVersion(from: "go version go1.23.4 darwin/arm64") == "1.23.4", "Extract Go version")
        assert(SemVer.extractVersion(from: "Homebrew 4.4.15") == "4.4.15", "Extract Homebrew version")

        // 2. SemVer comparison
        assert(SemVer.compare("2.9.0", "2.10.0") == .orderedAscending, "2.9.0 < 2.10.0")
        assert(SemVer.compare("3.13", "3.13.0") == .orderedSame, "3.13 == 3.13.0")
        assert(SemVer.compare("1.0.0-alpha", "1.0.0") == .orderedAscending, "prerelease < stable")
        assert(SemVer.compare("22.12.0", "22.11.0") == .orderedDescending, "22.12.0 > 22.11.0")

        // 3. Live local & online checks for default tools
        for tool in PresetCatalog.defaultTools {
            let localRes = await ShellExecutor.shared.run(
                tool.localCommand,
                timeout: 10,
                extraEnv: ["HOMEBREW_NO_AUTO_UPDATE": "1"]
            )
            let info = await ShellExecutor.shared.resolveExecutableInfo(forLocalCommand: tool.localCommand)
            let installed = localRes.exitCode == 0 ? SemVer.extractVersion(from: localRes.combinedOutput, customPattern: tool.localVersionRegex) : nil

            var latestStr = "ERROR"
            do {
                latestStr = try await VersionFetcher.shared.fetchLatestVersion(for: tool)
            } catch {
                latestStr = "ERR(\(error.localizedDescription))"
                failures += 1
            }

            let updateCmd = PresetCatalog.resolveSmartUpdateCommand(for: tool, installHint: info.hint, binaryPath: info.path)
            print("TOOL [\(tool.name)]: installed=\(installed ?? "nil") | latest=\(latestStr) | path=\(info.path ?? "nil") | hint=\(info.hint ?? "nil") | updateCmd=\(updateCmd)")
            assert(installed != nil, "\(tool.name) detected locally")
            assert(!latestStr.hasPrefix("ERR("), "\(tool.name) fetched latest version")
        }

        if failures > 0 {
            fputs("Total failures: \(failures)\n", stderr)
            exit(1)
        }
        print("All verification checks passed!")
    }
}
