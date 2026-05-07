import SwiftData
import SwiftUI

struct VideoRecorderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Piece> { !$0.isArchived }, sort: \Piece.name) private var pieces: [Piece]
    @State private var recorder = VideoRecorder()
    @State private var selectedPieceID: UUID?
    @State private var statusText = "准备录制"
    @State private var elapsed = 0
    @State private var ticker: Task<Void, Never>?
    @State private var isSaving = false
    @State private var confirmExitWhileRecording = false
    @State private var countdownRemaining: Int?
    @State private var countdownTask: Task<Void, Never>?
    @AppStorage("PracticeLog.recordingCountdownSeconds") private var countdownSeconds = 0

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                CameraPreview(session: recorder.session)
                    .ignoresSafeArea()

                LinearGradient(
                    colors: [.black.opacity(0.52), .clear, .black.opacity(0.62)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                    .ignoresSafeArea()

                topControls(topInset: proxy.safeAreaInsets.top)

                if let countdownRemaining {
                    countdownOverlay(value: countdownRemaining)
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }

                VStack {
                    Spacer()

                    controls
                        .padding(.bottom, max(proxy.safeAreaInsets.bottom, 18) + 18)
                }
            }
            .contentShape(Rectangle())
            .gesture(edgeSwipeToDismiss(width: proxy.size.width))
        }
        .task {
            await recorder.configure()
            recorder.startSession()
        }
        .onDisappear {
            countdownTask?.cancel()
            ticker?.cancel()
            recorder.stopSession()
        }
        .alert("无法录制", isPresented: .constant(recorder.permissionDenied || recorder.lastError != nil)) {
            Button("知道了") {
                recorder.permissionDenied = false
                recorder.lastError = nil
            }
        } message: {
            Text(recorder.lastError ?? "请在系统设置中允许相机和麦克风权限。")
        }
        .confirmationDialog("正在录制，确定退出？", isPresented: $confirmExitWhileRecording, titleVisibility: .visible) {
            Button("停止并退出", role: .destructive) {
                ticker?.cancel()
                recorder.stopRecording { url in
                    if let url {
                        try? FileManager.default.removeItem(at: url)
                    }
                    dismiss()
                }
            }
            Button("继续录制", role: .cancel) {}
        } message: {
            Text("退出会停止当前录制。")
        }
        .animation(.smooth(duration: 0.18), value: countdownRemaining)
    }

    private func topControls(topInset: CGFloat) -> some View {
        ZStack(alignment: .top) {
            HStack {
                closeButton

                Spacer()

                switchCameraButton
            }
            .padding(.top, max(topInset - 18, 8))
            .padding(.horizontal, 18)

            piecePicker
                .padding(.top, max(topInset - 14, 10))
                .padding(.horizontal, 78)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
    }

    private var closeButton: some View {
        Button {
            handleClose()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 40, height: 40)
        }
        .buttonStyle(PressableButtonStyle())
        .background(.black.opacity(0.24), in: Circle())
        .overlay {
            Circle().stroke(.white.opacity(0.22), lineWidth: 1)
        }
    }

    private var piecePicker: some View {
        Menu {
            Picker("曲目", selection: $selectedPieceID) {
                Text("自由练习").tag(UUID?.none)
                ForEach(pieces) { piece in
                    Text(piece.name).tag(Optional(piece.id))
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "music.note")
                Text(selectedPieceName)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 13)
            .frame(height: 40)
            .frame(maxWidth: 210)
        }
        .buttonStyle(PressableButtonStyle())
        .background(.black.opacity(0.24), in: Capsule())
        .overlay {
            Capsule().stroke(.white.opacity(0.22), lineWidth: 1)
        }
    }

    private var switchCameraButton: some View {
        Button {
            recorder.switchCamera()
        } label: {
            Image(systemName: "camera.rotate")
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 40, height: 40)
        }
        .buttonStyle(PressableButtonStyle())
        .background(.black.opacity(0.24), in: Circle())
        .overlay {
            Circle().stroke(.white.opacity(0.22), lineWidth: 1)
        }
    }

    private var controls: some View {
        VStack(spacing: 16) {
            countdownPicker

            Text(recorder.isRecording ? AppFormatters.duration(elapsed) : statusText)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.black.opacity(0.32), in: Capsule())
                .glassEffect(.regular, in: Capsule())

            Button {
                recorder.isRecording ? stopRecording() : startCountdownOrRecording()
            } label: {
                ZStack {
                    Circle()
                        .fill(recorder.isRecording ? Color.red : Color.white)
                        .frame(width: 76, height: 76)
                    Image(systemName: recorder.isRecording ? "stop.fill" : "record.circle")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(recorder.isRecording ? .white : .red)
                }
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.94, pressedOpacity: 0.86))
            .disabled(isSaving || countdownRemaining != nil)
            .scaleEffect(recorder.isRecording ? 0.92 : 1)
            .animation(.smooth, value: recorder.isRecording)
        }
        .frame(maxWidth: .infinity)
    }

    private var countdownPicker: some View {
        Menu {
            Picker("倒计时", selection: $countdownSeconds) {
                Text("关闭").tag(0)
                Text("3 秒").tag(3)
                Text("5 秒").tag(5)
                Text("10 秒").tag(10)
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "timer")
                Text(countdownSeconds == 0 ? "无倒计时" : "\(countdownSeconds) 秒后录制")
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(.black.opacity(0.28), in: Capsule())
            .overlay {
                Capsule().stroke(.white.opacity(0.18), lineWidth: 1)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(recorder.isRecording || isSaving || countdownRemaining != nil)
    }

    private func countdownOverlay(value: Int) -> some View {
        VStack(spacing: 12) {
            Text("\(value)")
                .font(.system(size: 96, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text("准备开始")
                .font(.title3.weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.18))
        .allowsHitTesting(false)
    }

    private var selectedPieceName: String {
        AppFormatters.pieceDisplayName(pieces.first { $0.id == selectedPieceID }?.name)
    }

    private func startCountdownOrRecording() {
        guard !isSaving else { return }
        guard countdownRemaining == nil else { return }
        guard countdownSeconds > 0 else {
            startRecording()
            return
        }

        statusText = "准备开始"
        countdownTask?.cancel()
        countdownTask = Task { @MainActor in
            for value in stride(from: countdownSeconds, through: 1, by: -1) {
                countdownRemaining = value
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
            countdownRemaining = nil
            startRecording()
        }
    }

    private func startRecording() {
        guard !isSaving, countdownRemaining == nil else { return }
        elapsed = 0
        statusText = "录制中"
        recorder.startRecording()
        ticker?.cancel()
        ticker = Task { @MainActor in
            while !Task.isCancelled {
                if let start = recorder.recordingStartedAt {
                    elapsed = Int(Date().timeIntervalSince(start))
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func stopRecording() {
        guard !isSaving else { return }
        countdownTask?.cancel()
        countdownRemaining = nil
        isSaving = true
        statusText = "正在保存"
        ticker?.cancel()
        recorder.stopRecording { url in
            guard let url else {
                statusText = "保存失败"
                isSaving = false
                return
            }
            Task {
                await saveVideo(at: url)
            }
        }
    }

    @MainActor
    private func saveVideo(at url: URL) async {
        let id = UUID()
        let thumbnailURL = VideoFileService.thumbnailURL(for: id)
        let duration = await VideoFileService.duration(of: url)
        try? await VideoFileService.generateThumbnail(for: url, destination: thumbnailURL)
        let piece = pieces.first { $0.id == selectedPieceID }
        let video = PracticeVideo(
            id: id,
            filePath: url.path,
            thumbnailPath: thumbnailURL.path,
            durationSeconds: duration,
            fileSizeBytes: VideoFileService.fileSize(at: url),
            pieceID: piece?.id,
            pieceNameSnapshot: piece?.name
        )
        modelContext.insert(video)
        try? modelContext.save()
        elapsed = 0
        isSaving = false
        statusText = "已保存"
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            if !recorder.isRecording && !isSaving {
                statusText = "准备录制"
            }
        }
    }

    private func edgeSwipeToDismiss(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 18, coordinateSpace: .local)
            .onEnded { value in
                guard value.startLocation.x < 26, value.translation.width > min(width * 0.22, 110), abs(value.translation.height) < 80 else {
                    return
                }
                if recorder.isRecording {
                    confirmExitWhileRecording = true
                } else {
                    countdownTask?.cancel()
                    countdownRemaining = nil
                    dismiss()
                }
            }
    }

    private func handleClose() {
        if recorder.isRecording {
            confirmExitWhileRecording = true
            return
        }
        countdownTask?.cancel()
        countdownRemaining = nil
        dismiss()
    }
}
