import SwiftUI
import AppKit

// MARK: - Full-Bleed Atmospheric Backdrop (CleanMyMac 5 Signature)

struct DSAtmosphericCanvas: View {
    let section: NavigationSection

    var body: some View {
        let p = DS.Backdrop.palette(for: section)
        ZStack {
            LinearGradient(
                colors: [p.baseTopLeft, p.baseBottomRight],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Primary bioluminescent aurora plume (upper right)
            RadialGradient(
                colors: [p.auroraPrimary.opacity(0.46), p.auroraPrimary.opacity(0.12), .clear],
                center: UnitPoint(x: 0.68, y: 0.20),
                startRadius: 20,
                endRadius: 540
            )

            // Secondary deep ambient counter-glow (lower left)
            RadialGradient(
                colors: [p.auroraSecondary.opacity(0.32), .clear],
                center: UnitPoint(x: 0.22, y: 0.86),
                startRadius: 10,
                endRadius: 420
            )

            // Subtle floor spotlight behind the circular action orb
            RadialGradient(
                colors: [p.orbButtonTop.opacity(0.20), .clear],
                center: UnitPoint(x: 0.60, y: 0.94),
                startRadius: 10,
                endRadius: 230
            )
        }
        .drawingGroup(opaque: true)
        .ignoresSafeArea()
        .animation(DS.Motion.smooth, value: section)
    }
}

// MARK: - Signature CleanMyMac Circular Action Orb Button

struct DSCircularActionOrb: View {
    let title: String
    var subtitle: String? = nil
    let section: NavigationSection
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        let p = DS.Backdrop.palette(for: section)

        Button(action: action) {
            ZStack {
                // Soft outer luminous aura
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [p.orbButtonTop.opacity(isHovering ? 0.65 : 0.45), .clear],
                            center: .center,
                            startRadius: 18,
                            endRadius: isHovering ? 68 : 56
                        )
                    )
                    .frame(width: 132, height: 132)

                // Core glossy orb
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [p.orbButtonTop, p.orbButtonBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: DS.Size.orbSize, height: DS.Size.orbSize)
                    .overlay(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.32), .clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .padding(2)
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(isHovering ? 0.85 : 0.55), lineWidth: 1.5)
                    )
                    .shadow(color: p.orbButtonBottom.opacity(0.55), radius: 16, y: 6)

                VStack(spacing: 2) {
                    if isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        if let subtitle {
                            Text(subtitle)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                        }
                    }
                }
            }
            .scaleEffect(isHovering && !isDisabled ? 1.06 : 1.0)
            .opacity(isDisabled ? 0.55 : 1.0)
            .animation(DS.Motion.snappy, value: isHovering)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isLoading)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

// MARK: - 3D Moler Character & Bespoke Glass Sculptures

enum MolerMascotPose {
    case appIcon   // Masked macOS squircle icon
    case sweeping  // 3D Moler with glowing brush emerging from Mac drive (Smart Care)
    case cleanup   // 3D Moler sweeping glowing cache cubes off MacBook (Cleanup)
    case spaceLens // 3D Moler with goggles down inspecting 3D storage blocks (Space Lens)
    case memory    // 3D Moler relaxing by Apple Silicon chip & memory ring (Performance / RAM)
    case peeking   // 3D Moler peeking through glass portal (compact radar pulse)

    fileprivate var resourceName: (String, String) {
        switch self {
        case .appIcon: return ("MolerIcon3D", "png")
        case .sweeping: return ("MolerSweep3D", "jpg")
        case .cleanup: return ("MolerCleanup3D", "jpg")
        case .spaceLens: return ("MolerSpaceLens3D", "jpg")
        case .memory: return ("MolerRAM3D", "jpg")
        case .peeking: return ("MolerPeek3D", "jpg")
        }
    }
}

/// Rock-solid, seamlessly feathered 3D hero artwork presenter (supports square & widescreen 16:10 scenes).
struct DSMolerHeroArtwork: View {
    let pose: MolerMascotPose
    var size: CGFloat = 210
    var aspectRatio: CGFloat = 1.0
    var glowColor: Color = DS.Colors.brandPrimary

