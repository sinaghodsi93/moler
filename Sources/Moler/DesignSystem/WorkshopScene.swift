import SwiftUI

/// A single decoded still, with native controls in the quiet part of the composition.
struct WorkshopScene<Actions: View, Footer: View>: View {
    let section: NavigationSection
    let headline: String
    let explanation: String
    let tip: String
    @ViewBuilder var actions: () -> Actions
    @ViewBuilder var footer: () -> Footer

    @State private var showTip = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var artwork: String {
        switch section {
        case .spaceLens: return "Observatory"
        case .systemJunk: return "SortingRoom"
        default: return "Workshop"
        }
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let inset = min(60, width * 0.055)
            let sceneHeight = max(1, min(geo.size.height - 135, width * 0.61))
            let sceneWidth = min(width, sceneHeight * 2.12)
            let ink = Color(red: 0.023, green: 0.043, blue: 0.09)
            ZStack(alignment: .topLeading) {
                ink.ignoresSafeArea()
                if let image = DSAssetCache.shared.scene(named: artwork) {
                    Image(nsImage: image)
                        .resizable().interpolation(.high).scaledToFill()
                        .frame(width: sceneWidth, height: sceneHeight, alignment: .top)
                        .clipped()
                        .overlay(LinearGradient(stops: [
                            .init(color: ink, location: 0),
                            .init(color: ink.opacity(0.74), location: 0.39),
                            .init(color: .clear, location: 0.60)
                        ], startPoint: .leading, endPoint: .trailing))
                        .overlay(LinearGradient(stops: [
                            .init(color: .clear, location: 0.66),
                            .init(color: ink.opacity(0.55), location: 0.86),
                            .init(color: ink, location: 1)
                        ], startPoint: .top, endPoint: .bottom))
                        .frame(width: width, alignment: .trailing)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Label(section.rawValue, systemImage: section.icon)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(section.accentColor)
                    Spacer()
                    VStack(alignment: .leading, spacing: 18) {
                        Text(headline)
                            .font(.system(size: min(56, width * 0.062), weight: .bold, design: .rounded))
                            .tracking(-1.6).foregroundStyle(.white).fixedSize()
                        Text(explanation).font(.system(size: 15)).lineSpacing(4)
                            .foregroundStyle(Color.white.opacity(0.84))
                            .frame(width: min(350, width * 0.425), alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        actions().padding(.top, 5)
                    }
                    Spacer()
                    footer()
                }
                .padding(.horizontal, inset)
                .padding(.top, 42)
                .padding(.bottom, 26)
                Button {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.28)) { showTip.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: showTip ? "xmark" : "lightbulb.fill")
                            .foregroundStyle(.yellow)
                        Text(showTip ? tip : "Moler tip")
                            .font(DS.Font.captionStrong).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 9).padding(.horizontal, 14)
                    .background(ink.opacity(0.92), in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.23)))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: width * 0.37, alignment: .trailing)
                .frame(width: width - inset, height: sceneHeight * 0.89, alignment: .bottomTrailing)
            }.clipped()
        }.ignoresSafeArea(.container, edges: .top)
    }
}
