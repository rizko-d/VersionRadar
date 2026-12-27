import Foundation

enum AdvisorySeverity: String, Codable, Comparable, Hashable, Sendable {
    case critical
    case high
    case medium
    case low
    case unknown

    var rank: Int {
        switch self {
        case .critical: return 4
        case .high: return 3
        case .medium: return 2
        case .low: return 1
        case .unknown: return 0
        }
    }

    var label: String {
        switch self {
        case .critical: return "Critical"
        case .high: return "High"
        case .medium: return "Medium"
        case .low: return "Low"
        case .unknown: return "Advisory"
        }
    }

    static func < (lhs: AdvisorySeverity, rhs: AdvisorySeverity) -> Bool {
        lhs.rank < rhs.rank
    }

    static func from(raw: String) -> AdvisorySeverity {
        switch raw.uppercased() {
        case "CRITICAL": return .critical
        case "HIGH": return .high
        case "MODERATE", "MEDIUM": return .medium
        case "LOW": return .low
        default: return .unknown
        }
    }
}

struct SecurityAdvisory: Identifiable, Equatable, Hashable, Sendable {
    /// Preferred CVE identifier (e.g. CVE-2025-12345), falling back to GHSA/GO/OSV ID.
    let id: String
    let osvID: String
    let summary: String
    let severity: AdvisorySeverity
    let fixedVersion: String?
    let url: String
}

struct SecurityScanResult: Equatable, Sendable {
    var advisories: [SecurityAdvisory] = []
    var totalAdvisoryCount: Int = 0
    var isEOL: Bool = false
    var eolDate: String? = nil
    var scanned: Bool = false
}