    var body: some View {
        let (name, ext) = pose.resourceName
        let frameW = size * aspectRatio
        let frameH = size
        let maxPx = max(frameW, frameH) * 2.0
        let corner = min(frameW, frameH) * (aspectRatio > 1.15 ? 0.16 : 0.25)

        ZStack {
            // Soft feathered aurora halo that reaches 0% opacity well inside its container
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [glowColor.opacity(0.36), glowColor.opacity(0.10), .clear],
                        center: .center,
                        startRadius: size * 0.16,
                        endRadius: max(frameW, frameH) * 0.66
                    )
                )
                .frame(width: frameW * 1.32, height: frameH * 1.38)
                .allowsHitTesting(false)

            if let img = DSAssetCache.shared.bundledImage(named: name, ext: ext, maxPixelDimension: maxPx) {
                if pose == .appIcon {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: frameW, height: frameH)
                        .shadow(color: Color.black.opacity(0.42), radius: 18, y: 10)
                } else {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                        .frame(width: frameW, height: frameH)
                        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: corner, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.46), glowColor.opacity(0.38), Color.white.opacity(0.10)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.4
                                )
                        )
                        .shadow(color: Color.black.opacity(0.45), radius: 22, y: 12)
                }
            }
        }
        .frame(width: frameW * 1.08, height: frameH * 1.10)
    }
}

/// Sculptural 3D frosted-glass emblem with seamless feathered aura (zero box clipping!).
struct DSGlassHeroEmblem: View {
    let icon: String
    let accentTop: Color
    let accentBottom: Color
    var size: CGFloat = 172

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [accentTop.opacity(0.38), accentTop.opacity(0.10), .clear],
                        center: .center,
                        startRadius: size * 0.14,
                        endRadius: size * 0.66
                    )
                )
                .frame(width: size * 1.38, height: size * 1.38)
                .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size * 0.86, height: size * 0.86)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 1.2)
                )
                .rotationEffect(.degrees(-8))
                .offset(x: -10, y: 8)

            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [accentTop, accentBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size * 0.82, height: size * 0.82)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.34), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(2)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.42), lineWidth: 1.4)
                )
                .shadow(color: Color.black.opacity(0.38), radius: 20, y: 12)

            Image(systemName: icon)
                .font(.system(size: size * 0.34, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: Color.black.opacity(0.24), radius: 6, y: 3)
        }
        .frame(width: size * 1.12, height: size * 1.12)
    }
}

struct DSVisualMedallion: View {
    let icon: String
    let accent: Color
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.32), accent.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
            Circle()
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 1.2)
                .frame(width: size, height: size)
            Image(systemName: icon)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(.white)
        }
        .fixedSize()
    }
}

// MARK: - Frosted Glass Tokenized Card

struct DSTokenCard<Content: View>: View {
    var padding: CGFloat = DS.Space.lg
    var accentGlow: Color? = nil
    var interactive: Bool = false
    @ViewBuilder var content: () -> Content
    @State private var isHovering = false

    var body: some View {
        content()
            .padding(padding)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                        .fill(interactive && isHovering ? DS.Surface.cardElevated : DS.Surface.card)

                    if let glow = accentGlow {
                        RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [glow.opacity(0.18), glow.opacity(0.03), .clear],
                                    center: .topLeading,
                                    startRadius: 8,
                                    endRadius: 340
                                )
                            )
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .strokeBorder(
                        interactive && isHovering ? DS.Surface.borderBright : DS.Surface.borderSubtle,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: (accentGlow != nil || (interactive && isHovering))
                    ? Color.black.opacity(interactive && isHovering ? 0.22 : 0.12)
                    : .clear,
                radius: (accentGlow != nil || (interactive && isHovering)) ? 12 : 0,
                y: (accentGlow != nil || (interactive && isHovering)) ? 5 : 0
            )
            .animation(DS.Motion.hover, value: isHovering)
            .onHover { hovering in
                if interactive { isHovering = hovering }
            }
    }
}

// MARK: - Page Header & Flow Ribbon

