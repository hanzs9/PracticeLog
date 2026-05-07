import SwiftData
import SwiftUI
import UIKit

@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, UIImage>()
    private var repairsInProgress = Set<UUID>()

    private init() {
        cache.countLimit = 160
        cache.totalCostLimit = 48 * 1024 * 1024
    }

    func image(for path: String) -> UIImage? {
        cache.object(forKey: path as NSString)
    }

    func insert(_ image: UIImage, for path: String) {
        let pixels = Int(image.size.width * image.scale * image.size.height * image.scale)
        cache.setObject(image, forKey: path as NSString, cost: max(pixels * 4, 1))
    }

    func beginRepair(for id: UUID) -> Bool {
        guard !repairsInProgress.contains(id) else { return false }
        repairsInProgress.insert(id)
        return true
    }

    func endRepair(for id: UUID) {
        repairsInProgress.remove(id)
    }
}

actor ThumbnailRepairGate {
    static let shared = ThumbnailRepairGate()
    private var active = 0
    private let limit = 2

    func waitForSlot() async {
        while active >= limit {
            try? await Task.sleep(for: .milliseconds(120))
        }
        active += 1
    }

    func releaseSlot() {
        active = max(active - 1, 0)
    }
}

enum VideoFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case best = "最佳"

    var id: String { rawValue }
}

enum VideoSort: String, CaseIterable, Identifiable {
    case newest = "最新"
    case oldest = "最早"
    case longest = "时长"
    case largest = "大小"

    var id: String { rawValue }
}

