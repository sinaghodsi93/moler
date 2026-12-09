import SwiftUI

/// Moler's Original Design Token System (`DS`) — "Aurora Obsidian & Bioluminescent Mint".
/// Inspired by CleanMyMac's calm spatial clarity, elevated with Moler's own signature palette
/// (obsidian glass, brushed titanium, bioluminescent mint-cyan, and warm coral accents).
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
        static let page: CGFloat = 30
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
        static let sidebarWidth: CGFloat = 234
        static let orbSize: CGFloat = 88
        static let iconBadgeSM: CGFloat = 24
        static let iconBadgeMD: CGFloat = 36
        static let iconBadgeLG: CGFloat = 44
        static let barHeightSM: CGFloat = 5
        static let barHeightMD: CGFloat = 8
        static let barHeightLG: CGFloat = 12
    }

    // MARK: - Typography Scale
    enum Font {
        static let heroTitle = SwiftUI.Font.system(size: 38, weight: .semibold, design: .rounded)
        static let heroSubtitle = SwiftUI.Font.system(size: 14.5, weight: .regular)
        static let displayHero = SwiftUI.Font.system(size: 32, weight: .bold, design: .rounded)
        static let displayMetric = SwiftUI.Font.system(size: 25, weight: .bold, design: .rounded)
        static let metricMedium = SwiftUI.Font.system(size: 19, weight: .bold, design: .rounded)
        static let pageTitle = SwiftUI.Font.system(size: 23, weight: .semibold, design: .rounded)
        static let sectionTitle = SwiftUI.Font.system(size: 15.5, weight: .semibold, design: .rounded)
        static let cardTitle = SwiftUI.Font.system(size: 14, weight: .semibold)
        static let sidebarItem = SwiftUI.Font.system(size: 13.5, weight: .medium)
        static let body = SwiftUI.Font.system(size: 13, weight: .regular)
        static let bodyStrong = SwiftUI.Font.system(size: 13, weight: .semibold)
        static let caption = SwiftUI.Font.system(size: 12, weight: .regular)
        static let captionStrong = SwiftUI.Font.system(size: 12, weight: .semibold)
        static let micro = SwiftUI.Font.system(size: 10.5, weight: .semibold)
        static let mono = SwiftUI.Font.system(size: 11.5, weight: .regular, design: .monospaced)
        static let monoSmall = SwiftUI.Font.system(size: 10.5, weight: .regular, design: .monospaced)
    }

    // MARK: - Moler Signature Color Palette
    enum Colors {
        // Core Moler Brand: Bioluminescent Mint-Cyan + Electric Aqua + Warm Coral Nose Accent
        static let brandPrimary = Color(red: 0.14, green: 0.88, blue: 0.78)   // Bioluminescent Mint
        static let brandSecondary = Color(red: 0.16, green: 0.72, blue: 0.98) // Glacial Sky Cyan
        static let coral = Color(red: 0.98, green: 0.44, blue: 0.46)          // Warm Coral (Moler accent)
        static let success = Color(red: 0.20, green: 0.88, blue: 0.62)        // Aurora Emerald
        static let warning = Color(red: 1.00, green: 0.70, blue: 0.24)        // Solar Amber
        static let danger = Color(red: 1.00, green: 0.36, blue: 0.44)         // Crisp Crimson-Coral
        static let pink = Color(red: 0.96, green: 0.44, blue: 0.56)           // Warm Rose-Coral
        static let violet = Color(red: 0.56, green: 0.58, blue: 1.00)         // Periwinkle Indigo
        static let teal = Color(red: 0.12, green: 0.84, blue: 0.76)           // Seafoam Teal
        static let slate = Color(red: 0.66, green: 0.74, blue: 0.82)          // Brushed Titanium

        static let textPrimary = Color.white
        static let textSecondary = Color.white.opacity(0.72)
        static let textMuted = Color.white.opacity(0.46)

        static let chartPalette: [Color] = [
            Color(red: 0.14, green: 0.88, blue: 0.78), // Mint
            Color(red: 0.22, green: 0.74, blue: 1.00), // Sky Cyan
            Color(red: 0.98, green: 0.48, blue: 0.46), // Coral
            Color(red: 1.00, green: 0.74, blue: 0.28), // Amber
            Color(red: 0.56, green: 0.58, blue: 1.00), // Periwinkle
            Color(red: 0.24, green: 0.90, blue: 0.62), // Emerald
            Color(red: 0.94, green: 0.54, blue: 0.74), // Blush
            Color(red: 0.48, green: 0.82, blue: 0.92)  // Ice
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

    // MARK: - Smoked Obsidian Liquid-Glass Surfaces
    enum Surface {
        static let card = Color.white.opacity(0.065)
        static let cardElevated = Color.white.opacity(0.115)
        static let inset = Color.black.opacity(0.30)
        static let track = Color.white.opacity(0.12)
        static let hoverFill = Color.white.opacity(0.07)
        static let sidebarPill = Color.white.opacity(0.12)
        static let sidebarHairline = Color.white.opacity(0.09)

        static let borderSubtle = Color.white.opacity(0.11)
        static let borderMedium = Color.white.opacity(0.20)
        static let borderBright = Color.white.opacity(0.32)
        static func borderAccent(_ color: Color, opacity: Double = 0.42) -> Color {
            color.opacity(opacity)
        }
    }

    // MARK: - Original Moler "Aurora Obsidian" Section Palettes
    enum Backdrop {
        struct Palette {
            let baseTopLeft: Color
            let baseBottomRight: Color
            let auroraPrimary: Color
            let auroraSecondary: Color
            let orbButtonTop: Color
            let orbButtonBottom: Color
        }

        static func palette(for section: NavigationSection) -> Palette {
            switch section {
            case .smartCare:
                // Signature Moler: Deep Obsidian Abyss + Bioluminescent Mint-Teal Aurora + subtle Coral warmth
                return Palette(
                    baseTopLeft: Color(red: 0.04, green: 0.11, blue: 0.17),
                    baseBottomRight: Color(red: 0.03, green: 0.05, blue: 0.10),
                    auroraPrimary: Color(red: 0.06, green: 0.56, blue: 0.58),
                    auroraSecondary: Color(red: 0.18, green: 0.24, blue: 0.62),
                    orbButtonTop: Color(red: 0.16, green: 0.88, blue: 0.78),
                    orbButtonBottom: Color(red: 0.08, green: 0.54, blue: 0.68)
                )
            case .systemJunk:
                // Glacial Arctic Blue-Cyan
                return Palette(
                    baseTopLeft: Color(red: 0.04, green: 0.14, blue: 0.24),
                    baseBottomRight: Color(red: 0.03, green: 0.06, blue: 0.13),
                    auroraPrimary: Color(red: 0.10, green: 0.48, blue: 0.76),
                    auroraSecondary: Color(red: 0.06, green: 0.58, blue: 0.62),
                    orbButtonTop: Color(red: 0.18, green: 0.76, blue: 0.98),
                    orbButtonBottom: Color(red: 0.08, green: 0.46, blue: 0.80)
                )
            case .performance:
                // Obsidian Titanium + Solar Amber Spark
                return Palette(
                    baseTopLeft: Color(red: 0.12, green: 0.09, blue: 0.12),
                    baseBottomRight: Color(red: 0.05, green: 0.04, blue: 0.08),
                    auroraPrimary: Color(red: 0.68, green: 0.36, blue: 0.12),
                    auroraSecondary: Color(red: 0.20, green: 0.24, blue: 0.42),
                    orbButtonTop: Color(red: 1.00, green: 0.68, blue: 0.22),
                    orbButtonBottom: Color(red: 0.84, green: 0.38, blue: 0.14)
                )
            case .applications:
                // Smoked Graphite + Warm Coral-Rose
                return Palette(
                    baseTopLeft: Color(red: 0.13, green: 0.07, blue: 0.14),
                    baseBottomRight: Color(red: 0.05, green: 0.04, blue: 0.09),
                    auroraPrimary: Color(red: 0.72, green: 0.24, blue: 0.38),
                    auroraSecondary: Color(red: 0.24, green: 0.18, blue: 0.48),
                    orbButtonTop: Color(red: 0.98, green: 0.44, blue: 0.48),
                    orbButtonBottom: Color(red: 0.74, green: 0.22, blue: 0.42)
                )
            case .clutter:
                // Deep Carbon Slate + Periwinkle Electric
                return Palette(
                    baseTopLeft: Color(red: 0.07, green: 0.09, blue: 0.20),
                    baseBottomRight: Color(red: 0.03, green: 0.04, blue: 0.10),
                    auroraPrimary: Color(red: 0.32, green: 0.36, blue: 0.78),
                    auroraSecondary: Color(red: 0.10, green: 0.46, blue: 0.64),
                    orbButtonTop: Color(red: 0.56, green: 0.58, blue: 1.00),
                    orbButtonBottom: Color(red: 0.34, green: 0.34, blue: 0.82)
                )
            case .spaceLens:
                // Deep Seafoam Jade + Luminous Aqua
                return Palette(
                    baseTopLeft: Color(red: 0.03, green: 0.14, blue: 0.16),
                    baseBottomRight: Color(red: 0.02, green: 0.06, blue: 0.09),
                    auroraPrimary: Color(red: 0.08, green: 0.58, blue: 0.52),
                    auroraSecondary: Color(red: 0.12, green: 0.34, blue: 0.54),
                    orbButtonTop: Color(red: 0.14, green: 0.86, blue: 0.76),
                    orbButtonBottom: Color(red: 0.06, green: 0.52, blue: 0.54)
                )
            case .systemHealth:
                // Midnight Pine + Bioluminescent Emerald
                return Palette(
                    baseTopLeft: Color(red: 0.03, green: 0.14, blue: 0.12),
                    baseBottomRight: Color(red: 0.02, green: 0.06, blue: 0.08),
                    auroraPrimary: Color(red: 0.10, green: 0.56, blue: 0.40),
                    auroraSecondary: Color(red: 0.08, green: 0.38, blue: 0.52),
                    orbButtonTop: Color(red: 0.20, green: 0.88, blue: 0.62),
                    orbButtonBottom: Color(red: 0.08, green: 0.54, blue: 0.40)
                )
            case .historyProtection:
                // Midnight Cobalt Titanium
                return Palette(
                    baseTopLeft: Color(red: 0.05, green: 0.10, blue: 0.22),
                    baseBottomRight: Color(red: 0.03, green: 0.05, blue: 0.11),
                    auroraPrimary: Color(red: 0.18, green: 0.42, blue: 0.78),
                    auroraSecondary: Color(red: 0.10, green: 0.52, blue: 0.62),
                    orbButtonTop: Color(red: 0.26, green: 0.64, blue: 1.00),
                    orbButtonBottom: Color(red: 0.14, green: 0.38, blue: 0.80)
                )
            case .settings:
                // Smoked Brushed Obsidian
                return Palette(
                    baseTopLeft: Color(red: 0.07, green: 0.09, blue: 0.14),
                    baseBottomRight: Color(red: 0.03, green: 0.04, blue: 0.07),
                    auroraPrimary: Color(red: 0.16, green: 0.32, blue: 0.46),
                    auroraSecondary: Color(red: 0.18, green: 0.22, blue: 0.38),
                    orbButtonTop: Color(red: 0.16, green: 0.84, blue: 0.76),
                    orbButtonBottom: Color(red: 0.10, green: 0.50, blue: 0.62)
                )
            }
        }
    }

    // MARK: - Motion Tokens
    enum Motion {
        static let snappy = Animation.spring(response: 0.30, dampingFraction: 0.86)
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
