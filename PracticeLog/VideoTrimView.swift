import AVKit
import SwiftData
import SwiftUI

struct VideoTrimView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let video: PracticeVideo
    @State private var start: Double = 0
    @State private var end: Double = 1
    @State private var isExporting = false
    @State private var errorMessage: String?
    @State private var askDeleteOriginal = false
    @State private var trimmedVideo: PracticeVideo?
    @State private var player: AVPlayer?

    private var duration: Double {
        max(video.durationSeconds, 1)
    }

    private var canSave: Bool {
        end - start >= 1 && !isExporting
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                VideoPlayer(player: player)
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .padding(.horizontal)

                GlassPanel {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("裁剪范围")
                            .font(.headline)

                        VStack(alignment: .leading) {
                            Text("开始 \(AppFormatters.duration(Int(start)))")
                            Slider(value: $start, in: 0...max(end - 1, 0), step: 0.1)
                        }

                        VStack(alignment: .leading) {
                            Text("结束 \(AppFormatters.duration(Int(end)))")
                            Slider(value: $end, in: min(start + 1, duration)...duration, step: 0.1)
                        }

                        Text("裁剪后 \(AppFormatters.duration(Int(end - start)))")
                            .font(.title3.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal)

                if isExporting {
                    ProgressView("正在导出")
                }

                Spacer()
            }
            .padding(.top)
            .navigationTitle("裁剪视频")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        Task { await trim() }
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                start = video.trimStartSeconds ?? 0
                end = video.trimEndSeconds ?? duration
                if player == nil {
                    player = AVPlayer(url: VideoFileService.resolvedVideoURL(for: video))
                }
            }
            .onDisappear {
                player?.pause()
                player = nil
            }
            .alert("裁剪失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("知道了") {}
            } message: {
                Text(errorMessage ?? "")
            }
            .confirmationDialog("裁剪完成", isPresented: $askDeleteOriginal, titleVisibility: .visible) {
                Button("删除原视频", role: .destructive) {
                    if let trimmedVideo {
                        VideoFileService.deleteVideo(video)
                        modelContext.delete(video)
                        modelContext.insert(trimmedVideo)
                        try? modelContext.save()
                    }
                    dismiss()
                }
                Button("保留原视频") {
                    if let trimmedVideo {
                        modelContext.insert(trimmedVideo)
                        try? modelContext.save()
                    }
                    dismiss()
                }
            } message: {
                Text("要保留原始版本，还是只留下裁剪后的版本？")
            }
        }
    }

    @MainActor
    private func trim() async {
        isExporting = true
        defer { isExporting = false }

        do {
            let source = VideoFileService.resolvedVideoURL(for: video)
            let output = try await VideoTrimmer.trim(sourceURL: source, start: start, end: end)
            let id = UUID()
            let thumbnail = VideoFileService.thumbnailURL(for: id)
            try? await VideoFileService.generateThumbnail(for: output, destination: thumbnail)
            trimmedVideo = PracticeVideo(
                id: id,
                filePath: output.path,
                thumbnailPath: thumbnail.path,
                durationSeconds: await VideoFileService.duration(of: output),
                fileSizeBytes: VideoFileService.fileSize(at: output),
                recordedAt: video.recordedAt,
                pieceID: video.pieceID,
                pieceNameSnapshot: video.pieceNameSnapshot,
                sessionID: video.sessionID,
                isBestTake: video.isBestTake,
                trimStartSeconds: start,
                trimEndSeconds: end,
                note: video.note
            )
            askDeleteOriginal = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
