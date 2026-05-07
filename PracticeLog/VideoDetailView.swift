import AVFoundation
import SwiftData
import SwiftUI
import UIKit

struct VideoDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PracticeVideo.recordedAt, order: .reverse) private var videos: [PracticeVideo]

    let video: PracticeVideo
    @State private var currentVideoID: UUID
    @State private var player: AVPlayer?
    @State private var currentItemVideoID: UUID?
    @State private var isPlaying = false
    @State private var isMuted = false
    @State private var showingTrim = false
    @State private var showingInfo = false
    @State private var showingDeleteConfirmation = false
    @State private var controlsVisible = true
    @State private var currentTime = 0.0
    @State private var duration = 1.0
    @State private var isScrubbing = false
    @State private var resumeAfterScrub = false
    @State private var timeObserver: Any?
    @State private var endObserver: NSObjectProtocol?
    @State private var autoHideTask: Task<Void, Never>?

    init(video: PracticeVideo) {
        self.video = video
        _currentVideoID = State(initialValue: video.id)
    }

    private var currentVideo: PracticeVideo {
        videos.first { $0.id == currentVideoID } ?? video
    }

    private var videoURL: URL {
        VideoFileService.resolvedVideoURL(for: currentVideo)
    }

    private var pieceTitle: String {
        AppFormatters.pieceDisplayName(currentVideo.pieceNameSnapshot)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black
                    .ignoresSafeArea()

                ZStack {
                    PlayerSurface(player: player)
                        .ignoresSafeArea()

                    Color.clear
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .gesture(edgeSwipeToDismiss(width: proxy.size.width))

                    centerTapZone(proxy: proxy)

                    if controlsVisible {
                        LinearGradient(
                            colors: [.black.opacity(0.42), .clear, .black.opacity(0.58)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .transition(.opacity)

                        topBar(topInset: proxy.safeAreaInsets.top)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        transportControls(bottomInset: proxy.safeAreaInsets.bottom)
                            .transition(.opacity)
                        thumbnailStrip(bottomInset: proxy.safeAreaInsets.bottom)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        bottomActions(bottomInset: proxy.safeAreaInsets.bottom)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    SwipeBackBridge()
                        .frame(width: 0, height: 0)
                        .allowsHitTesting(false)
                }

                if showingDeleteConfirmation {
                    DeleteVideoDialog(
                        title: "删除这个视频？",
                        message: "视频文件和记录都会删除，无法撤销。",
                        deleteTitle: "删除",
                        cancel: { showingDeleteConfirmation = false },
                        delete: { deleteCurrentVideo() }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(10)
                }

                if showingInfo {
                    VideoInfoOverlay(
                        video: currentVideo,
                        videoURL: videoURL,
                        close: { showingInfo = false },
                        trim: {
                            showingInfo = false
                            showingTrim = true
                        }
                    )
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .zIndex(8)
                }
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task {
            setupPlayerIfNeeded()
        }
        .onChange(of: currentVideoID) { _, _ in
            switchToCurrentVideo()
        }
        .onChange(of: showingInfo) { _, isPresented in
            handleBlockingOverlayChange(isPresented)
        }
        .onChange(of: showingDeleteConfirmation) { _, isPresented in
            handleBlockingOverlayChange(isPresented)
        }
        .onDisappear {
            tearDownPlayer()
        }
        .sheet(isPresented: $showingTrim) {
            VideoTrimView(video: currentVideo)
        }
        .animation(.smooth, value: showingDeleteConfirmation)
        .animation(.smooth(duration: 0.18), value: controlsVisible)
    }

    private func centerTapZone(proxy: GeometryProxy) -> some View {
        Rectangle()
            .fill(.clear)
            .contentShape(Rectangle())
            .padding(.top, proxy.safeAreaInsets.top + 92)
            .padding(.bottom, max(proxy.safeAreaInsets.bottom, 18) + 232)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onTapGesture {
                toggleControls()
            }
    }

    private func topBar(topInset: CGFloat) -> some View {
        HStack(spacing: 12) {
            detailCircleButton(systemImage: "chevron.left") {
                cancelAutoHide()
                dismiss()
            }

            VStack(spacing: 2) {
                Text("\(pieceTitle) · \(AppFormatters.fileSize(currentVideo.fileSizeBytes))")
                    .font(.headline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text("\(AppFormatters.duration(Int(currentVideo.durationSeconds))) · \(AppFormatters.day.string(from: currentVideo.recordedAt))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(.white.opacity(0.18), in: Capsule())
            .overlay {
                Capsule().stroke(.white.opacity(0.26), lineWidth: 1)
            }

            detailCircleButton(systemImage: "ellipsis") {
                cancelAutoHide()
                withAnimation(.smooth(duration: 0.18)) {
                    controlsVisible = true
                }
                showingInfo = true
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, max(topInset - 16, 8))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func transportControls(bottomInset: CGFloat) -> some View {
        HStack(spacing: 14) {
            Button {
                togglePlayback()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 24, weight: .bold))
                    .frame(width: 42, height: 42)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())

            PhotoStyleScrubber(
                currentTime: Binding(get: { currentTime }, set: { currentTime = $0 }),
                duration: max(duration, 1),
                onEditingChanged: handleScrubbing
            )

            Button {
                isMuted.toggle()
                player?.isMuted = isMuted
                showControlsAndScheduleHide()
            } label: {
                Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 21, weight: .bold))
                    .frame(width: 42, height: 42)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: 62)
        .background(.white.opacity(0.20), in: Capsule())
        .overlay {
            Capsule().stroke(.white.opacity(0.26), lineWidth: 1)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, max(bottomInset, 18) + 142)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func thumbnailStrip(bottomInset: CGFloat) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 7) {
                ForEach(videos) { item in
                    Button {
                        currentVideoID = item.id
                        showControlsAndScheduleHide()
                    } label: {
                        ThumbnailView(video: item)
                            .frame(width: item.id == currentVideoID ? 38 : 31, height: item.id == currentVideoID ? 52 : 43)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(item.id == currentVideoID ? .white : .white.opacity(0.22), lineWidth: item.id == currentVideoID ? 2 : 1)
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle(pressedScale: 0.92, pressedOpacity: 0.78))
                }
            }
            .padding(.horizontal, 20)
            .frame(height: 66)
        }
        .scrollIndicators(.hidden)
        .padding(.bottom, max(bottomInset, 18) + 76)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func bottomActions(bottomInset: CGFloat) -> some View {
        HStack {
            ShareLink(item: videoURL) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 24, weight: .semibold))
                    .frame(width: 58, height: 58)
                    .background(.white.opacity(0.92), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .foregroundStyle(.black)

            Spacer()

            Button {
                toggleBestTake()
                showControlsAndScheduleHide()
            } label: {
                Image(systemName: currentVideo.isBestTake ? "star.fill" : "star")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(currentVideo.isBestTake ? AppTheme.primary : .black)
                    .frame(width: 58, height: 58)
                    .background(.white.opacity(0.92), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())

            Spacer()

            Button(role: .destructive) {
                cancelAutoHide()
                withAnimation(.smooth(duration: 0.18)) {
                    controlsVisible = true
                }
                showingDeleteConfirmation = true
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 58, height: 58)
                    .background(.white.opacity(0.92), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
        }
        .padding(.horizontal, 58)
        .padding(.bottom, max(bottomInset, 18) - 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func detailCircleButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(.white.opacity(0.20), in: Circle())
                .contentShape(Circle())
                .overlay {
                    Circle().stroke(.white.opacity(0.26), lineWidth: 1)
                }
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func togglePlayback() {
        if isPlaying {
            player?.pause()
            cancelAutoHide()
            withAnimation(.smooth(duration: 0.18)) {
                controlsVisible = true
            }
        } else {
            player?.play()
            showControlsAndScheduleHide()
        }
        isPlaying.toggle()
    }

    private func handleScrubbing(_ editing: Bool) {
        if editing {
            cancelAutoHide()
            withAnimation(.smooth(duration: 0.18)) {
                controlsVisible = true
            }
            resumeAfterScrub = isPlaying
            isScrubbing = true
        } else {
            let target = CMTime(seconds: currentTime, preferredTimescale: 600)
            player?.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                if resumeAfterScrub {
                    player?.play()
                    isPlaying = true
                    showControlsAndScheduleHide()
                } else {
                    withAnimation(.smooth(duration: 0.18)) {
                        controlsVisible = true
                    }
                }
            }
            isScrubbing = false
        }
    }

    private func setupPlayerIfNeeded() {
        if player == nil {
            let newPlayer = AVPlayer()
            newPlayer.isMuted = isMuted
            player = newPlayer
            addTimeObserver(to: newPlayer)
        }
        switchToCurrentVideo()
    }

    private func switchToCurrentVideo() {
        guard let player else { return }
        guard currentItemVideoID != currentVideo.id else { return }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }

        let item = AVPlayerItem(url: videoURL)
        currentItemVideoID = currentVideo.id
        duration = max(currentVideo.durationSeconds, 1)
        currentTime = 0
        player.replaceCurrentItem(with: item)
        player.isMuted = isMuted
        addEndObserver(for: item, player: player)
        player.play()
        isPlaying = true
        showControlsAndScheduleHide()
    }

    private func addTimeObserver(to player: AVPlayer) {
        guard timeObserver == nil else { return }
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            guard !isScrubbing else { return }
            currentTime = max(CMTimeGetSeconds(time), 0)
        }
    }

    private func addEndObserver(for item: AVPlayerItem, player: AVPlayer) {
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { _ in
            currentTime = 0
            player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                player.play()
                isPlaying = true
                showControlsAndScheduleHide()
            }
        }
    }

    private func tearDownPlayer() {
        cancelAutoHide()
        player?.pause()
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        timeObserver = nil
        endObserver = nil
        player = nil
        isPlaying = false
    }

    private func showControlsAndScheduleHide() {
        withAnimation(.smooth(duration: 0.18)) {
            controlsVisible = true
        }
        if isPlaying || player?.timeControlStatus == .playing {
            scheduleAutoHide()
        }
    }

    private func hideControls() {
        guard isPlaying, !isScrubbing, !showingInfo, !showingDeleteConfirmation else { return }
        withAnimation(.smooth(duration: 0.18)) {
            controlsVisible = false
        }
    }

    private func toggleControls() {
        guard !isScrubbing, !showingInfo, !showingDeleteConfirmation else { return }
        if controlsVisible {
            cancelAutoHide()
            hideControls()
        } else {
            showControlsAndScheduleHide()
        }
    }

    private func scheduleAutoHide() {
        cancelAutoHide()
        guard isPlaying, !isScrubbing, !showingInfo, !showingDeleteConfirmation else { return }
        autoHideTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                hideControls()
            }
        }
    }

    private func cancelAutoHide() {
        autoHideTask?.cancel()
        autoHideTask = nil
    }

    private func handleBlockingOverlayChange(_ isPresented: Bool) {
        if isPresented {
            cancelAutoHide()
            withAnimation(.smooth(duration: 0.18)) {
                controlsVisible = true
            }
        } else if isPlaying {
            showControlsAndScheduleHide()
        }
    }

    private func toggleBestTake() {
        currentVideo.isBestTake.toggle()
        currentVideo.updatedAt = Date()
        try? modelContext.save()
    }

    private func deleteCurrentVideo() {
        let target = currentVideo
        showingDeleteConfirmation = false
        player?.pause()
        VideoFileService.deleteVideo(target)
        modelContext.delete(target)
        try? modelContext.save()

        if let next = videos.first(where: { $0.id != target.id }) {
            currentVideoID = next.id
        } else {
            dismiss()
        }
    }

    private func edgeSwipeToDismiss(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 18, coordinateSpace: .local)
            .onEnded { value in
                guard value.startLocation.x < 28,
                      value.translation.width > min(width * 0.22, 110),
                      abs(value.translation.height) < 80,
                      !isScrubbing else {
                    return
                }
                dismiss()
            }
    }
}

