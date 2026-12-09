import SwiftUI

struct LiveConsoleDrawer: View {
    let title: String
    let lines: [String]
    let isRunning: Bool
    @State private var isExpanded: Bool = false

    var body: some View {
        DSTokenCard(padding: DS.Space.sm) {
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                Button {
                    withAnimation(DS.Motion.smooth) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: DS.Space.xs) {
                        Image(systemName: "terminal.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DS.Colors.textSecondary)
                        Text(title)
                            .font(DS.Font.captionStrong)
                            .foregroundStyle(DS.Colors.textPrimary)
                        if isRunning {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Spacer()
                        if let last = lines.last, !isExpanded {
                            Text(last)
                                .font(DS.Font.monoSmall)
                                .foregroundStyle(DS.Colors.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: 360, alignment: .trailing)
                        }
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 3) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                                    Text(line)
                                        .font(DS.Font.mono)
                                        .foregroundStyle(DS.Colors.textSecondary)
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .id(idx)
                                }
                            }
                            .padding(DS.Space.sm)
                        }
                        .frame(height: 176)
                        .background(
                            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                .fill(DS.Surface.inset)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                .strokeBorder(DS.Surface.borderSubtle, lineWidth: 1)
                        )
                        .onChange(of: lines.count) { _, newCount in
                            if newCount > 0 {
                                proxy.scrollTo(newCount - 1, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }
}
