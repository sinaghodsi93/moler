import SwiftUI
import AppKit

// MARK: - 3D Moler Mascot Component

enum MolerMascotPose {
    case appIcon   // Masked macOS squircle icon
    case sweeping  // 3D Moler with glowing cleaning brush
    case peeking   // 3D Moler with goggles peeking out of portal ring

    fileprivate var resourceName: (String, String) {
        switch self {
        case .appIcon: return ("MolerIcon3D", "png")
        case .sweeping: return ("MolerSweep3D", "jpg")
        case .peeking: return ("MolerPeek3D", "jpg")
        }
    }
}

struct DSMolerMascotView: View {
    let pose: MolerMascotPose
    var size: CGFloat = 92
    var accent: Color = DS.Colors.brandSecondary
    var animated: Bool = false
    @State private var floatUp = false

    var body: some View {
        let (name, ext) = pose.resourceName
        Group {
            if let path = Bundle.main.path(forResource: name, ofType: ext),
               let img = NSImage(contentsOfFile: path) {
                if pose == .appIcon {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: size, height: size)
                } else {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.35), accent.opacity(0.45)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                        .shadow(color: accent.opacity(0.32), radius: 14, y: 6)
                }
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .fill(DS.Colors.heroGradient)
                        .frame(width: size, height: size)
                    Image(systemName: "sparkles")
                        .font(.system(size: size * 0.4, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .offset(y: animated && floatUp ? -5 : 0)
        .animation(
            animated ? .easeInOut(duration: 1.8).repeatForever(autoreverses: true) : .default,
            value: floatUp
        )
        .onAppear {
            if animated { floatUp = true }
        }
    }
}

// MARK: - Core Tokenized Card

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
                                    colors: [glow.opacity(0.14), glow.opacity(0.03), .clear],
                                    center: .topLeading,
                                    startRadius: 10,
                                    endRadius: 340
                                )
                            )
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .strokeBorder(
                        interactive && isHovering
                            ? (accentGlow.map { DS.Surface.borderAccent($0, opacity: 0.42) } ?? DS.Surface.borderMedium)
                            : (accentGlow.map { DS.Surface.borderAccent($0, opacity: 0.20) } ?? DS.Surface.borderSubtle),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: Color.black.opacity(interactive && isHovering ? 0.10 : 0.04),
                radius: interactive && isHovering ? 12 : 6,
                y: interactive && isHovering ? 4 : 2
            )
            .animation(DS.Motion.hover, value: isHovering)
            .onHover { hovering in
                if interactive { isHovering = hovering }
            }
    }
}

// MARK: - Consistent Section Header & Step Flow Ribbon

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
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.24), accent.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: DS.Size.iconBadgeLG, height: DS.Size.iconBadgeLG)
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .strokeBorder(accent.opacity(0.28), lineWidth: 1)
                    .frame(width: DS.Size.iconBadgeLG, height: DS.Size.iconBadgeLG)
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(DS.Font.pageTitle)
                    .foregroundStyle(DS.Colors.textPrimary)
                Text(subtitle)
                    .font(DS.Font.body)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: DS.Space.md)

            trailing()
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
    let currentStep: Int // 0-based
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
                        if isDone {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            Image(systemName: step.icon)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(isActive ? .white : DS.Colors.textSecondary)
                        }
                    }

                    Text(step.title)
                        .font(isActive ? DS.Font.captionStrong : DS.Font.caption)
                        .foregroundStyle(isActive || isDone ? DS.Colors.textPrimary : DS.Colors.textSecondary)
                }

                if idx < steps.count - 1 {
                    Rectangle()
                        .fill(idx < currentStep ? DS.Colors.success.opacity(0.6) : DS.Surface.borderSubtle)
                        .frame(height: 1.5)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, DS.Space.md)
        .padding(.vertical, DS.Space.sm)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .fill(DS.Surface.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .strokeBorder(DS.Surface.borderSubtle, lineWidth: 1)
        )
    }
}

// MARK: - Buttons & Pills