struct VideoLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PracticeVideo.recordedAt, order: .reverse) private var videos: [PracticeVideo]
    @State private var filter: VideoFilter = .all
    @State private var sort: VideoSort = .newest
    @State private var isSelecting = false
    @State private var selectedIDs = Set<UUID>()
    @State private var confirmDelete = false
    @State private var searchText = ""
    @State private var viewingVideo: PracticeVideo?

    private var displayedVideos: [PracticeVideo] {
        var result = videos
        if filter == .best {
            result = result.filter(\.isBestTake)
        }
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).localizedLowercase
            result = result.filter {
                let piece = AppFormatters.pieceDisplayName($0.pieceNameSnapshot).localizedLowercase
                guard !piece.contains(query) else { return true }
                return AppFormatters.day.string(from: $0.recordedAt).localizedLowercase.contains(query)
            }
        }

        switch sort {
        case .newest:
            result.sort { $0.recordedAt > $1.recordedAt }
        case .oldest:
            result.sort { $0.recordedAt < $1.recordedAt }
        case .longest:
            result.sort { $0.durationSeconds > $1.durationSeconds }
        case .largest:
            result.sort { $0.fileSizeBytes > $1.fileSizeBytes }
        }
        return result
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = VideoGridLayout(width: proxy.size.width, safeArea: proxy.safeAreaInsets)
            let displayed = displayedVideos

            ZStack {
                background
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 12) {
                        if !isSelecting {
                            libraryHeader(videoCount: displayed.count)
                                .padding(.top, AppLayout.pageTopPadding)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        } else {
                            Color.clear
                                .frame(height: selectionHeaderHeight(topInset: proxy.safeAreaInsets.top))
                        }

                        if displayed.isEmpty {
                            emptyState
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: max(proxy.size.height * 0.62, 420))
                        } else {
                            LazyVGrid(columns: layout.columns, spacing: layout.itemSpacing) {
                                ForEach(displayed) { video in
                                    VideoTile(
                                        video: video,
                                        tileWidth: layout.tileWidth,
                                        isSelecting: isSelecting,
                                        isSelected: selectedIDs.contains(video.id),
                                        toggleSelection: { toggle(video) },
                                        beginSelection: { toggle(video) },
                                        openVideo: { viewingVideo = video }
                                    )
                                }
                            }
                            .padding(.bottom, layout.bottomContentInset)
                        }
                    }
                    .padding(.horizontal, layout.horizontalPadding)
                }
                .scrollIndicators(.hidden)

                if isSelecting {
                    selectionHeader(displayedVideos: displayed)
                        .padding(.horizontal, layout.horizontalPadding)
                        .padding(.top, selectionHeaderTopPadding(topInset: proxy.safeAreaInsets.top))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if confirmDelete {
                    BatchDeleteDialog(
                        count: selectedIDs.count,
                        cancel: { confirmDelete = false },
                        delete: {
                            confirmDelete = false
                            deleteSelected()
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(10)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(
            isPresented: Binding(
                get: { viewingVideo != nil },
                set: { if !$0 { viewingVideo = nil } }
            )
        ) {
            if let viewingVideo {
                VideoDetailView(video: viewingVideo)
            }
        }
        .animation(.smooth, value: isSelecting)
        .animation(.smooth, value: videos.count)
        .animation(.smooth, value: confirmDelete)
    }

    private var background: some View {
        AppTheme.sereneBackground
    }

    private func selectionHeaderTopPadding(topInset: CGFloat) -> CGFloat {
        max(topInset - 18, 8)
    }

    private func selectionHeaderHeight(topInset: CGFloat) -> CGFloat {
        selectionHeaderTopPadding(topInset: topInset) + 56
    }

    private func libraryHeader(videoCount: Int) -> some View {
        VStack(spacing: 14) {
            PageHeader(title: "视频库", subtitle: "\(videoCount) 个视频 · \(filter.rawValue) · \(sort.rawValue)") {
                HStack(spacing: 10) {
                Menu {
                    Picker("筛选", selection: $filter) {
                        ForEach(VideoFilter.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    Picker("排序", selection: $sort) {
                        ForEach(VideoSort.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 42, height: 42)
                }
                .buttonStyle(PressableButtonStyle())
                .foregroundStyle(AppTheme.primary)
                .background(AppTheme.card, in: Circle())
                .overlay {
                    Circle().stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
                }

                Button {
                    isSelecting = true
                    selectedIDs.removeAll()
                } label: {
                    Text("选择")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                        .frame(height: 42)
                        .padding(.horizontal, 16)
                        .background(AppTheme.card, in: Capsule())
                        .overlay {
                            Capsule().stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
                        }
                }
                .buttonStyle(PressableButtonStyle())
                }
            }

            searchBar

            HStack(spacing: 10) {
                filterChip("全部", isSelected: filter == .all) { filter = .all }
                filterChip("最佳", isSelected: filter == .best) { filter = .best }
                Menu {
                    Picker("排序", selection: $sort) {
                        ForEach(VideoSort.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(sort.rawValue)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.bold))
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.onSurfaceVariant)
                    .padding(.horizontal, 15)
                    .frame(height: 34)
                    .background(AppTheme.card, in: Capsule())
                    .overlay {
                        Capsule().stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                Spacer()
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.outline)
            TextField("搜索曲目、日期", text: $searchText)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
        .font(.body)
        .padding(.horizontal, 16)
        .frame(height: 54)
        .background(AppTheme.card, in: Capsule())
        .overlay {
            Capsule().stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
        }
        .shadow(color: AppTheme.primary.opacity(0.05), radius: 14, x: 0, y: 8)
    }

    private func filterChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            AppChip(title: title, isSelected: isSelected)
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func selectionHeader(displayedVideos: [PracticeVideo]) -> some View {
        let visibleIDs = Set(displayedVideos.map(\.id))
        let hasVisibleVideos = !displayedVideos.isEmpty
        let allVisibleSelected = hasVisibleVideos && visibleIDs.isSubset(of: selectedIDs)

        return HStack(spacing: 12) {
            Button {
                selectedIDs.removeAll()
                isSelecting = false
            } label: {
                Text("取消")
                    .font(.headline)
                    .frame(minWidth: 56, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .foregroundStyle(AppTheme.primary)

            Button {
                if allVisibleSelected {
                    selectedIDs.subtract(visibleIDs)
                } else {
                    selectedIDs.formUnion(visibleIDs)
                }
            } label: {
                Text(allVisibleSelected ? "取消全选" : "全选")
                    .font(.headline)
                    .frame(minHeight: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .foregroundStyle(hasVisibleVideos ? AppTheme.primary : AppTheme.onSurfaceVariant)
            .disabled(!hasVisibleVideos)

            Text("已选 \(selectedIDs.count)")
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity)

            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Label("删除", systemImage: "trash")
                    .font(.headline)
                    .padding(.horizontal, 13)
                    .frame(height: 38)
                    .contentShape(Capsule())
                    .background(selectedIDs.isEmpty ? AppTheme.surfaceLow : AppTheme.errorContainer, in: Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(selectedIDs.isEmpty)
            .foregroundStyle(selectedIDs.isEmpty ? AppTheme.onSurfaceVariant : AppTheme.error)
        }
        .padding(.leading, 2)
        .padding(.trailing, 4)
        .frame(height: 44)
        .padding(.horizontal, 8)
        .background(AppTheme.card, in: Capsule())
        .overlay {
            Capsule().stroke(AppTheme.outline.opacity(0.85), lineWidth: 1)
        }
        .shadow(color: AppTheme.primary.opacity(0.08), radius: 16, x: 0, y: 8)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "video")
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(AppTheme.primary)
                .frame(width: 74, height: 74)
                .background(AppTheme.primaryContainer, in: Circle())
            Text("还没有练习视频")
                .font(.title3.bold())
            Text("录一段视频，复盘素材会出现在这里。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
        }
    }

    private func toggle(_ video: PracticeVideo) {
        if !isSelecting {
            isSelecting = true
        }

        if selectedIDs.contains(video.id) {
            selectedIDs.remove(video.id)
        } else {
            selectedIDs.insert(video.id)
        }
    }

    private func deleteSelected() {
        let targets = videos.filter { selectedIDs.contains($0.id) }
        for video in targets {
            VideoFileService.deleteVideo(video)
            modelContext.delete(video)
        }
        selectedIDs.removeAll()
        isSelecting = false
        try? modelContext.save()
    }
}

private struct VideoGridLayout {
    let horizontalPadding: CGFloat
    let itemSpacing: CGFloat
    let columnCount: Int
    let tileWidth: CGFloat
    let bottomContentInset: CGFloat
    let columns: [GridItem]

    init(width: CGFloat, safeArea: EdgeInsets) {
        horizontalPadding = width >= 424 ? 18 : 14
        itemSpacing = width >= 424 ? 10 : 8
        columnCount = width < 370 ? 2 : 3

        let availableWidth = width - horizontalPadding * 2 - itemSpacing * CGFloat(columnCount - 1)
        let computedTileWidth = floor(availableWidth / CGFloat(columnCount))
        tileWidth = max(computedTileWidth, 108)
        bottomContentInset = max(124, safeArea.bottom + 104)
        columns = Array(repeating: GridItem(.fixed(tileWidth), spacing: itemSpacing), count: columnCount)
    }
}

struct VideoTile: View {
    let video: PracticeVideo
    let tileWidth: CGFloat
    let isSelecting: Bool
    let isSelected: Bool
    let toggleSelection: () -> Void
    let beginSelection: () -> Void
    let openVideo: () -> Void
    @State private var longPressTriggered = false

    var body: some View {
        tile
            .onTapGesture {
                if isSelecting {
                    toggleSelection()
                } else if !longPressTriggered {
                    openVideo()
                }
            }
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.38, maximumDistance: 12)
                    .onEnded { _ in
                        guard !isSelecting else { return }
                        longPressTriggered = true
                        beginSelection()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(450))
                            longPressTriggered = false
                        }
                    }
            )
            .frame(width: tileWidth)
    }

    private var tile: some View {
        ZStack {
            ThumbnailView(video: video)
                .frame(width: tileWidth, height: tileWidth * 1.42)
                .clipped()
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.76)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: tileWidth * 0.62)
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(pieceTitle) · \(AppFormatters.fileSize(video.fileSizeBytes))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                        Text("\(AppFormatters.duration(Int(video.durationSeconds))) · \(AppFormatters.day.string(from: video.recordedAt))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(9)
                }
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(AppTheme.card.opacity(0.6), lineWidth: 1)
                }
                .shadow(color: AppTheme.primary.opacity(0.08), radius: 14, x: 0, y: 8)

            VStack {
                HStack(alignment: .top) {
                    if video.isBestTake {
                        Image(systemName: "star.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.primary)
                            .frame(width: 28, height: 28)
                            .background(AppTheme.primaryContainer.opacity(0.88), in: Circle())
                    }

                    Spacer()

                    if isSelecting {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 24, weight: .semibold))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(isSelected ? AppTheme.primary : .white, .white)
                            .frame(width: 30, height: 30)
                            .background(.black.opacity(0.28), in: Circle())
                    }
                }
                .padding(7)

                Spacer()
            }
        }
        .frame(width: tileWidth, height: tileWidth * 1.42)
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private var pieceTitle: String {
        AppFormatters.pieceDisplayName(video.pieceNameSnapshot)
    }
}

struct ThumbnailView: View {
    @Environment(\.modelContext) private var modelContext
    let video: PracticeVideo
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [Color.black.opacity(0.12), Color.black.opacity(0.34)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Image(systemName: "video")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .task(id: "\(video.id)-\(video.thumbnailPath)") {
            await loadThumbnail()
        }
    }

    @MainActor
    private func loadThumbnail() async {
        let resolvedThumbnail = VideoFileService.resolvedThumbnailURL(for: video)
        if let cached = ThumbnailCache.shared.image(for: resolvedThumbnail.path) {
            image = cached
            return
        }

        if let loaded = UIImage(contentsOfFile: resolvedThumbnail.path) {
            image = loaded
            ThumbnailCache.shared.insert(loaded, for: resolvedThumbnail.path)
            if video.thumbnailPath != resolvedThumbnail.path {
                video.thumbnailPath = resolvedThumbnail.path
                video.updatedAt = Date()
                try? modelContext.save()
            }
            return
        }

        guard ThumbnailCache.shared.beginRepair(for: video.id) else { return }
        defer { ThumbnailCache.shared.endRepair(for: video.id) }

        let resolvedVideo = VideoFileService.resolvedVideoURL(for: video)
        guard FileManager.default.fileExists(atPath: resolvedVideo.path) else { return }

        do {
            await ThumbnailRepairGate.shared.waitForSlot()
            defer {
                Task {
                    await ThumbnailRepairGate.shared.releaseSlot()
                }
            }
            try await VideoFileService.generateThumbnail(for: resolvedVideo, destination: resolvedThumbnail)
            if let repaired = UIImage(contentsOfFile: resolvedThumbnail.path) {
                image = repaired
                ThumbnailCache.shared.insert(repaired, for: resolvedThumbnail.path)
                video.filePath = resolvedVideo.path
                video.thumbnailPath = resolvedThumbnail.path
                video.updatedAt = Date()
                try? modelContext.save()
            }
        } catch {
            image = nil
        }
    }
}

struct VideoRow: View {
    let video: PracticeVideo

    var body: some View {
        HStack(spacing: 12) {
            ThumbnailView(video: video)
                .frame(width: 68, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(AppFormatters.pieceDisplayName(video.pieceNameSnapshot))
                Text("\(AppFormatters.duration(Int(video.durationSeconds))) · \(AppFormatters.day.string(from: video.recordedAt))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct BatchDeleteDialog: View {
    let count: Int
    let cancel: () -> Void
    let delete: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.34)
                .ignoresSafeArea()
                .onTapGesture(perform: cancel)

            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    Image(systemName: "trash")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppTheme.error)
                        .frame(width: 52, height: 52)
                        .background(AppTheme.errorContainer, in: Circle())

                    Text("删除选中的视频？")
                        .font(.title3.bold())
                    Text("将删除 \(count) 个视频文件和相关记录，无法撤销。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 12) {
                    Button {
                        cancel()
                    } label: {
                        Text("取消")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .contentShape(Capsule())
                            .background(AppTheme.surfaceLow, in: Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())

                    Button(role: .destructive) {
                        delete()
                    } label: {
                        Text("删除 \(count) 个")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .contentShape(Capsule())
                            .background(AppTheme.error, in: Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .background(AppTheme.card.opacity(0.94), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(.white.opacity(0.58), lineWidth: 1)
            }
            .padding(.horizontal, 28)
            .shadow(color: .black.opacity(0.14), radius: 30, x: 0, y: 18)
        }
    }
}