struct DSPageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        subtitle: String,
        icon: String,
        accent: Color,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.accent = accent
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: DS.Space.md) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .fill(Color.white.opacity(0.14))
                    .frame(width: DS.Size.iconBadgeLG, height: DS.Size.iconBadgeLG)
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                    .frame(width: DS.Size.iconBadgeLG, height: DS.Size.iconBadgeLG)
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(DS.Font.pageTitle)
                    .foregroundStyle(DS.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(DS.Font.body)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: DS.Space.md)

            trailing()
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
        }
    }
}

struct DSFlowStepRibbon: View {
    struct Step: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    let steps: [Step]
    let currentStep: Int
    let accent: Color

    var body: some View {
        HStack(spacing: DS.Space.sm) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { idx, step in
                let isDone = idx < currentStep
                let isActive = idx == currentStep

                HStack(spacing: DS.Space.xs) {
                    ZStack {
                        Circle()
                            .fill(isDone ? DS.Colors.success : (isActive ? accent : DS.Surface.track))
                            .frame(width: 22, height: 22)
                        Image(systemName: isDone ? "checkmark" : step.icon)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    Text(step.title)
                        .font(isActive ? DS.Font.captionStrong : DS.Font.caption)
                        .foregroundStyle(isActive || isDone ? DS.Colors.textPrimary : DS.Colors.textSecondary)
                }

                if idx < steps.count - 1 {
                    Rectangle()
                        .fill(idx < currentStep ? DS.Colors.success.opacity(0.65) : DS.Surface.borderSubtle)
                        .frame(height: 1.5)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, DS.Space.md)
        .padding(.vertical, DS.Space.sm)
        .background(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous).fill(DS.Surface.card))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous).strokeBorder(DS.Surface.borderSubtle, lineWidth: 1))
    }
}

// MARK: - Glass Buttons & Pills

struct DSPrimaryButtonStyle: ButtonStyle {
    let tint: Color
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? DS.Font.captionStrong : DS.Font.bodyStrong)
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? DS.Space.sm + 2 : DS.Space.lg)
            .padding(.vertical, compact ? DS.Space.xs : 10)
            .background(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.80)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: tint.opacity(0.42), radius: 10, y: 4)
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(DS.Motion.hover, value: configuration.isPressed)
    }
}

struct DSSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? DS.Font.captionStrong : DS.Font.bodyStrong)
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? DS.Space.sm + 2 : DS.Space.md)
            .padding(.vertical, compact ? DS.Space.xs : 9)
            .background(Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.22 : 0.14)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(DS.Motion.hover, value: configuration.isPressed)
    }
}

struct DSStatusPill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: DS.Space.xxs) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .bold))
            }
            Text(text)
                .font(DS.Font.micro)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, DS.Space.xs + 2)
        .padding(.vertical, DS.Space.xxs)
        .background(color.opacity(0.22), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.40), lineWidth: 0.75))
        .foregroundStyle(.white)
    }
}

// MARK: - Luminous Ring Gauge & Clipped Radar Pulse

struct DSVisualRingGauge: View {
    let progress: Double
    let color: Color
    var secondaryColor: Color? = nil
    var lineWidth: CGFloat = 11
    let valueText: String
    let labelText: String
    var size: CGFloat = 122

    var body: some View {
        let clamped = max(0.02, min(1.0, progress))
        let endColor = secondaryColor ?? color

        ZStack {
            Circle()
                .fill(Color.white.opacity(0.05))
                .padding(lineWidth * 0.5)

            Circle()
                .stroke(DS.Surface.track, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.8), endColor, color],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * clamped)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.45), radius: 8)
                .animation(DS.Motion.gauge, value: clamped)

            VStack(spacing: 2) {
                Text(valueText)
                    .font(.system(size: size * 0.25, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .frame(maxWidth: size * 0.72)
                Text(labelText)
                    .font(.system(size: max(9.5, size * 0.095), weight: .semibold))
                    .foregroundStyle(color)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: size * 0.68)
            }
        }
        .frame(width: size, height: size)
        .fixedSize()
    }
}

struct DSScanRadarPulse: View {
    let accent: Color
    let icon: String
    let title: String
    let subtitle: String
    var mascotPose: MolerMascotPose? = nil
    var progress: Double? = nil
    var stageLabels: [String] = []
    var completedStages: Int = 0
    @State private var pulse = false
    @State private var startedAt = Date()
    @State private var elapsedSeconds: Int = 0
    @State private var shimmerPhase: CGFloat = -0.35

