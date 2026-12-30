import Foundation

/// Fetches GitHub release changelogs on demand for inline preview in the Dashboard.
final class ReleaseNotesService: @unchecked Sendable {
    static let shared = ReleaseNotesService()

    private let session: URLSession
    private let lock = NSLock()
    private var cache: [String: ReleaseNotesEntry] = [:]

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    /// Resolves a GitHub `owner/repo` pair for a tool if available.
    func githubRepo(for tool: ToolItem) -> String? {
        if tool.sourceKind == .githubRelease {
            let trimmed = tool.sourceParam.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            if trimmed.contains("/") { return trimmed }
        }

        // Extract owner/repo from releaseNotesURL (e.g. https://github.com/npm/cli/releases)
        if let url = URL(string: tool.releaseNotesURL),
           let host = url.host?.lowercased(),
           host == "github.com" || host == "www.github.com" {
            let parts = url.pathComponents.filter { $0 != "/" }
            if parts.count >= 2 {
                return "\(parts[0])/\(parts[1])"
            }
        }

        // Well-known runtimes whose releaseNotesURL points to their own site
        let lower = tool.name.lowercased()
        if lower.contains("node.js") { return "nodejs/node" }
        if lower == "python" { return "python/cpython" }
        if lower == "rust (rustc)" || lower == "rust" { return "rust-lang/rust" }
        if lower == "go" { return "golang/go" }
        return nil
    }

    func fetchLatestNotes(for tool: ToolItem, targetVersion: String? = nil) async -> Result<ReleaseNotesEntry, Error> {
        guard let repo = githubRepo(for: tool) else {
            return .failure(ReleaseNotesError.noGitHubRepo)
        }

        let cleanTarget = targetVersion.map(SemVer.normalize)
        let cacheKey = cleanTarget.map { "\(repo)@\($0)" } ?? repo

        if let cached = lock.withLock({ cache[cacheKey] }) {
            return .success(cached)
        }

        // Prefer the exact release matching targetVersion (avoids monorepo sub-package tags like npm/cli's libnpmpack)
        if let cleanTarget, !cleanTarget.isEmpty {
            for tagCandidate in ["v\(cleanTarget)", cleanTarget] {
                let encoded = tagCandidate.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? tagCandidate
                let tagURL = "https://api.github.com/repos/\(repo)/releases/tags/\(encoded)"
                if let entry = await fetchReleaseObject(urlString: tagURL, repo: repo) {
                    lock.withLock { cache[cacheKey] = entry }
                    return .success(entry)
                }
            }
        }

        let latestURL = "https://api.github.com/repos/\(repo)/releases/latest"
        if let entry = await fetchReleaseObject(urlString: latestURL, repo: repo) {
            lock.withLock { cache[cacheKey] = entry }
            return .success(entry)
        }

        // Fallback: list most recent release (some repos mark releases without /latest)
        let listURL = "https://api.github.com/repos/\(repo)/releases?per_page=1"
        if let entry = await fetchFirstReleaseFromList(urlString: listURL, repo: repo) {
            lock.withLock { cache[cacheKey] = entry }
            return .success(entry)
        }

        return .failure(ReleaseNotesError.unavailable)
    }

    private func fetchReleaseObject(urlString: String, repo: String) async -> ReleaseNotesEntry? {
        guard let json = await getJSON(urlString: urlString) as? [String: Any] else { return nil }
        return parseRelease(json, repo: repo)
    }

    private func fetchFirstReleaseFromList(urlString: String, repo: String) async -> ReleaseNotesEntry? {
        guard let list = await getJSON(urlString: urlString) as? [[String: Any]],
              let first = list.first else { return nil }
        return parseRelease(first, repo: repo)
    }

    private func parseRelease(_ dict: [String: Any], repo: String) -> ReleaseNotesEntry? {
        guard let tag = dict["tag_name"] as? String else { return nil }
        let rawName = (dict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (rawName?.isEmpty == false) ? rawName! : tag
        let htmlURL = (dict["html_url"] as? String) ?? "https://github.com/\(repo)/releases"

        let rawBody = (dict["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let body = rawBody.isEmpty ? "No changelog body was provided for this release." : cleanMarkdown(rawBody)

        var publishedAt: Date? = nil
        if let dateStr = dict["published_at"] as? String {
            let iso = ISO8601DateFormatter()
            publishedAt = iso.date(from: dateStr)
        }

        return ReleaseNotesEntry(
            title: title,
            tagName: tag,
            publishedAt: publishedAt,
            body: body,
            htmlURL: htmlURL
        )
    }

    private func cleanMarkdown(_ text: String) -> String {
        // Normalize CRLF and cap very long changelogs so the preview stays fast & readable
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        if normalized.count <= 2600 { return normalized }
        let prefix = normalized.prefix(2600)
        return "\(prefix)\n\n… (open on GitHub for full changelog)"
    }

    private func getJSON(urlString: String) async -> Any? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("VersionRadar/1.1 (macOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return try JSONSerialization.jsonObject(with: data)
        } catch {
            return nil
        }
    }
}

enum ReleaseNotesError: LocalizedError {
    case noGitHubRepo
    case unavailable

    var errorDescription: String? {
        switch self {
        case .noGitHubRepo:
            return "No GitHub repository linked for inline release notes."
        case .unavailable:
            return "Release notes unavailable from GitHub Releases (try opening the website link)."
        }
    }
}
