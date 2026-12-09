import SwiftUI

/// Centralized Design Token System (`DS`) for Moler.
/// Inspired by CleanMyMac's luminous full-bleed atmospheric gradients, frosted glass surfaces,
/// effortless hierarchy, and signature floating circular action orb.
enum DS {
    // MARK: - Spacing Scale (4pt base grid)
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 28
        static let xxl: CGFloat = 36
        static let page: CGFloat = 32
    }

    // MARK: - Corner Radii
    enum Radius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 10
        static let md: CGFloat = 14
        static let lg: CGFloat = 18
        static let xl: CGFloat = 24
        static let pill: CGFloat = 999
    }

    // MARK: - Layout & Control Sizes
    enum Size {
        static let sidebarWidth: CGFloat = 216
        static let orbSize: CGFloat = 84
        static let iconBadgeSM: CGFloat = 24
        static let iconBadgeMD: CGFloat = 36
        static let iconBadgeLG: CGFloat = 44
        static let barHeightSM: CGFloat = 5
        static let barHeightMD: CGFloat = 8
        static let barHeightLG: CGFloat = 13
    }

    // MARK: - Typography Scale
    enum Font {
        static let heroTitle = SwiftUI.Font.system(size: 38, weight: .regular, design: .rounded)
        static let heroSubtitle = SwiftUI.Font.system(size: 15, weight: .regular)
        static let displayHero = SwiftUI.Font.system(size: 32, weight: .bold, design: .rounded)
        static let displayMetric = SwiftUI.Font.system(size: 26, weight: .bold, design: .rounded)
        static let metricMedium = SwiftUI.Font.system(size: 20, weight: .bold, design: .rounded)
        static let pageTitle = SwiftUI.Font.system(size: 24, weight: .semibold, design: .rounded)
        static let sectionTitle = SwiftUI.Font.system(size: 16, weight: .semibold, design: .rounded)
        static let cardTitle = SwiftUI.Font.system(size: 14.5, weight: .semibold)
        static let sidebarItem = SwiftUI.Font.system(size: 13.5, weight: .medium)
        static let body = SwiftUI.Font.system(size: 13, weight: .regular)
        static let bodyStrong = SwiftUI.Font.system(size: 13, weight: .semibold)
        static let caption = SwiftUI.Font.system(size: 12, weight: .regular)
        static let captionStrong = SwiftUI.Font.system(size: 12, weight: .semibold)
        static let micro = SwiftUI.Font.system(size: 10.5, weight: .semibold)
        static let mono = SwiftUI.Font.system(size: 11.5, weight: .regular, design: .monospaced)
        static let monoSmall = SwiftUI.Font.system(size: 10.5, weight: .regular, design: .monospaced)
    }

    // MARK: - Semantic Color Palette
    enum Colors {
        static let brandPrimary = Color(red: 0.62, green: 0.24, blue: 0.98)   // Radiant Violet
        static let brandSecondary = Color(red: 0.16, green: 0.78, blue: 0.96) // Luminous Cyan
        static let magenta = Color(red: 0.88, green: 0.18, blue: 0.76)        // Electric Magenta
        static let success = Color(red: 0.20, green: 0.86, blue: 0.60)        // Bright Mint
        static let warning = Color(red: 1.00, green: 0.66, blue: 0.22)        // Luminous Amber
        static let danger = Color(red: 1.00, green: 0.34, blue: 0.48)         // Vivid Coral
        static let pink = Color(red: 0.96, green: 0.36, blue: 0.68)           // Bright Pink
        static let violet = Color(red: 0.64, green: 0.46, blue: 1.00)         // Soft Lavender
        static let teal = Color(red: 0.16, green: 0.82, blue: 0.74)           // Fresh Teal
        static let slate = Color(red: 0.68, green: 0.74, blue: 0.86)          // Cool Mist

        // On-glass luminous text tokens (high contrast over deep atmospheric backdrops)
        static let textPrimary = Color.white
        static let textSecondary = Color.white.opacity(0.74)
        static let textMuted = Color.white.opacity(0.48)

        static let chartPalette: [Color] = [
            Color(red: 0.94, green: 0.34, blue: 0.78),
            Color(red: 0.24, green: 0.80, blue: 1.00),
            Color(red: 0.26, green: 0.90, blue: 0.66),
            Color(red: 1.00, green: 0.72, blue: 0.26),
            Color(red: 0.64, green: 0.48, blue: 1.00),
            Color(red: 0.22, green: 0.86, blue: 0.80),
            Color(red: 1.00, green: 0.42, blue: 0.52),
            Color(red: 0.46, green: 0.64, blue: 1.00)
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
                colors: [magenta, brandPrimary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: - Frosted Glass Surface Tokens
    enum Surface {
        static let card = Color.white.opacity(0.08)
        static let cardElevated = Color.white.opacity(0.13)
        static let inset = Color.black.opacity(0.24)
        static let track = Color.white.opacity(0.14)
        static let hoverFill = Color.white.opacity(0.08)
        static let sidebarPill = Color.white.opacity(0.15)
        static let sidebarHairline = Color.white.opacity(0.10)

        static let borderSubtle = Color.white.opacity(0.12)
        static let borderMedium = Color.white.opacity(0.22)
        static let borderBright = Color.white.opacity(0.34)
        static func borderAccent(_ color: Color, opacity: Double = 0.40) -> Color {
            color.opacity(opacity)
        }
    }

    // MARK: - Atmospheric Section Canvas Gradients (CleanMyMac signature)
    enum Backdrop {
        struct Palette {
            let baseTopLeft: Color
            let baseBottomRight: Color
            let ambientOrb: Color
            let orbButtonTop: Color
            let orbButtonBottom: Color
        }

        static func palette(for section: NavigationSection) -> Palette {
            switch section {
            case .smartCare:
                return Palette(
                    baseTopLeft: Color(red: 0.24, green: 0.04, blue: 0.46),
                    baseBottomRight: Color(red: 0.05, green: 0.03, blue: 0.24),
                    ambientOrb: Color(red: 0.64, green: 0.06, blue: 0.66),
                    orbButtonTop: Color(red: 0.86, green: 0.14, blue: 0.86),
                    orbButtonBottom: Color(red: 0.56, green: 0.06, blue: 0.72)
                )
            case .systemJunk:
                return Palette(
                    baseTopLeft: Color(red: 0.04, green: 0.18, blue: 0.42),
                    baseBottomRight: Color(red: 0.03, green: 0.07, blue: 0.20),
                    ambientOrb: Color(red: 0.06, green: 0.48, blue: 0.78),
                    orbButtonTop: Color(red: 0.16, green: 0.76, blue: 0.98),
                    orbButtonBottom: Color(red: 0.08, green: 0.46, blue: 0.84)
                )
            case .performance:
                return Palette(
                    baseTopLeft: Color(red: 0.30, green: 0.10, blue: 0.30),
                    baseBottomRight: Color(red: 0.08, green: 0.05, blue: 0.18),
                    ambientOrb: Color(red: 0.78, green: 0.34, blue: 0.14),
                    orbButtonTop: Color(red: 1.00, green: 0.62, blue: 0.18),
                    orbButtonBottom: Color(red: 0.86, green: 0.36, blue: 0.12)
                )
            case .applications:
                return Palette(
                    baseTopLeft: Color(red: 0.32, green: 0.06, blue: 0.34),
                    baseBottomRight: Color(red: 0.08, green: 0.03, blue: 0.20),
                    ambientOrb: Color(red: 0.82, green: 0.16, blue: 0.52),
                    orbButtonTop: Color(red: 0.96, green: 0.26, blue: 0.62),
                    orbButtonBottom: Color(red: 0.68, green: 0.12, blue: 0.46)
                )
            case .clutter:
                return Palette(
                    baseTopLeft: Color(red: 0.18, green: 0.10, blue: 0.44),
                    baseBottomRight: Color(red: 0.05, green: 0.04, blue: 0.20),
                    ambientOrb: Color(red: 0.48, green: 0.26, blue: 0.86),
                    orbButtonTop: Color(red: 0.64, green: 0.40, blue: 1.00),
                    orbButtonBottom: Color(red: 0.42, green: 0.20, blue: 0.82)
                )
            case .spaceLens:
                return Palette(
                    baseTopLeft: Color(red: 0.04, green: 0.24, blue: 0.34),
                    baseBottomRight: Color(red: 0.02, green: 0.08, blue: 0.16),
                    ambientOrb: Color(red: 0.08, green: 0.58, blue: 0.56),
                    orbButtonTop: Color(red: 0.16, green: 0.84, blue: 0.74),
                    orbButtonBottom: Color(red: 0.06, green: 0.54, blue: 0.52)
                )
            case .systemHealth:
                return Palette(
                    baseTopLeft: Color(red: 0.04, green: 0.24, blue: 0.26),
                    baseBottomRight: Color(red: 0.03, green: 0.07, blue: 0.16),
                    ambientOrb: Color(red: 0.10, green: 0.62, blue: 0.44),
                    orbButtonTop: Color(red: 0.20, green: 0.86, blue: 0.58),
                    orbButtonBottom: Color(red: 0.08, green: 0.56, blue: 0.38)
                )
            case .historyProtection:
                return Palette(
                    baseTopLeft: Color(red: 0.10, green: 0.12, blue: 0.40),
                    baseBottomRight: Color(red: 0.04, green: 0.05, blue: 0.18),
                    ambientOrb: Color(red: 0.26, green: 0.38, blue: 0.88),
                    orbButtonTop: Color(red: 0.36, green: 0.56, blue: 1.00),
                    orbButtonBottom: Color(red: 0.22, green: 0.34, blue: 0.84)
                )
            case .settings:
                return Palette(
                    baseTopLeft: Color(red: 0.12, green: 0.12, blue: 0.24),
                    baseBottomRight: Color(red: 0.05, green: 0.05, blue: 0.12),
                    ambientOrb: Color(red: 0.26, green: 0.24, blue: 0.56),
                    orbButtonTop: Color(red: 0.54, green: 0.42, blue: 0.98),
                    orbButtonBottom: Color(red: 0.36, green: 0.26, blue: 0.78)
                )
            }
        }
    }

    // MARK: - Motion Tokens
    enum Motion {
        static let snappy = Animation.spring(response: 0.30, dampingFraction: 0.85)
        static let smooth = Animation.easeInOut(duration: 0.28)
        static let gauge = Animation.spring(response: 0.65, dampingFraction: 0.88)
        static let hover = Animation.easeOut(duration: 0.14)
    }

    // MARK: - Formatters
    enum Format {
        static func bytes(_ bytes: UInt64) -> String {
            ByteCountFormatter.string(fromByteCount: Int64(min(bytes, UInt64(Int64.max))), countStyle: .file)
        }

        static func bytes(_ bytes: Int64) -> String {
            ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
        }
    }
}