    var body: some View {
        VStack(spacing: DS.Space.lg) {
            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(Color.white.opacity(pulse ? 0.0 : 0.35), lineWidth: 1.5)
                        .frame(width: 96 + CGFloat(ring) * 30, height: 96 + CGFloat(ring) * 30)
                        .scaleEffect(pulse ? 1.25 : 0.88)
                        .animation(
                            .easeOut(duration: 1.9)
                                .repeatForever(autoreverses: false)
                                .delay(Double(ring) * 0.45),
                            value: pulse
                        )
                }

                if let pose = mascotPose {
                    DSMolerHeroArtwork(pose: pose, size: 120, glowColor: accent)
                } else {
                    DSGlassHeroEmblem(icon: icon, accentTop: accent, accentBottom: accent.opacity(0.65), size: 108)
                }
            }
            .frame(width: 210, height: 210)
            .clipped()

            VStack(spacing: DS.Space.xs) {
                Text(title)
                    .font(DS.Font.pageTitle)
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(DS.Font.body)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: 460)
            }

            // Real progress bar + elapsed liveness indicator so users always see active progress
            VStack(spacing: DS.Space.sm) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(DS.Surface.track)

                        if let progress {
                            let clamped = max(0.04, min(1.0, progress))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [accent, DS.Colors.brandSecondary],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * CGFloat(clamped))
                                .animation(.easeInOut(duration: 0.35), value: clamped)
                        } else {
                            // Indeterminate sweeping progress capsule for single-phase scans
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [accent.opacity(0.2), accent, DS.Colors.brandSecondary, accent.opacity(0.2)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * 0.34)
                                .offset(x: geo.size.width * shimmerPhase)
                        }
                    }
                    .clipShape(Capsule())
                }
                .frame(width: 340, height: 7)

                HStack(spacing: DS.Space.sm) {
                    if let progress {
                        Text("\(Int((max(0, min(1, progress)) * 100).rounded()))%")
                            .font(DS.Font.captionStrong.monospacedDigit())
                            .foregroundStyle(accent)
                    } else {
                        HStack(spacing: 5) {
                            ProgressView().controlSize(.mini)
                            Text("Working...")
                                .font(DS.Font.captionStrong)
                                .foregroundStyle(accent)
                        }
                    }

                    Text("·")
                        .foregroundStyle(DS.Colors.textMuted)

                    Text(formatElapsed(elapsedSeconds))
                        .font(DS.Font.caption.monospacedDigit())
                        .foregroundStyle(DS.Colors.textSecondary)
                }

                if !stageLabels.isEmpty {
                    HStack(spacing: DS.Space.xs) {
                        ForEach(Array(stageLabels.enumerated()), id: \.offset) { idx, label in
                            let done = idx < completedStages
                            let active = idx == completedStages
                            HStack(spacing: 5) {
                                Image(systemName: done ? "checkmark.circle.fill" : (active ? "circle.dotted" : "circle"))
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(done ? DS.Colors.success : (active ? accent : DS.Colors.textMuted))
                                Text(label)
                                    .font(DS.Font.micro)
                                    .foregroundStyle(done || active ? .white : DS.Colors.textMuted)
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(
                                    done ? DS.Colors.success.opacity(0.16)
                                        : (active ? accent.opacity(0.18) : Color.white.opacity(0.05))
                                )
                            )
                            .overlay(
                                Capsule().strokeBorder(
                                    done ? DS.Colors.success.opacity(0.4)
                                        : (active ? accent.opacity(0.45) : DS.Surface.borderSubtle),
                                    lineWidth: 0.75
                                )
                            )
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Space.xl)
        .onAppear {
            startedAt = Date()
            elapsedSeconds = 0
            pulse = true
            if progress == nil {
                withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: true)) {
                    shimmerPhase = 0.66
                }
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                elapsedSeconds = max(0, Int(Date().timeIntervalSince(startedAt)))
            }
        }
    }

    private func formatElapsed(_ secs: Int) -> String {
        let m = secs / 60
        let s = secs % 60
        return String(format: "%d:%02d elapsed", m, s)
    }
}

