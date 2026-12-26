import Foundation

enum VersionFetchError: LocalizedError {
    case invalidURL(String)
    case missingParameter(String)
    case invalidResponse(Int)
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let url):
            return "Invalid URL: \(url)"
        case .missingParameter(let label):
            return "Missing parameter: \(label)"
        case .invalidResponse(let code):
            return "HTTP error \(code)"
        case .parseError(let detail):
            return "Parse error: \(detail)"
        }
    }
}

final class VersionFetcher: @unchecked Sendable {
    static let shared = VersionFetcher()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    func fetchLatestVersion(for tool: ToolItem) async throws -> String {
        let param = tool.sourceParam.trimmingCharacters(in: .whitespacesAndNewlines)

        switch tool.sourceKind {
        case .nodeLTS:
            return try await fetchNodeVersion(ltsOnly: true)
        case .nodeCurrent:
            return try await fetchNodeVersion(ltsOnly: false)
        case .npmRegistry:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("npm package name") }
            let encoded = param.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? param
            let json = try await fetchJSON(urlString: "https://registry.npmjs.org/\(encoded)/latest")
            guard let version = extractKeyPath("version", from: json) else {
                throw VersionFetchError.parseError("Missing 'version' in npm registry response")
            }
            return SemVer.normalize(version)
        case .pypi:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("PyPI package name") }
            let encoded = param.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? param
            let json = try await fetchJSON(urlString: "https://pypi.org/pypi/\(encoded)/json")
            guard let version = extractKeyPath("info.version", from: json) else {
                throw VersionFetchError.parseError("Missing 'info.version' in PyPI response")
            }
            return SemVer.normalize(version)
        case .pythonOfficial:
            let json = try await fetchJSON(urlString: "https://endoflife.date/api/python.json")
            guard let version = extractKeyPath("0.latest", from: json) else {
                throw VersionFetchError.parseError("Missing '0.latest' in endoflife.date Python API")
            }
            return SemVer.normalize(version)
        case .homebrewFormula:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("Homebrew formula name") }
            let encoded = param.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? param
            let json = try await fetchJSON(urlString: "https://formulae.brew.sh/api/formula/\(encoded).json")
            guard let version = extractKeyPath("versions.stable", from: json) else {
                throw VersionFetchError.parseError("Missing 'versions.stable' in Homebrew formula response")
            }
            return SemVer.normalize(version)
        case .homebrewCask:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("Homebrew cask token") }
            let encoded = param.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? param
            let json = try await fetchJSON(urlString: "https://formulae.brew.sh/api/cask/\(encoded).json")
            guard let version = extractKeyPath("version", from: json) else {
                throw VersionFetchError.parseError("Missing 'version' in Homebrew cask response")
            }
            // Cask versions can include ",build" metadata; take first part before comma
            let cleaned = version.split(separator: ",").first.map(String.init) ?? version
            return SemVer.normalize(cleaned)
        case .githubRelease:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("GitHub repo (owner/repo)") }
            return try await fetchGitHubLatest(repo: param)
        case .jsonKeyPath:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("JSON URL") }
            let json = try await fetchJSON(urlString: param)
            let keyPath = tool.sourceSecondaryParam.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !keyPath.isEmpty else {
                throw VersionFetchError.missingParameter("JSON key path (e.g. tag_name or 0.version)")
            }
            guard let raw = extractKeyPath(keyPath, from: json) else {
                throw VersionFetchError.parseError("Key path '\(keyPath)' not found")
            }
            return SemVer.extractVersion(from: raw) ?? SemVer.normalize(raw)
        case .shellCommand:
            guard !param.isEmpty else { throw VersionFetchError.missingParameter("Shell command") }
            let res = await ShellExecutor.shared.run(param, timeout: 15)
            guard res.exitCode == 0 else {
                throw VersionFetchError.parseError(res.combinedOutput.isEmpty ? "Command failed (\(res.exitCode))" : res.combinedOutput)
            }
            if let extracted = SemVer.extractVersion(from: res.stdout, customPattern: tool.sourceSecondaryParam) {
                return extracted
            }
            throw VersionFetchError.parseError("Could not extract version from command output")
        }
    }

    private func fetchNodeVersion(ltsOnly: Bool) async throws -> String {
        let json = try await fetchJSON(urlString: "https://nodejs.org/dist/index.json")
        guard let list = json as? [[String: Any]] else {
            throw VersionFetchError.parseError("Unexpected Node.js index format")
        }
        for entry in list {
            guard let version = entry["version"] as? String else { continue }
            if ltsOnly {
                if let ltsName = entry["lts"] as? String, !ltsName.isEmpty {
                    return SemVer.normalize(version)
                }
            } else {
                return SemVer.normalize(version)
            }
        }
        throw VersionFetchError.parseError("No matching Node.js release found")
    }

    private func fetchGitHubLatest(repo: String) async throws -> String {
        let trimmedRepo = repo.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let releaseURL = "https://api.github.com/repos/\(trimmedRepo)/releases/latest"
        do {
            let json = try await fetchJSON(urlString: releaseURL)
            if let tag = extractKeyPath("tag_name", from: json),
               let parsed = SemVer.extractVersion(from: tag) ?? Optional(SemVer.normalize(tag)) {
                return parsed
            }
        } catch {
            // Fallback to /tags if repository does not publish GitHub Releases
            let tagsURL = "https://api.github.com/repos/\(trimmedRepo)/tags"
            let json = try await fetchJSON(urlString: tagsURL)
            if let tag = extractKeyPath("0.name", from: json),
               let parsed = SemVer.extractVersion(from: tag) ?? Optional(SemVer.normalize(tag)) {
                return parsed
            }
            throw error
        }
        throw VersionFetchError.parseError("Could not find tag_name for \(trimmedRepo)")
    }

    private func fetchJSON(urlString: String) async throws -> Any {
        guard let url = URL(string: urlString) else {
            throw VersionFetchError.invalidURL(urlString)
        }
        var request = URLRequest(url: url)
        request.setValue("VersionRadar/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw VersionFetchError.invalidResponse(http.statusCode)
        }
        return try JSONSerialization.jsonObject(with: data, options: [])
    }

    private func extractKeyPath(_ keyPath: String, from object: Any) -> String? {
        let keys = keyPath.split(separator: ".").map(String.init)
        var current: Any = object

        for key in keys {
            if let dict = current as? [String: Any], let next = dict[key] {
                current = next
            } else if let arr = current as? [Any], let index = Int(key), index >= 0, index < arr.count {
                current = arr[index]
            } else {
                return nil
            }
        }

        if let str = current as? String { return str }
        if let num = current as? NSNumber { return num.stringValue }
        return nil
    }
}