struct DSPrimaryButtonStyle: ButtonStyle {
    let tint: Color
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? DS.Font.captionStrong : DS.Font.bodyStrong)
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? DS.Space.sm : DS.Space.lg)
            .padding(.vertical, compact ? DS.Space.xs : 10)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.84)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: tint.opacity(0.32), radius: 8, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(DS.Motion.hover, value: configuration.isPressed)
    }
}

struct DSSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? DS.Font.captionStrong : DS.Font.bodyStrong)
            .foregroundStyle(DS.Colors.textPrimary)
            .padding(.horizontal, compact ? DS.Space.sm : DS.Space.md)
            .padding(.vertical, compact ? DS.Space.xs : 9)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                    .fill(DS.Surface.cardElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                    .strokeBorder(DS.Surface.borderMedium, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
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
        }
        .padding(.horizontal, DS.Space.xs + 1)
        .padding(.vertical, DS.Space.xxs)
        .background(color.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.75))
        .foregroundStyle(color)
    }
}

// MARK: - Visual Gauges & Radar Scan Pulse

struct DSVisualRingGauge: View {
    let progress: Double
    let color: Color
    var secondaryColor: Color? = nil
    var lineWidth: CGFloat = 12
    let valueText: String
    let labelText: String
    var size: CGFloat = 126

    var body: some View {
        let clamped = max(0.02, min(1.0, progress))
        let endColor = secondaryColor ?? color

        ZStack {
            Circle()
                .fill(color.opacity(0.06))
                .padding(lineWidth * 0.6)

            Circle()
                .stroke(DS.Surface.track, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.75), endColor, color],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * clamped)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.35), radius: 6)
                .animation(DS.Motion.gauge, value: clamped)

            VStack(spacing: 2) {
                Text(valueText)
                    .font(.system(size: size * 0.26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.textPrimary)
                Text(labelText)
                    .font(DS.Font.captionStrong)
                    .foregroundStyle(color)
            }
        }
        .frame(width: size, height: size)
    }
}

struct DSScanRadarPulse: View {
    let accent: Color
    let icon: String
    let title: String
    let subtitle: String
    var mascotPose: MolerMascotPose? = .sweeping
    @State private var pulse = false