private struct SwipeBackBridge: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        SwipeBackController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        (uiViewController as? SwipeBackController)?.enableSwipeBack()
    }
}

private final class SwipeBackController: UIViewController, UIGestureRecognizerDelegate {
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        enableSwipeBack()
    }

    func enableSwipeBack() {
        guard let navigationController else { return }
        navigationController.interactivePopGestureRecognizer?.isEnabled = true
        navigationController.interactivePopGestureRecognizer?.delegate = self
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        navigationController?.viewControllers.count ?? 0 > 1
    }
}

private struct PhotoStyleScrubber: View {
    @Binding var currentTime: Double
    let duration: Double
    let onEditingChanged: (Bool) -> Void
    @State private var isDragging = false

    private var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(currentTime / duration, 0), 1))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.24))
                    .frame(height: 5)

                Capsule()
                    .fill(.white.opacity(0.78))
                    .frame(width: max(10, width * progress), height: 5)

                Capsule()
                    .fill(.white)
                    .frame(width: isDragging ? 46 : 34, height: isDragging ? 17 : 14)
                    .shadow(color: .black.opacity(0.22), radius: 8, x: 0, y: 3)
                    .offset(x: min(max(width * progress - (isDragging ? 23 : 17), 0), width - (isDragging ? 46 : 34)))
                    .animation(.smooth(duration: 0.14), value: isDragging)
            }
            .frame(height: 44)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged(true)
                        }
                        let ratio = min(max(value.location.x / width, 0), 1)
                        currentTime = duration * Double(ratio)
                    }
                    .onEnded { value in
                        let ratio = min(max(value.location.x / width, 0), 1)
                        currentTime = duration * Double(ratio)
                        isDragging = false
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: 44)
    }
}

private struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer?

    func makeUIView(context: Context) -> PlayerSurfaceView {
        let view = PlayerSurfaceView()
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PlayerSurfaceView, context: Context) {
        uiView.playerLayer.player = player
    }
}

private final class PlayerSurfaceView: UIView {
    override static var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}

private struct DeleteVideoDialog: View {
    let title: String
    let message: String
    let deleteTitle: String
    let cancel: () -> Void
    let delete: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.46)
                .ignoresSafeArea()
                .onTapGesture(perform: cancel)

            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    Image(systemName: "trash")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppTheme.error)
                        .frame(width: 52, height: 52)
                        .background(AppTheme.errorContainer, in: Circle())

                    Text(title)
                        .font(.title3.bold())
                    Text(message)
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
                        Text(deleteTitle)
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
            .shadow(color: .black.opacity(0.16), radius: 30, x: 0, y: 18)
        }
    }
}

private struct VideoInfoOverlay: View {
    @Environment(\.modelContext) private var modelContext
    let video: PracticeVideo
    let videoURL: URL
    let close: () -> Void
    let trim: () -> Void

    private var pieceTitle: String {
        AppFormatters.pieceDisplayName(video.pieceNameSnapshot)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.30)
                .ignoresSafeArea()
                .onTapGesture(perform: close)

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("视频详情")
                        .font(.title3.bold())
                    Spacer()
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .frame(width: 30, height: 30)
                            .background(AppTheme.surfaceLow, in: Circle())
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                VStack(spacing: 10) {
                    infoRow("曲目", pieceTitle)
                    infoRow("日期", AppFormatters.day.string(from: video.recordedAt))
                    infoRow("时长", AppFormatters.duration(Int(video.durationSeconds)))
                    infoRow("大小", AppFormatters.fileSize(video.fileSizeBytes))

                    Toggle("最佳版本", isOn: Binding(
                        get: { video.isBestTake },
                        set: {
                            video.isBestTake = $0
                            video.updatedAt = Date()
                            try? modelContext.save()
                        }
                    ))
                    .tint(AppTheme.primary)
                }

                if !video.note.isEmpty {
                    Text(video.note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.surfaceLow, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                HStack(spacing: 12) {
                    Button(action: trim) {
                        Label("裁剪", systemImage: "timeline.selection")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .foregroundStyle(AppTheme.primary)
                    .background(AppTheme.primaryContainer.opacity(0.72), in: Capsule())

                    ShareLink(item: videoURL) {
                        Label("分享", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .foregroundStyle(AppTheme.onSurface)
                    .background(AppTheme.surfaceLow, in: Capsule())
                }
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .background(AppTheme.card.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(.white.opacity(0.56), lineWidth: 1)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .shadow(color: Color.black.opacity(0.18), radius: 28, x: 0, y: 16)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .font(.subheadline)
    }
}
