import SwiftUI

/// Explicit palette so colors stay readable regardless of system accent / theme tint.
enum Theme {
    static let update = Color(red: 1.00, green: 0.62, blue: 0.16)
    static let ok = Color(red: 0.22, green: 0.80, blue: 0.47)
    static let danger = Color(red: 0.96, green: 0.36, blue: 0.36)
    static let info = Color(red: 0.40, green: 0.55, blue: 1.00)
    static let onPill = Color(red: 0.16, green: 0.10, blue: 0.02)

    static let brandGradient = LinearGradient(
        colors: [Color(red: 0.38, green: 0.45, blue: 1.0), Color(red: 0.66, green: 0.38, blue: 0.98)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

enum RelativeTime {
    static func string(_ date: Date, now: Date = Date()) -> String {
        if now.timeIntervalSince(date) < 5 { return "just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

struct PillButtonStyle: ButtonStyle {
    var fill: Color
    var foreground: Color = Theme.onPill
    var fontSize: CGFloat = 11.5

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: fontSize, weight: .semibold))
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .foregroundStyle(foreground)
            .background(
                Capsule(style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.75 : 1))
            )
            .opacity(isEnabled ? 1 : 0.55)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct HoverIconButton: View {
    let systemName: String
    var help: String = ""
    var isBusy: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if isBusy {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: systemName)
                        .font(.system(size: 12, weight: .semibold))
                }
            }
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(isHovering ? 0.13 : 0.06))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { isHovering = $0 }
        .disabled(isBusy)
    }
}

struct ToolIconBadge: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(color.opacity(0.16))
            Image(systemName: symbol)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
    }
}

struct SourceChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .foregroundStyle(.secondary)
    }
}

struct FilterChip: View {
    let title: String
    let count: Int
    let isSelected: Bool
    var badgeColor: Color = .secondary
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(badgeColor.opacity(isSelected ? 0.25 : 0.15)))
                }
            }
            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(isSelected ? 0.11 : (isHovering ? 0.05 : 0)))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}

struct AppGlyph: View {
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Theme.brandGradient)
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.15), radius: 3, y: 1)
    }
}