// MARK: - Interactive Donut Chart

struct DSDonutSlice: Identifiable, Equatable {
    let id: String
    let label: String
    let value: Double
    let valueText: String
    let color: Color
}

struct DSDonutChartView: View {
    let slices: [DSDonutSlice]
    let centerTitle: String
    let centerSubtitle: String
    var selectedID: String? = nil
    var verticalLayout: Bool = false
    var onSelect: ((String?) -> Void)? = nil
    @State private var hoveredID: String? = nil

    var body: some View {
        let total = max(slices.reduce(0) { $0 + max(0, $1.value) }, 0.0001)
        let ranges = computeRanges(total: total)
        let ringSize: CGFloat = verticalLayout ? 128 : 156

        Group {
            if verticalLayout {
                VStack(spacing: DS.Space.md) {
                    donutRing(ranges: ranges, size: ringSize)
                    legendList(total: total)
                }
            } else {
                HStack(spacing: DS.Space.xl) {
                    donutRing(ranges: ranges, size: ringSize)
                    legendList(total: total)
                }
            }
        }
    }

    private func donutRing(ranges: [(slice: DSDonutSlice, start: CGFloat, end: CGFloat)], size: CGFloat) -> some View {
        let strokeW: CGFloat = verticalLayout ? 16 : 20
        return ZStack {
            Circle()
                .stroke(DS.Surface.track, lineWidth: strokeW)

            ForEach(ranges, id: \.slice.id) { item in
                let isHighlighted = (selectedID == item.slice.id) || (hoveredID == item.slice.id)
                let dimmed = (selectedID != nil && selectedID != item.slice.id)

                Circle()
                    .trim(from: item.start, to: max(item.start + 0.004, item.end - 0.006))
                    .stroke(
                        item.slice.color.opacity(dimmed ? 0.28 : 1.0),
                        style: StrokeStyle(lineWidth: isHighlighted ? strokeW + 4 : strokeW, lineCap: .butt)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(DS.Motion.snappy, value: isHighlighted)
            }

            VStack(spacing: 2) {
                if let activeID = hoveredID ?? selectedID,
                   let active = slices.first(where: { $0.id == activeID }) {
                    Text(active.valueText)
                        .font(DS.Font.metricMedium)
                        .monospacedDigit()
                        .foregroundStyle(active.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: size * 0.68)
                    Text(active.label)
                        .font(DS.Font.micro)
                        .foregroundStyle(DS.Colors.textSecondary)
                        .lineLimit(1)
                        .frame(maxWidth: size * 0.65)
                } else {
                    Text(centerTitle)
                        .font(DS.Font.metricMedium)
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: size * 0.68)
                    Text(centerSubtitle)
                        .font(DS.Font.caption)
                        .foregroundStyle(DS.Colors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: size * 0.66)
                }
            }
        }
        .frame(width: size, height: size)
        .fixedSize()
    }

    private func legendList(total: Double) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xs - 2) {
            ForEach(slices.prefix(7)) { slice in
                let pct = (slice.value / total) * 100
                let isSelected = selectedID == slice.id

                Button {
                    if let onSelect {
                        onSelect(isSelected ? nil : slice.id)
                    }
                } label: {
                    HStack(spacing: DS.Space.xs) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(slice.color)
                            .frame(width: 9, height: 9)
                        Text(slice.label)
                            .font(isSelected ? DS.Font.captionStrong : DS.Font.caption)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer(minLength: DS.Space.xs)
                        Text(slice.valueText)
                            .font(DS.Font.captionStrong.monospacedDigit())
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: true, vertical: false)
                        Text(String(format: "%.0f%%", pct))
                            .font(DS.Font.micro.monospacedDigit())
                            .foregroundStyle(DS.Colors.textSecondary)
                            .frame(width: 34, alignment: .trailing)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, DS.Space.xs)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: DS.Radius.xs, style: .continuous)
                            .fill(isSelected ? slice.color.opacity(0.24) : (hoveredID == slice.id ? DS.Surface.hoverFill : .clear))
                    )
                }
                .buttonStyle(.plain)
                .onHover { h in hoveredID = h ? slice.id : nil }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func computeRanges(total: Double) -> [(slice: DSDonutSlice, start: CGFloat, end: CGFloat)] {
        var cursor: CGFloat = 0
        var out: [(DSDonutSlice, CGFloat, CGFloat)] = []
        for slice in slices {
            let frac = CGFloat(max(0, slice.value) / total)
            let next = min(1.0, cursor + frac)
            out.append((slice, cursor, next))
            cursor = next
        }
        return out
    }
}

