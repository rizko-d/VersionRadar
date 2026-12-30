import Foundation

enum SemVer {
    /// Extracts a version string from arbitrary CLI output or tag strings.
    static func extractVersion(from text: String, customPattern: String = "") -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let pattern = customPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        if !pattern.isEmpty, let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            if let match = regex.firstMatch(in: trimmed, range: range) {
                let captureIndex = match.numberOfRanges > 1 ? 1 : 0
                if let swiftRange = Range(match.range(at: captureIndex), in: trimmed) {
                    return normalize(String(trimmed[swiftRange]))
                }
            }
            return nil
        }

        // Default: match semantic-style version numbers (e.g. 22.12.0, 3.13.1, 2.47.1, 1.23)
        let defaultPattern = #"(?:v|V)?(\d+\.\d+(?:\.\d+)?(?:-[0-9A-Za-z.-]+)?)"#
        guard let regex = try? NSRegularExpression(pattern: defaultPattern) else { return nil }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard let match = regex.firstMatch(in: trimmed, range: range),
              let swiftRange = Range(match.range(at: 1), in: trimmed) else {
            return nil
        }
        return normalize(String(trimmed[swiftRange]))
    }

    static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        if let plusIdx = s.firstIndex(of: "+") {
            s = String(s[..<plusIdx])
        }
        return s
    }

    /// Compares two version strings. Returns `.orderedAscending` if `lhs < rhs` (i.e. update available).
    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let a = parse(lhs)
        let b = parse(rhs)

        let maxCount = max(a.core.count, b.core.count)
        for i in 0..<maxCount {
            let av = i < a.core.count ? a.core[i] : 0
            let bv = i < b.core.count ? b.core[i] : 0
            if av < bv { return .orderedAscending }
            if av > bv { return .orderedDescending }
        }

        // Core versions are equal; compare pre-release identifiers (stable > prerelease)
        switch (a.prerelease, b.prerelease) {
        case (nil, nil):
            return .orderedSame
        case (nil, .some):
            return .orderedDescending
        case (.some, nil):
            return .orderedAscending
        case (.some(let ap), .some(let bp)):
            return ap.compare(bp, options: [.numeric, .caseInsensitive])
        }
    }

    private struct ParsedVersion {
        let core: [Int]
        let prerelease: String?
    }

    private static func parse(_ raw: String) -> ParsedVersion {
        let cleaned = normalize(raw)
        let parts = cleaned.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreString = String(parts.first ?? "")
        let prerelease = parts.count > 1 ? String(parts[1]) : nil

        let core = coreString
            .split(separator: ".")
            .map { segment -> Int in
                let digits = segment.prefix { $0.isNumber }
                return Int(digits) ?? 0
            }

        return ParsedVersion(core: core.isEmpty ? [0] : core, prerelease: prerelease)
    }

    static func isMajorUpgrade(from installed: String, to latest: String) -> Bool {
        let a = parse(installed)
        let b = parse(latest)
        guard let aMajor = a.core.first, let bMajor = b.core.first else { return false }
        return bMajor > aMajor
    }
}
