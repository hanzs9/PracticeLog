import Foundation
import SwiftUI

enum AppFormatters {
    static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()

    static let day: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    static func duration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }

    static func compactDuration(_ seconds: Int) -> String {
        guard seconds > 0 else { return "0分钟" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        if hours > 0 {
            return "\(hours)小时 \(minutes)分钟"
        }
        return "\(max(minutes, 1))分钟"
    }

    static func fileSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func pieceDisplayName(_ name: String?) -> String {
        guard let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "自由练习"
        }
        return name
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let red: UInt64
        let green: UInt64
        let blue: UInt64

        switch cleaned.count {
        case 6:
            red = (int >> 16) & 0xff
            green = (int >> 8) & 0xff
            blue = int & 0xff
        default:
            red = 47
            green = 128
            blue = 237
        }

        self.init(
            .sRGB,
            red: Double(red) / 255,
            green: Double(green) / 255,
            blue: Double(blue) / 255,
            opacity: 1
        )
    }
}

enum AppTheme {
    static let surface = Color(hex: "#FAFCFD")
    static let surfaceLow = Color(hex: "#F2F5F7")
    static let card = Color(hex: "#FFFFFF")
    static let cardPressed = Color(hex: "#F1F6F4")
    static let primary = Color(hex: "#00854D")
    static let primaryDark = Color(hex: "#006E3F")
    static let primaryContainer = Color(hex: "#D7F3E4")
    static let secondary = Color(hex: "#657078")
    static let secondaryContainer = Color(hex: "#EEF5F2")
    static let tertiary = Color(hex: "#5C7F78")
    static let tertiaryContainer = Color(hex: "#EEF7F5")
    static let outline = Color(hex: "#D9E0E3")
    static let onSurface = Color(hex: "#111316")
    static let onSurfaceVariant = Color(hex: "#7A8288")
    static let error = Color(hex: "#BA1A1A")
    static let errorContainer = Color(hex: "#FFE3E0")

    static var sereneBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#FEFFFF"), Color(hex: "#F7FAFC"), Color(hex: "#FAFCFD")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [primaryContainer.opacity(0.22), .clear],
                center: .topTrailing,
                startRadius: 80,
                endRadius: 520
            )

            RadialGradient(
                colors: [Color(hex: "#DCEEFF").opacity(0.32), .clear],
                center: .bottomLeading,
                startRadius: 90,
                endRadius: 520
            )

            RadialGradient(
                colors: [Color.white.opacity(0.72), .clear],
                center: .center,
                startRadius: 80,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}

enum AppLayout {
    static let pageTopPadding: CGFloat = 18
}

struct GlassPanel<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(AppTheme.card.opacity(0.78), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.62), lineWidth: 1)
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(AppTheme.outline.opacity(0.36), lineWidth: 1)
                    }
            }
            .shadow(color: AppTheme.primary.opacity(0.07), radius: 20, x: 0, y: 12)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct AdaptiveMetrics {
    enum WidthClass {
        case compact
        case regularPro
        case max
    }

    let widthClass: WidthClass
    let horizontalPadding: CGFloat
    let headerHeight: CGFloat
    let timerFontSize: CGFloat
    let timerCardHeight: CGFloat
    let timerDiameter: CGFloat
    let statusChipHeight: CGFloat
    let summaryPillHeight: CGFloat
    let buttonHeight: CGFloat
    let quickActionHeight: CGFloat
    let sectionSpacing: CGFloat
    let bottomContentInset: CGFloat
    let hideRecentSummary: Bool
    let usesScrollableFallback: Bool

    init(size: CGSize, safeArea: EdgeInsets, dynamicTypeSize: DynamicTypeSize) {
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        let isAccessibility = dynamicTypeSize.isAccessibilitySize

        if width >= 424 {
            widthClass = .max
        } else if width >= 400 {
            widthClass = .regularPro
        } else {
            widthClass = .compact
        }

        let widthScale = Self.clamp(width / 430, min: 0.9, max: 1.0)
        let heightScale = Self.clamp(height / 932, min: 0.88, max: 1.0)
        let isTightHeight = height < 880 || isAccessibility

        horizontalPadding = switch widthClass {
        case .compact: 18
        case .regularPro: 20
        case .max: 22
        }

        headerHeight = isTightHeight ? 50 : 58
        timerFontSize = Self.clamp(54 * widthScale, min: 48, max: 56)
        timerDiameter = Self.clamp((isTightHeight ? 250 : 254) * heightScale, min: 228, max: 256)
        statusChipHeight = isTightHeight ? 36 : 38
        summaryPillHeight = isTightHeight ? 32 : 34
        timerCardHeight = Self.clamp((isTightHeight ? 360 : 370) * heightScale, min: 326, max: 372)
        buttonHeight = Self.clamp(62 * heightScale, min: 56, max: 64)
        quickActionHeight = Self.clamp(88 * heightScale, min: 78, max: 92)
        sectionSpacing = isTightHeight ? 14 : 18
        bottomContentInset = max(132, safeArea.bottom + 118)
        hideRecentSummary = height < 900 || isAccessibility
        usesScrollableFallback = height < 860 || isAccessibility
    }

    private static func clamp(_ value: CGFloat, min: CGFloat, max: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, min), max)
    }
}