// MARK: - Segmented Storage Bar

struct DSSegmentedBarItem: Identifiable {
    let id: String
    let label: String
    let value: Double
    let valueText: String
    let color: Color
}

struct DSSegmentedStorageBar: View {
    let items: [DSSegmentedBarItem]
    let totalValue: Double
    var height: CGFloat = DS.Size.barHeightLG

    var body: some View {
        let safeTotal = max(totalValue, 0.0001)
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            GeometryReader { geo in
                HStack(spacing: 2.5) {
                    ForEach(items) { item in
                        let frac = max(0, min(1, item.value / safeTotal))
                        if frac > 0.012 {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [item.color, item.color.opacity(0.80)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: max(6, geo.size.width * CGFloat(frac) - 2.5))
                                .help("\(item.label): \(item.valueText)")
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(height: height)
            .padding(3)
            .background(RoundedRectangle(cornerRadius: DS.Radius.xs + 2, style: .continuous).fill(DS.Surface.track))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs + 2, style: .continuous))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Space.md) {
                    ForEach(items) { item in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(item.color)
                                .frame(width: 8, height: 8)
                            Text(item.label)
                                .font(DS.Font.captionStrong)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(item.valueText)
                                .font(DS.Font.caption.monospacedDigit())
                                .foregroundStyle(DS.Colors.textSecondary)
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
    }
}

// MARK: - Live Area Telemetry Chart

struct DSLiveAreaChart: View {
    let values: [Double]
    let maxValue: Double
    let color: Color
    var secondaryValues: [Double]? = nil
    var secondaryColor: Color = DS.Colors.brandSecondary

    var body: some View {
        GeometryReader { geo in
            let maxPrimary = values.max() ?? 0
            let maxSecondary = secondaryValues?.max() ?? 0
            let safeMax = max(maxValue, maxPrimary, maxSecondary, 0.001)

            ZStack {
                VStack {
                    Rectangle().fill(Color.white.opacity(0.10)).frame(height: 0.75)
                    Spacer()
                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.75)
                    Spacer()
                    Rectangle().fill(Color.white.opacity(0.10)).frame(height: 0.75)
                }

                drawSeries(values: values, safeMax: safeMax, size: geo.size, color: color)

                if let sec = secondaryValues, !sec.isEmpty {
                    drawSeries(values: sec, safeMax: safeMax, size: geo.size, color: secondaryColor)
                }
            }
        }
    }

    @ViewBuilder
    private func drawSeries(values: [Double], safeMax: Double, size: CGSize, color: Color) -> some View {
        if values.count >= 2 {
            let stepX = size.width / CGFloat(values.count - 1)
            ZStack {
                Path { path in
                    for (idx, val) in values.enumerated() {
                        let x = CGFloat(idx) * stepX
                        let y = size.height * (1 - CGFloat(min(val, safeMax) / safeMax))
                        if idx == 0 {
                            path.move(to: CGPoint(x: x, y: size.height))
                            path.addLine(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                    path.addLine(to: CGPoint(x: CGFloat(values.count - 1) * stepX, y: size.height))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.36), color.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    for (idx, val) in values.enumerated() {
                        let x = CGFloat(idx) * stepX
                        let y = size.height * (1 - CGFloat(min(val, safeMax) / safeMax))
                        if idx == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

// MARK: - Interactive 2D Visual Treemap

struct DSTreemapItem: Identifiable {
    let id: String
    let name: String
    let path: String
    let sizeBytes: Int64
    let isDir: Bool
    let color: Color
}

private struct TreemapTileLayout: Identifiable {
    let item: DSTreemapItem
    let rect: CGRect
    var id: String { item.id }
}

struct DSVisualTreemapView: View {
    let items: [DSTreemapItem]
    let onTapItem: (DSTreemapItem) -> Void
    @State private var hoveredID: String? = nil

    var body: some View {
        GeometryReader { geo in
            let layouts = computeTreemapLayout(
                items: Array(items.filter { $0.sizeBytes > 0 }.prefix(14)),
                bounds: CGRect(origin: .zero, size: geo.size)
            )

            ZStack(alignment: .topLeading) {
                ForEach(layouts) { tile in
                    let isHovering = hoveredID == tile.id
                    let insetRect = tile.rect.insetBy(dx: 2.5, dy: 2.5)
                    if insetRect.width > 6 && insetRect.height > 6 {
                        Button {
                            onTapItem(tile.item)
                        } label: {
                            ZStack(alignment: .topLeading) {
                                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                tile.item.color.opacity(isHovering ? 0.96 : 0.78),
                                                tile.item.color.opacity(isHovering ? 0.74 : 0.56)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                            .strokeBorder(Color.white.opacity(isHovering ? 0.75 : 0.25), lineWidth: isHovering ? 1.5 : 0.8)
                                    )

                                if insetRect.width > 64 && insetRect.height > 44 {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 4) {
                                            Image(systemName: tile.item.isDir ? "folder.fill" : "doc.fill")
                                                .font(.system(size: 11, weight: .semibold))
                                            Text(tile.item.name)
                                                .font(DS.Font.captionStrong)
                                                .lineLimit(1)
                                        }
                                        .foregroundStyle(.white)

                                        Text(DS.Format.bytes(tile.item.sizeBytes))
                                            .font(DS.Font.micro.monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.90))

                                        if insetRect.width > 120 && insetRect.height > 78 && tile.item.isDir {
                                            Spacer()
                                            HStack(spacing: 3) {
                                                Text("Click to inspect")
                                                Image(systemName: "arrow.right")
                                            }
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.78))
                                        }
                                    }
                                    .padding(DS.Space.xs + 1)
                                }
                            }
                            .frame(width: insetRect.width, height: insetRect.height)
                            .scaleEffect(isHovering ? 1.01 : 1.0)
                            .animation(DS.Motion.hover, value: isHovering)
                        }
                        .buttonStyle(.plain)
                        .position(x: insetRect.midX, y: insetRect.midY)
                        .onHover { h in hoveredID = h ? tile.id : nil }
                        .help("\(tile.item.name) · \(DS.Format.bytes(tile.item.sizeBytes))")
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
    }

    private func computeTreemapLayout(items: [DSTreemapItem], bounds: CGRect) -> [TreemapTileLayout] {
        guard !items.isEmpty, bounds.width > 4, bounds.height > 4 else { return [] }
        if items.count == 1 {
            return [TreemapTileLayout(item: items[0], rect: bounds)]
        }

        let total = items.reduce(Int64(0)) { $0 + $1.sizeBytes }
        guard total > 0 else { return [] }

        var acc: Int64 = 0
        var splitIndex = 1
        let half = total / 2
        for (idx, item) in items.enumerated() {
            acc += item.sizeBytes
            if acc >= half {
                splitIndex = max(1, min(items.count - 1, idx + 1))
                break
            }
        }

        let leftItems = Array(items[0..<splitIndex])
        let rightItems = Array(items[splitIndex..<items.count])
        let leftSum = leftItems.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let ratio = CGFloat(leftSum) / CGFloat(total)

        let rectA: CGRect
        let rectB: CGRect
        if bounds.width >= bounds.height {
            let wA = bounds.width * ratio
            rectA = CGRect(x: bounds.minX, y: bounds.minY, width: wA, height: bounds.height)
            rectB = CGRect(x: bounds.minX + wA, y: bounds.minY, width: bounds.width - wA, height: bounds.height)
        } else {
            let hA = bounds.height * ratio
            rectA = CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: hA)
            rectB = CGRect(x: bounds.minX, y: bounds.minY + hA, width: bounds.width, height: bounds.height - hA)
        }

        return computeTreemapLayout(items: leftItems, bounds: rectA)
            + computeTreemapLayout(items: rightItems, bounds: rectB)
    }
}
