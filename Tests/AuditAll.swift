import Foundation

@main
struct AuditAll {
    static func main() async {
        let shouldRunUpdates = CommandLine.arguments.contains("--run-updates")
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("VersionRadar/tools.json")
        guard let data = try? Data(contentsOf: url),
              let tools = try? JSONDecoder().decode([ToolItem].self, from: data) else {
            fputs("Could not read tools.json\n", stderr)
            exit(1)
        }

        func check(_ tool: ToolItem) async -> (status: String, inst: String?, latest: String, path: String?, hint: String?, cmd: String) {
            let local = await ShellExecutor.shared.run(tool.localCommand, timeout: 10, extraEnv: ["HOMEBREW_NO_AUTO_UPDATE": "1"])
            let info = await ShellExecutor.shared.resolveExecutableInfo(forLocalCommand: tool.localCommand)
            let installed = local.exitCode == 0 ? SemVer.extractVersion(from: local.combinedOutput, customPattern: tool.localVersionRegex) : nil
            let latest: String
            do {
                latest = try await VersionFetcher.shared.fetchLatestVersion(for: tool)
            } catch {
                latest = "ERR(\(error.localizedDescription))"
            }
            let status: String
            if let inst = installed, !latest.hasPrefix("ERR(") {
                status = SemVer.compare(inst, latest) == .orderedAscending ? "UPDATE" : "OK"
            } else {
                status = "OTHER"
            }
            let cmd = PresetCatalog.resolveSmartUpdateCommand(
                for: tool,
                installHint: info.hint,
                binaryPath: info.path,
                installedVersion: installed,
                latestVersion: latest.hasPrefix("ERR(") ? nil : latest
            )
            return (status, installed, latest, info.path, info.hint, cmd)
        }

        for tool in tools where tool.isEnabled {
            let before = await check(tool)
            print("BEFORE [\(before.status)] \(tool.name) | inst=\(before.inst ?? "nil") -> latest=\(before.latest) | path=\(before.path ?? "nil") (\(before.hint ?? "nil")) | cmd=\(before.cmd)")

            if shouldRunUpdates && before.status == "UPDATE" && !before.cmd.isEmpty {
                print("  >>> RUNNING: \(before.cmd)")
                let res = await ShellExecutor.shared.run(before.cmd, timeout: 300)
                print("  >>> EXIT CODE: \(res.exitCode)")
                if res.exitCode != 0 {
                    print("  >>> ERROR OUTPUT:\n\(res.combinedOutput.suffix(600))")
                }
                ShellExecutor.shared.refreshPATH()
                let after = await check(tool)
                print("  AFTER  [\(after.status)] \(tool.name) | inst=\(after.inst ?? "nil") -> latest=\(after.latest) | path=\(after.path ?? "nil")")
            }
        }
    }
}
