import Foundation

/// Privacy-first local security scanner backed by OSV.dev and endoflife.date.
/// Only sends public package names and version numbers — never local paths or user data.
final class SecurityScanner: @unchecked Sendable {
    static let shared = SecurityScanner()

    private let session: URLSession
    private let lock = NSLock()
    private var eolCache: [String: [[String: Any]]] = [:]

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    func scan(tool: ToolItem, installedVersion: String?) async -> SecurityScanResult {
        guard let rawVersion = installedVersion, !rawVersion.isEmpty else {
            return SecurityScanResult()
        }
        let version = SemVer.normalize(rawVersion)

        async let osvTask = queryOSV(tool: tool, version: version)
        async let eolTask = checkEOL(tool: tool, version: version)

        let (advisories, totalCount) = await osvTask
        let (isEOL, eolDate) = await eolTask

        return SecurityScanResult(
            advisories: advisories,
            totalAdvisoryCount: totalCount,
            isEOL: isEOL,
            eolDate: eolDate,
            scanned: true
        )
    }

    // MARK: - OSV.dev

    private struct OSVTarget {
        let ecosystem: String
        let packageName: String
    }

    private func osvTarget(for tool: ToolItem) -> OSVTarget? {
        let param = tool.sourceParam.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = tool.name.lowercased()

        switch tool.sourceKind {
        case .npmRegistry:
            guard !param.isEmpty else { return nil }
            return OSVTarget(ecosystem: "npm", packageName: param)
        case .pypi:
            guard !param.isEmpty else { return nil }
            return OSVTarget(ecosystem: "PyPI", packageName: param)
        default:
            if lower == "go" || (tool.sourceKind == .homebrewFormula && param.lowercased() == "go") {
                return OSVTarget(ecosystem: "Go", packageName: "stdlib")
            }
            return nil
        }
    }

