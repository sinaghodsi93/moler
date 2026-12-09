import SwiftUI

/// Centralized Design Token System for Mole.
/// Every spacing, corner radius, typography style, surface, border, semantic color,
/// chart palette, shadow, and motion curve in the app MUST flow from `DS`.
enum DS {
    // MARK: - Spacing Scale (4pt base grid)
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let page: CGFloat = 26
    }

    // MARK: - Corner Radii
    enum Radius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 9
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let pill: CGFloat = 999
    }

    // MARK: - Icon & Control Sizing
    enum Size {
        static let sidebarMin: CGFloat = 232
        static let sidebarIdeal: CGFloat = 248
        static let sidebarMax: CGFloat = 276
        static let iconBadgeSM: CGFloat = 28
        static let iconBadgeMD: CGFloat = 38
        static let iconBadgeLG: CGFloat = 46
        static let barHeightSM: CGFloat = 5
        static let barHeightMD: CGFloat = 8
        static let barHeightLG: CGFloat = 14
    }

    // MARK: - Typography Tokens
    enum Font {
        static let displayHero = SwiftUI.Font.system(size: 32, weight: .bold, design: .rounded)
        static let displayMetric = SwiftUI.Font.system(size: 26, weight: .bold, design: .rounded)
        static let metricMedium = SwiftUI.Font.system(size: 20, weight: .bold, design: .rounded)
        static let pageTitle = SwiftUI.Font.system(size: 23, weight: .bold, design: .rounded)
        static let sectionTitle = SwiftUI.Font.system(size: 16, weight: .semibold, design: .rounded)
        static let cardTitle = SwiftUI.Font.system(size: 14.5, weight: .semibold)
        static let body = SwiftUI.Font.system(size: 13, weight: .regular)
        static let bodyStrong = SwiftUI.Font.system(size: 13, weight: .semibold)
        static let caption = SwiftUI.Font.system(size: 11.5, weight: .regular)
        static let captionStrong = SwiftUI.Font.system(size: 11.5, weight: .semibold)
        static let micro = SwiftUI.Font.system(size: 10, weight: .semibold)
        static let mono = SwiftUI.Font.system(size: 11.5, weight: .regular, design: .monospaced)
        static let monoSmall = SwiftUI.Font.system(size: 10.5, weight: .regular, design: .monospaced)
    }

    // MARK: - Semantic Color Tokens
    enum Colors {
        static let brandPrimary = Color(red: 0.39, green: 0.35, blue: 0.96)   // Luminous Indigo
        static let brandSecondary = Color(red: 0.12, green: 0.67, blue: 0.95) // Sky Cyan
        static let success = Color(red: 0.15, green: 0.77, blue: 0.53)        // Fresh Mint
        static let warning = Color(red: 0.96, green: 0.60, blue: 0.15)        // Warm Amber
        static let danger = Color(red: 0.92, green: 0.29, blue: 0.45)         // Coral Rose
        static let pink = Color(red: 0.88, green: 0.30, blue: 0.56)           // Magenta Pink
        static let violet = Color(red: 0.56, green: 0.41, blue: 0.95)         // Soft Violet
        static let teal = Color(red: 0.14, green: 0.72, blue: 0.66)           // Clean Teal
        static let slate = Color(red: 0.44, green: 0.50, blue: 0.60)          // Neutral Slate

        static let textPrimary = Color.primary
        static let textSecondary = Color.secondary
        static let textMuted = Color.secondary.opacity(0.75)

        static let chartPalette: [Color] = [
            brandPrimary,
            brandSecondary,
            success,
            warning,
            pink,
            violet,
            teal,
            danger
        ]

        static func chartColor(at index: Int) -> Color {
            chartPalette[abs(index) % chartPalette.count]
        }

        static func health(for score: Int) -> Color {
            if score >= 80 { return success }
            if score >= 60 { return warning }
            return danger
        }

        static func usage(for percent: Double) -> Color {
            if percent >= 88 { return danger }
            if percent >= 70 { return warning }
            return brandSecondary
        }

        static var heroGradient: LinearGradient {
            LinearGradient(
                colors: [brandPrimary, brandSecondary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: - Surface & Border Tokens
    enum Surface {
        static let canvas = Color(nsColor: .windowBackgroundColor)
        static let card = Color(nsColor: .controlBackgroundColor).opacity(0.86)
        static let cardElevated = Color(nsColor: .controlBackgroundColor).opacity(0.96)
        static let inset = Color(nsColor: .textBackgroundColor).opacity(0.55)
        static let track = Color.primary.opacity(0.08)
        static let hoverFill = Color.primary.opacity(0.04)

        static let borderSubtle = Color.primary.opacity(0.08)
        static let borderMedium = Color.primary.opacity(0.14)
        static func borderAccent(_ color: Color, opacity: Double = 0.30) -> Color {
            color.opacity(opacity)
        }
    }

    // MARK: - Motion Tokens
    enum Motion {
        static let snappy = Animation.spring(response: 0.28, dampingFraction: 0.84)
        static let smooth = Animation.easeInOut(duration: 0.22)
        static let gauge = Animation.spring(response: 0.65, dampingFraction: 0.86)
        static let hover = Animation.easeOut(duration: 0.14)
    }

    // MARK: - Formatting Helpers
    enum Format {
        static func bytes(_ bytes: UInt64) -> String {
            ByteCountFormatter.string(fromByteCount: Int64(min(bytes, UInt64(Int64.max))), countStyle: .file)
        }

        static func bytes(_ bytes: Int64) -> String {
            ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
        }
    }
}
