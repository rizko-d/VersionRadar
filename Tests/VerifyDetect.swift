import Foundation

@main
struct VerifyDetect {
    static func main() async {
        let start = Date()
        let found = await ToolDetector.shared.detect(existing: PresetCatalog.defaultTools)
        let elapsed = Date().timeIntervalSince(start)

        for group in DetectGroup.allCases {
            let items = found.filter { $0.group == group }
            print("== \(group.title) (\(items.count))")
            for item in items.prefix(40) {
                print("  - \(item.tool.name) | v\(item.version ?? "?") | \(item.location ?? "")")
            }
        }
        print(String(format: "Scan took %.1fs, total %d", elapsed, found.count))

        // Verify a detected brew/npm item resolves installed version via its localCommand
        for item in found where item.group != .popular {
            let res = await ShellExecutor.shared.run(item.tool.localCommand, timeout: 5)
            let parsed = SemVer.extractVersion(from: res.combinedOutput, customPattern: item.tool.localVersionRegex)
            let info = await ShellExecutor.shared.resolveExecutableInfo(forLocalCommand: item.tool.localCommand)
            print("CHECK \(item.tool.name): local=\(parsed ?? "nil") expected=\(item.version ?? "nil") hint=\(info.hint ?? "nil")")
            if parsed != item.version { print("  MISMATCH") }
        }
    }
}