    private func queryOSV(tool: ToolItem, version: String) async -> ([SecurityAdvisory], Int) {
        guard let target = osvTarget(for: tool),
              let url = URL(string: "https://api.osv.dev/v1/query") else {
            return ([], 0)
        }

        let body: [String: Any] = [
            "version": version,
            "package": [
                "name": target.packageName,
                "ecosystem": target.ecosystem
            ]
        ]

        guard let bodyData = try? JSONSerialization.data(withJSONObject: body) else {
            return ([], 0)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("VersionRadar/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        request.httpBody = bodyData

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let vulns = json["vulns"] as? [[String: Any]] else {
                return ([], 0)
            }

            let parsed = vulns.compactMap { parseOSVVuln($0) }
                .sorted { a, b in
                    if a.severity != b.severity { return a.severity > b.severity }
                    return a.id > b.id
                }

            // Deduplicate by preferred ID (e.g. multiple OSV records referencing the same CVE)
            var seen = Set<String>()
            let unique = parsed.filter { seen.insert($0.id).inserted }
            return (Array(unique.prefix(15)), unique.count)
        } catch {
            return ([], 0)
        }
    }

    private func parseOSVVuln(_ dict: [String: Any]) -> SecurityAdvisory? {
        guard let osvID = dict["id"] as? String else { return nil }

        let aliases = dict["aliases"] as? [String] ?? []
        let preferredID = aliases.first(where: { $0.hasPrefix("CVE-") }) ?? osvID

        let rawSummary = (dict["summary"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawDetails = (dict["details"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary: String = {
            if let rawSummary, !rawSummary.isEmpty { return rawSummary }
            if let rawDetails, !rawDetails.isEmpty {
                let firstLine = rawDetails.split(whereSeparator: \.isNewline).first.map(String.init) ?? rawDetails
                return String(firstLine.prefix(140))
            }
            return "Security vulnerability affecting this version"
        }()

        let severity = extractSeverity(from: dict)
        let fixedVersion = extractFixedVersion(from: dict)
        let url = extractReferenceURL(from: dict, osvID: osvID)

        return SecurityAdvisory(
            id: preferredID,
            osvID: osvID,
            summary: summary,
            severity: severity,
            fixedVersion: fixedVersion,
            url: url
        )
    }

    private func extractSeverity(from dict: [String: Any]) -> AdvisorySeverity {
        if let dbSpec = dict["database_specific"] as? [String: Any],
           let sev = dbSpec["severity"] as? String {
            let parsed = AdvisorySeverity.from(raw: sev)
            if parsed != .unknown { return parsed }
        }
        if let ecoSpec = (dict["affected"] as? [[String: Any]])?.first?["database_specific"] as? [String: Any],
           let sev = ecoSpec["severity"] as? String {
            let parsed = AdvisorySeverity.from(raw: sev)
            if parsed != .unknown { return parsed }
        }
        return .unknown
    }

    private func extractFixedVersion(from dict: [String: Any]) -> String? {
        guard let affected = dict["affected"] as? [[String: Any]] else { return nil }
        var candidates: [String] = []
        for item in affected {
            guard let ranges = item["ranges"] as? [[String: Any]] else { continue }
            for range in ranges {
                guard let events = range["events"] as? [[String: Any]] else { continue }
                for event in events {
                    if let fixed = event["fixed"] as? String, !fixed.isEmpty {
                        candidates.append(SemVer.normalize(fixed))
                    }
                }
            }
        }
        // Return the highest fixed version mentioned across affected ranges
        return candidates.max { SemVer.compare($0, $1) == .orderedAscending }
    }

    private func extractReferenceURL(from dict: [String: Any], osvID: String) -> String {
        if let refs = dict["references"] as? [[String: Any]] {
            if let advisory = refs.first(where: { ($0["type"] as? String)?.uppercased() == "ADVISORY" }),
               let url = advisory["url"] as? String, !url.isEmpty {
                return url
            }
            if let web = refs.first(where: { ($0["type"] as? String)?.uppercased() == "WEB" }),
               let url = web["url"] as? String, !url.isEmpty {
                return url
            }
        }
        return "https://osv.dev/vulnerability/\(osvID)"
    }

    // MARK: - endoflife.date (EOL detection for runtimes)

    private struct EOLTarget {
        let product: String
        let majorOnly: Bool
    }

    private func eolTarget(for tool: ToolItem) -> EOLTarget? {
        let lower = tool.name.lowercased()
        let param = tool.sourceParam.lowercased()

        if tool.sourceKind == .nodeLTS || tool.sourceKind == .nodeCurrent || lower.contains("node.js") {
            return EOLTarget(product: "nodejs", majorOnly: true)
        }
        if tool.sourceKind == .pythonOfficial || lower == "python" {
            return EOLTarget(product: "python", majorOnly: false)
        }
        if lower == "go" || param == "go" {
            return EOLTarget(product: "go", majorOnly: false)
        }
        if lower == "ruby" || param == "ruby" {
            return EOLTarget(product: "ruby", majorOnly: false)
        }
        if lower == "php" || param == "php" {
            return EOLTarget(product: "php", majorOnly: false)
        }
        if lower.contains("java") || param == "openjdk" {
            return EOLTarget(product: "eclipse-temurin", majorOnly: true)
        }
        if lower == "bun" || param == "bun" {
            return EOLTarget(product: "bun", majorOnly: false)
        }
        return nil
    }

    private func checkEOL(tool: ToolItem, version: String) async -> (Bool, String?) {
        guard let target = eolTarget(for: tool) else { return (false, nil) }

        let cycles = await fetchEOLCycles(product: target.product)
        guard !cycles.isEmpty else { return (false, nil) }

        let parts = version.split(separator: ".").map(String.init)
        let cycleKey: String
        if target.majorOnly, let major = parts.first {
            cycleKey = major
        } else if parts.count >= 2 {
            cycleKey = "\(parts[0]).\(parts[1])"
        } else {
            return (false, nil)
        }

        guard let match = cycles.first(where: { ($0["cycle"] as? String) == cycleKey }) else {
            return (false, nil)
        }

        if let eolBool = match["eol"] as? Bool {
            return (eolBool, nil)
        }
        if let eolStr = match["eol"] as? String {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.locale = Locale(identifier: "en_US_POSIX")
            if let date = formatter.date(from: eolStr) {
                return (date < Date(), eolStr)
            }
        }
        return (false, nil)
    }

    private func fetchEOLCycles(product: String) async -> [[String: Any]] {
        if let cached = lock.withLock({ eolCache[product] }) {
            return cached
        }

        guard let url = URL(string: "https://endoflife.date/api/\(product).json") else {
            return []
        }

        var request = URLRequest(url: url)
        request.setValue("VersionRadar/1.0 (macOS)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let list = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return []
            }
            lock.withLock { eolCache[product] = list }
            return list
        } catch {
            return []
        }
    }
}