struct GlassCard<Content: View>: View {
    let cornerRadius: CGFloat
    let content: Content

    init(cornerRadius: CGFloat = 28, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .background(AppTheme.card.opacity(0.76), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.white.opacity(0.62), lineWidth: 1)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(AppTheme.outline.opacity(0.34), lineWidth: 1)
                    }
            }
            .shadow(color: AppTheme.primary.opacity(0.07), radius: 20, x: 0, y: 12)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct GlassControl<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .background(.thinMaterial, in: Capsule())
            .background(AppTheme.card.opacity(0.66), in: Capsule())
            .overlay {
                Capsule().stroke(.white.opacity(0.62), lineWidth: 1)
                    .overlay {
                        Capsule().stroke(AppTheme.outline.opacity(0.34), lineWidth: 1)
                    }
            }
            .shadow(color: AppTheme.primary.opacity(0.06), radius: 16, x: 0, y: 9)
            .glassEffect(.regular, in: Capsule())
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(AppTheme.primary)
                .frame(width: 64, height: 64)
                .background(AppTheme.primaryContainer, in: Circle())

            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppTheme.onSurface)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppTheme.outline.opacity(0.75), lineWidth: 1)
        }
        .shadow(color: AppTheme.primary.opacity(0.05), radius: 18, x: 0, y: 10)
    }
}

struct PageHeader: View {
    let title: String
    let subtitle: String?
    let trailing: AnyView

    init(title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> some View = { EmptyView() }) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = AnyView(trailing())
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.onSurface)
                    .lineLimit(1)

                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.onSurfaceVariant)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }

            Spacer(minLength: 12)

            trailing
        }
    }
}

struct AppIconButton: View {
    let systemImage: String
    var tint: Color = AppTheme.primary
    var fill: Color = AppTheme.card
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(.thinMaterial, in: Circle())
                .background(fill.opacity(fill == AppTheme.primary ? 1 : 0.74), in: Circle())
                .overlay {
                    Circle().stroke(.white.opacity(0.64), lineWidth: 1)
                        .overlay {
                            Circle().stroke(AppTheme.outline.opacity(0.32), lineWidth: 1)
                        }
                }
                .shadow(color: AppTheme.primary.opacity(0.06), radius: 14, x: 0, y: 8)
                .glassEffect(.regular, in: Circle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct PressableButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.965
    var pressedOpacity: Double = 0.82

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .opacity(configuration.isPressed ? pressedOpacity : 1)
            .animation(.smooth(duration: 0.12), value: configuration.isPressed)
    }
}

struct AppChip: View {
    let title: String
    var systemImage: String?
    var isSelected = false

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
            }
            Text(title)
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(isSelected ? .white : AppTheme.onSurfaceVariant)
        .padding(.horizontal, 14)
        .frame(height: 34)
        .background(isSelected ? AppTheme.primary : AppTheme.card.opacity(0.68), in: Capsule())
        .background(.thinMaterial, in: Capsule())
        .overlay {
            Capsule().stroke(isSelected ? AppTheme.primary.opacity(0.5) : .white.opacity(0.58), lineWidth: 1)
        }
        .shadow(color: AppTheme.primary.opacity(isSelected ? 0.12 : 0.04), radius: 10, x: 0, y: 6)
        .glassEffect(.regular, in: Capsule())
    }
}
