import SwiftUI
import AppKit

struct SpaceLensView: View {
    @Environment(AppState.self) private var state
    @State private var pendingTrashPath: String?
    @State private var showTrashConfirm: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                DSPageHeader(
                    title: "Space Lens",
                    subtitle: "Interactive visual storage map — click any tile or folder to zoom in and uncover space hogs.",
                    icon: NavigationSection.spaceLens.icon,
                    accent: NavigationSection.spaceLens.accentColor
                ) {
                    HStack(spacing: DS.Space.xs) {
                        Button {
                            pickCustomFolder()
                        } label: {
                            Label("Choose Folder...", systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(DSSecondaryButtonStyle())
                        .disabled(state.isAnalyzing)

                        Button {
                            Task { await state.analyzePath(state.analyzeCurrentPath, pushHistory: false) }
                        } label: {
                            Label("Rescan", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.spaceLens.accentColor))
                        .disabled(state.isAnalyzing)
                    }
                }

                // Quick locations + interactive Breadcrumbs
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DS.Space.xs) {
                            if !state.analyzePathStack.isEmpty {
                                Button {
                                    Task { await state.analyzeNavigateBack() }
                                } label: {
                                    Label("Back", systemImage: "chevron.left")
                                }
                                .buttonStyle(DSSecondaryButtonStyle(compact: true))
                            }

                            quickLocationPill(title: "Mac Overview", icon: "macbook", path: nil)
                            quickLocationPill(title: "Home", icon: "house.fill", path: NSHomeDirectory())
                            quickLocationPill(title: "Applications", icon: "square.grid.2x2.fill", path: "/Applications")
                            quickLocationPill(title: "Downloads", icon: "arrow.down.circle.fill", path: "\(NSHomeDirectory())/Downloads")
                            quickLocationPill(title: "Library", icon: "books.vertical.fill", path: "\(NSHomeDirectory())/Library")
                            quickLocationPill(title: "Volumes", icon: "externaldrive.fill", path: "/Volumes")
                        }
                    }