    var body: some View {
        VStack(spacing: DS.Space.lg) {
            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(accent.opacity(pulse ? 0.0 : 0.38), lineWidth: 2)
                        .frame(width: 84 + CGFloat(ring) * 32, height: 84 + CGFloat(ring) * 32)
                        .scaleEffect(pulse ? 1.42 : 0.88)
                        .animation(
                            .easeOut(duration: 1.8)
                                .repeatForever(autoreverses: false)
                                .delay(Double(ring) * 0.45),
                            value: pulse
                        )
                }

                if let pose = mascotPose {
                    DSMolerMascotView(pose: pose, size: 88, accent: accent, animated: true)
                } else {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [accent, accent.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 64, height: 64)
                        .shadow(color: accent.opacity(0.40), radius: 14, y: 4)

                    Image(systemName: icon)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 158, height: 158)

            VStack(spacing: DS.Space.xxs) {
                Text(title)
                    .font(DS.Font.sectionTitle)
                Text(subtitle)
                    .font(DS.Font.caption)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Space.lg)
        .onAppear { pulse = true }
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
    var onSelect: ((String?) -> Void)? = nil
    @State private var hoveredID: String? = nil

    var body: some View {
        let total = max(slices.reduce(0) { $0 + max(0, $1.value) }, 0.0001)
        let ranges = computeRanges(total: total)

        HStack(spacing: DS.Space.xl) {
            ZStack {
                Circle()
                    .stroke(DS.Surface.track, lineWidth: 20)

                ForEach(ranges, id: \.slice.id) { item in
                    let isHighlighted = (selectedID == item.slice.id) || (hoveredID == item.slice.id)
                    let dimmed = (selectedID != nil && selectedID != item.slice.id)

                    Circle()
                        .trim(from: item.start, to: max(item.start + 0.004, item.end - 0.006))
                        .stroke(
                            item.slice.color.opacity(dimmed ? 0.30 : 1.0),
                            style: StrokeStyle(lineWidth: isHighlighted ? 25 : 20, lineCap: .butt)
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
                        Text(active.label)
                            .font(DS.Font.micro)
                            .foregroundStyle(DS.Colors.textSecondary)
                            .lineLimit(1)
                            .frame(maxWidth: 100)
                    } else {
                        Text(centerTitle)
                            .font(DS.Font.metricMedium)
                            .monospacedDigit()
                        Text(centerSubtitle)
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                }
            }
            .frame(width: 158, height: 158)

            // Interactive visual legend
            VStack(alignment: .leading, spacing: DS.Space.xs) {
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
                                .frame(width: 10, height: 10)
                            Text(slice.label)
                                .font(isSelected ? DS.Font.captionStrong : DS.Font.caption)
                                .foregroundStyle(DS.Colors.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: DS.Space.sm)
                            Text(slice.valueText)
                                .font(DS.Font.captionStrong.monospacedDigit())
                                .foregroundStyle(DS.Colors.textPrimary)
                            Text(String(format: "%.0f%%", pct))
                                .font(DS.Font.micro.monospacedDigit())
                                .foregroundStyle(DS.Colors.textSecondary)
                                .frame(width: 32, alignment: .trailing)
                        }
                        .padding(.horizontal, DS.Space.xs)
                        .padding(.vertical, DS.Space.xxs)
                        .background(
                            RoundedRectangle(cornerRadius: DS.Radius.xs, style: .continuous)
                                .fill(isSelected ? slice.color.opacity(0.14) : (hoveredID == slice.id ? DS.Surface.hoverFill : .clear))
                        )
                    }
                    .buttonStyle(.plain)
                    .onHover { h in hoveredID = h ? slice.id : nil }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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

// MARK: - Segmented Visual Storage Bar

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
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.xs + 2, style: .continuous)
                    .fill(DS.Surface.track)
            )

            // Compact inline legend
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Space.md) {
                    ForEach(items) { item in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(item.color)
                                .frame(width: 8, height: 8)
                            Text(item.label)
                                .font(DS.Font.captionStrong)
                                .foregroundStyle(DS.Colors.textPrimary)
                            Text(item.valueText)
                                .font(DS.Font.caption.monospacedDigit())
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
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
                // Subtle horizontal reference gridlines
                VStack {
                    Divider().opacity(0.35)
                    Spacer()
                    Divider().opacity(0.25)
                    Spacer()
                    Divider().opacity(0.35)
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
                        colors: [color.opacity(0.30), color.opacity(0.02)],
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

// MARK: - True 2D Interactive Visual Treemap (for Space Lens)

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
                                                tile.item.color.opacity(isHovering ? 0.96 : 0.82),
                                                tile.item.color.opacity(isHovering ? 0.78 : 0.62)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                            .strokeBorder(Color.white.opacity(isHovering ? 0.65 : 0.20), lineWidth: isHovering ? 1.5 : 0.8)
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
                                            .foregroundStyle(.white.opacity(0.88))

                                        if insetRect.width > 120 && insetRect.height > 78 && tile.item.isDir {
                                            Spacer()
                                            HStack(spacing: 3) {
                                                Text("Click to inspect")
                                                Image(systemName: "arrow.right")
                                            }
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.75))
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
    }

    /// Recursive binary-slice treemap that produces balanced, clean visual proportions.
    private func computeTreemapLayout(items: [DSTreemapItem], bounds: CGRect) -> [TreemapTileLayout] {
        guard !items.isEmpty, bounds.width > 4, bounds.height > 4 else { return [] }
        if items.count == 1 {
            return [TreemapTileLayout(item: items[0], rect: bounds)]
        }

        let total = items.reduce(Int64(0)) { $0 + $1.sizeBytes }
        guard total > 0 else { return [] }

        // Split items into two balanced halves by cumulative weight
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