                    if let currentPath = state.analyzeCurrentPath {
                        breadcrumbBar(for: currentPath)
                    }
                }

                if let error = state.analyzeError {
                    DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.danger) {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(DS.Colors.danger)
                    }
                }

                if state.isAnalyzing {
                    DSTokenCard(padding: DS.Space.xxl, accentGlow: NavigationSection.spaceLens.accentColor) {
                        DSScanRadarPulse(
                            accent: NavigationSection.spaceLens.accentColor,
                            icon: "chart.pie.fill",
                            title: "Mapping Disk Usage...",
                            subtitle: "Measuring \(state.analyzeCurrentPath ?? "Mac storage overview") with Mole's fast disk analyzer",
                            mascotPose: .peeking
                        )
                    }
                } else if let response = state.analyzeResponse {
                    analysisContent(response)
                } else {
                    DSTokenCard(padding: DS.Space.xxl, accentGlow: NavigationSection.spaceLens.accentColor) {
                        VStack(spacing: DS.Space.sm) {
                            DSMolerMascotView(
                                pose: .peeking,
                                size: 108,
                                accent: NavigationSection.spaceLens.accentColor,
                                animated: true
                            )
                            Text("Explore Your Storage Visually")
                                .font(DS.Font.sectionTitle)
                            Text("Pick any folder above to render an interactive 2D storage treemap.")
                                .font(DS.Font.body)
                                .foregroundStyle(DS.Colors.textSecondary)
                            Button("Scan Home Folder") {
                                Task { await state.analyzePath(NSHomeDirectory(), pushHistory: false) }
                            }
                            .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.spaceLens.accentColor))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(DS.Space.page)
        }
        .task {
            if state.analyzeResponse == nil && !state.isAnalyzing {
                await state.analyzePath(NSHomeDirectory(), pushHistory: false)
            }
        }
        .confirmationDialog(
            "Move Item to Trash?",
            isPresented: $showTrashConfirm,
            titleVisibility: .visible
        ) {
            Button("Move to Trash", role: .destructive) {
                if let path = pendingTrashPath {
                    Task { await state.trashAnalyzedPath(path) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let path = pendingTrashPath {
                Text("\"\(URL(fileURLWithPath: path).lastPathComponent)\" will be moved safely to your Mac's Trash.")
            }
        }
    }

    private func breadcrumbBar(for path: String) -> some View {
        let components = URL(fileURLWithPath: path).pathComponents.filter { $0 != "/" }
        var running = ""
        let crumbs: [(name: String, fullPath: String)] = components.map { part in
            running += "/" + part
            return (part, running)
        }

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                Button {
                    Task { await state.analyzePath(nil, pushHistory: true) }
                } label: {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(DS.Colors.textSecondary)
                }
                .buttonStyle(.plain)

                ForEach(Array(crumbs.enumerated()), id: \.offset) { idx, crumb in
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(DS.Colors.textMuted)
                    Button {
                        if crumb.fullPath != path {
                            Task { await state.analyzePath(crumb.fullPath, pushHistory: true) }
                        }
                    } label: {
                        Text(crumb.name)
                            .font(idx == crumbs.count - 1 ? DS.Font.captionStrong : DS.Font.caption)
                            .foregroundStyle(idx == crumbs.count - 1 ? NavigationSection.spaceLens.accentColor : DS.Colors.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DS.Space.sm)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(DS.Surface.card))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.sm).strokeBorder(DS.Surface.borderSubtle))
        }
    }

    private func quickLocationPill(title: String, icon: String, path: String?) -> some View {
        let isActive = state.analyzeCurrentPath == path
        return Button {
            Task { await state.analyzePath(path, pushHistory: true) }
        } label: {
            Label(title, systemImage: icon)
                .font(DS.Font.captionStrong)
                .padding(.horizontal, DS.Space.sm)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(
                        isActive
                            ? NavigationSection.spaceLens.accentColor.opacity(0.20)
                            : DS.Surface.track
                    )
                )
                .overlay(
                    Capsule().strokeBorder(
                        isActive ? NavigationSection.spaceLens.accentColor.opacity(0.35) : .clear,
                        lineWidth: 1
                    )
                )
                .foregroundStyle(isActive ? NavigationSection.spaceLens.accentColor : DS.Colors.textPrimary)
        }
        .buttonStyle(.plain)
        .disabled(state.isAnalyzing)
    }

    private func analysisContent(_ response: AnalyzeResponse) -> some View {
        let entries = (response.entries ?? []).sorted { $0.size > $1.size }
        let totalBytes = max(1, response.totalSize ?? entries.reduce(0) { $0 + $1.size })
        let largeFiles = (response.largeFiles ?? []).sorted { $0.size > $1.size }

        let treemapItems: [DSTreemapItem] = entries.enumerated().map { idx, entry in
            DSTreemapItem(
                id: entry.id,
                name: entry.name,
                path: entry.path,
                sizeBytes: entry.size,
                isDir: entry.isDir,
                color: DS.Colors.chartColor(at: idx)
            )
        }

        return VStack(alignment: .leading, spacing: DS.Space.lg) {
            // Interactive 2D Visual Treemap Stage
            DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.spaceLens.accentColor) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Visual Space Map")
                                .font(DS.Font.sectionTitle)
                            Text(
                                (response.totalFiles ?? 0) > 0
                                    ? "\((response.totalFiles ?? 0).formatted()) files · Click any colored folder tile to drill inside"
                                    : "Click any colored folder tile to drill inside"
                            )
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)
                        }
                        Spacer()
                        Text(DS.Format.bytes(totalBytes))
                            .font(DS.Font.displayMetric)
                            .monospacedDigit()
                            .foregroundStyle(NavigationSection.spaceLens.accentColor)
                    }

                    if !treemapItems.isEmpty {
                        DSVisualTreemapView(items: treemapItems) { tapped in
                            if tapped.isDir {
                                Task { await state.analyzePath(tapped.path, pushHistory: true) }
                            } else {
                                state.revealInFinder(tapped.path)
                            }
                        }
                        .frame(height: 256)
                    }
                }
            }

            // Detailed Folders & Items
            DSTokenCard(padding: DS.Space.md) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        Label("Folders & Items", systemImage: "folder.fill")
                            .font(DS.Font.sectionTitle)
                        Spacer()
                        DSStatusPill(text: "\(entries.count) items", color: NavigationSection.spaceLens.accentColor)
                    }

                    if entries.isEmpty {
                        Text("This folder is empty.")
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Colors.textSecondary)
                            .padding(.vertical, DS.Space.md)
                    } else {
                        LazyVStack(spacing: DS.Space.xs) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                                entryRow(entry, totalBytes: totalBytes, color: DS.Colors.chartColor(at: idx))
                            }
                        }
                    }
                }
            }

            // Largest Files Spotlight
            if !largeFiles.isEmpty {
                DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.warning) {
                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        HStack {
                            Label("Largest Files Spotlight", systemImage: "doc.badge.ellipsis")
                                .font(DS.Font.sectionTitle)
                                .foregroundStyle(DS.Colors.warning)
                            Spacer()
                            DSStatusPill(text: "Top \(min(15, largeFiles.count))", color: DS.Colors.warning)
                        }
                        let maxFile = max(1, largeFiles.first?.size ?? 1)
                        LazyVStack(spacing: DS.Space.xs) {
                            ForEach(largeFiles.prefix(15)) { file in
                                HStack(spacing: DS.Space.sm) {
                                    AppIconView(path: file.path, size: 24)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(file.name)
                                            .font(DS.Font.bodyStrong)
                                            .lineLimit(1)
                                        Text(ConfigManager.compactTilde(file.path))
                                            .font(DS.Font.monoSmall)
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer()
                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(DS.Surface.track)
                                            Capsule()
                                                .fill(DS.Colors.warning)
                                                .frame(width: max(4, geo.size.width * CGFloat(Double(file.size) / Double(maxFile))))
                                        }
                                    }
                                    .frame(width: 72, height: 5)

                                    Text(DS.Format.bytes(file.size))
                                        .font(DS.Font.captionStrong.monospacedDigit())
                                        .foregroundStyle(DS.Colors.warning)
                                        .frame(minWidth: 68, alignment: .trailing)

                                    Button { state.revealInFinder(file.path) } label: {
                                        Image(systemName: "folder")
                                    }
                                    .buttonStyle(.borderless)

                                    Button {
                                        pendingTrashPath = file.path
                                        showTrashConfirm = true
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(DS.Colors.danger)
                                    }
                                    .buttonStyle(.borderless)
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
            }
        }
    }

    private func entryRow(_ entry: AnalyzeEntry, totalBytes: Int64, color: Color) -> some View {
        let pct = Double(entry.size) / Double(totalBytes)
        return HStack(spacing: DS.Space.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.xs, style: .continuous)
                    .fill(color.opacity(0.16))
                    .frame(width: 28, height: 28)
                Image(systemName: entry.isDir ? "folder.fill" : "doc.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.name)
                        .font(DS.Font.bodyStrong)
                        .lineLimit(1)
                    Spacer()
                    Text(String(format: "%.1f%%", pct * 100))
                        .font(DS.Font.micro.monospacedDigit())
                        .foregroundStyle(DS.Colors.textSecondary)
                    Text(DS.Format.bytes(entry.size))
                        .font(DS.Font.bodyStrong.monospacedDigit())
                        .frame(minWidth: 74, alignment: .trailing)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(DS.Surface.track)
                        Capsule()
                            .fill(color)
                            .frame(width: max(3, geo.size.width * CGFloat(min(1, pct))))
                    }
                }
                .frame(height: DS.Size.barHeightSM)
            }

            HStack(spacing: DS.Space.xs) {
                Button { state.revealInFinder(entry.path) } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.borderless)

                Button {
                    pendingTrashPath = entry.path
                    showTrashConfirm = true
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(DS.Colors.danger)
                }
                .buttonStyle(.borderless)

                if entry.isDir {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DS.Colors.textMuted)
                }
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, DS.Space.xs)
        .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(DS.Surface.hoverFill))
        .contentShape(Rectangle())
        .onTapGesture {
            if entry.isDir {
                Task { await state.analyzePath(entry.path, pushHistory: true) }
            }
        }
    }

    private func pickCustomFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder to visualize disk usage"
        if panel.runModal() == .OK, let url = panel.url {
            Task { await state.analyzePath(url.path, pushHistory: true) }
        }
    }
}
