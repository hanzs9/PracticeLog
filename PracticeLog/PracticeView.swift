import AVFoundation
import SwiftData
import SwiftUI

struct PracticeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: \PracticeSession.startTime, order: .reverse) private var sessions: [PracticeSession]
    @Query(sort: \PracticeVideo.recordedAt, order: .reverse) private var videos: [PracticeVideo]
    @State private var timer = PracticeTimer()
    @State private var editingDraft: SessionDraft?
    @State private var showingManualAdd = false
    @State private var showingRecorder = false
    @State private var isOpeningRecorder = false
    @State private var cameraAuthorizationChecked = false

    private var todaySeconds: Int {
        let calendar = Calendar.current
        return sessions
            .filter { calendar.isDateInToday($0.startTime) }
            .reduce(0) { $0 + $1.durationSeconds }
    }

    var body: some View {
        GeometryReader { proxy in
            let metrics = AdaptiveMetrics(
                size: proxy.size,
                safeArea: proxy.safeAreaInsets,
                dynamicTypeSize: dynamicTypeSize
            )

            ZStack {
                background

                if metrics.usesScrollableFallback {
                    ScrollView(.vertical, showsIndicators: false) {
                        mainContent(metrics: metrics)
                            .padding(.horizontal, metrics.horizontalPadding)
                            .padding(.top, AppLayout.pageTopPadding)
                            .padding(.bottom, metrics.bottomContentInset)
                    }
                } else {
                    mainContent(metrics: metrics)
                        .padding(.horizontal, metrics.horizontalPadding)
                        .padding(.top, AppLayout.pageTopPadding)
                        .padding(.bottom, metrics.bottomContentInset)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .background(.background)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editingDraft) { draft in
            SessionEditorView(draft: draft)
        }
        .sheet(isPresented: $showingManualAdd) {
            SessionEditorView(draft: .manual())
        }
        .fullScreenCover(isPresented: $showingRecorder) {
            VideoRecorderView()
        }
        .task {
            guard !cameraAuthorizationChecked else { return }
            _ = AVCaptureDevice.authorizationStatus(for: .video)
            _ = AVCaptureDevice.authorizationStatus(for: .audio)
            cameraAuthorizationChecked = true
        }
    }

    private var background: some View {
        AppTheme.sereneBackground
    }

    private func mainContent(metrics: AdaptiveMetrics) -> some View {
        VStack(spacing: 0) {
            header(metrics: metrics)
                .frame(height: metrics.headerHeight)

            Spacer()
                .frame(height: metrics.sectionSpacing)

            timerCard(metrics: metrics)
                .frame(height: metrics.timerCardHeight)
                .layoutPriority(3)

            Spacer()
                .frame(height: metrics.sectionSpacing + 10)

            controls(metrics: metrics)
                .frame(height: metrics.buttonHeight)
                .layoutPriority(2)

            Spacer()
                .frame(height: metrics.sectionSpacing + 2)

            recordAction(metrics: metrics)
                .frame(height: metrics.quickActionHeight)
                .layoutPriority(1)

            if !metrics.hideRecentSummary {
                Spacer()
                    .frame(height: metrics.sectionSpacing)
                recentSummary(metrics: metrics)
                    .layoutPriority(0)
            }

            Spacer(minLength: 0)
        }
    }

    private func header(metrics: AdaptiveMetrics) -> some View {
        PageHeader(
            title: "练琴记",
            subtitle: "\(AppFormatters.day.string(from: Date())) · 今日 \(AppFormatters.compactDuration(todaySeconds))"
        ) {
            AppIconButton(systemImage: "plus") {
                showingManualAdd = true
            }
            .accessibilityLabel("手动添加练习")
        }
    }

    private func timerCard(metrics: AdaptiveMetrics) -> some View {
        VStack(spacing: metrics.sectionSpacing) {
            HStack(spacing: 8) {
                Circle()
                    .fill(timer.state == .running ? AppTheme.primary : AppTheme.onSurfaceVariant.opacity(0.58))
                    .frame(width: 8, height: 8)
                Text(timer.state == .idle ? "准备练习" : timer.state == .running ? "正在练习" : "已暂停")
            }
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(AppTheme.onSurfaceVariant)
            .padding(.horizontal, 18)
            .frame(height: metrics.statusChipHeight)
            .background(.thinMaterial, in: Capsule())
            .background(AppTheme.card.opacity(0.62), in: Capsule())
            .overlay {
                Capsule().stroke(.white.opacity(0.58), lineWidth: 1)
            }
            .glassEffect(.regular, in: Capsule())

            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.94))
                    .overlay {
                        Circle().fill(AppTheme.card.opacity(0.52))
                    }
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.68), lineWidth: 1)
                            .overlay {
                                Circle().stroke(AppTheme.outline.opacity(0.28), lineWidth: 1)
                            }
                    }
                    .shadow(color: Color.black.opacity(0.05), radius: 22, x: 0, y: 12)

                Circle()
                    .stroke(AppTheme.primary.opacity(0.20), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [8, 9]))
                    .padding(metrics.timerDiameter * 0.15)

                ForEach(0..<12, id: \.self) { index in
                    Capsule()
                        .fill(AppTheme.onSurfaceVariant.opacity(index % 3 == 0 ? 0.30 : 0.16))
                        .frame(width: 2, height: index % 3 == 0 ? 10 : 6)
                        .offset(y: -(metrics.timerDiameter / 2) + 18)
                        .rotationEffect(.degrees(Double(index) * 30))
                }

                VStack(spacing: 6) {
                    timerTimeDisplay(metrics: metrics)

                    Text("SESSION DURATION")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.onSurfaceVariant.opacity(0.72))
                        .lineLimit(1)
                }
                .padding(.horizontal, 32)
            }
            .frame(width: metrics.timerDiameter, height: metrics.timerDiameter)

            HStack(spacing: 18) {
                summaryPill(title: "今日", value: AppFormatters.compactDuration(todaySeconds), systemImage: "calendar", height: metrics.summaryPillHeight)
                summaryPill(title: "视频", value: "\(videos.count)", systemImage: "video", height: metrics.summaryPillHeight)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func summaryPill(title: String, value: String, systemImage: String, height: CGFloat) -> some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
            Text(title)
            Text(value)
                .fontWeight(.semibold)
        }
        .font(.footnote)
        .foregroundStyle(AppTheme.onSurfaceVariant)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, 12)
        .frame(height: height)
        .background(.thinMaterial, in: Capsule())
        .background(AppTheme.card.opacity(0.64), in: Capsule())
        .overlay {
            Capsule().stroke(.white.opacity(0.62), lineWidth: 1)
                .overlay {
                    Capsule().stroke(AppTheme.outline.opacity(0.32), lineWidth: 1)
                }
        }
        .glassEffect(.regular, in: Capsule())
    }

    private func controls(metrics: AdaptiveMetrics) -> some View {
        HStack(spacing: 14) {
            if timer.state == .idle {
                Button {
                    guard timer.state == .idle else { return }
                    timer.start()
                } label: {
                    Label("开始", systemImage: "play.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: metrics.buttonHeight)
                        .contentShape(Capsule())
                        .background(AppTheme.primary, in: Capsule())
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.985, pressedOpacity: 0.88))
                .foregroundStyle(.white)
                .shadow(color: AppTheme.primary.opacity(0.10), radius: 10, x: 0, y: 6)
            } else {
                Button {
                    timer.state == .running ? timer.pause() : timer.resume()
                } label: {
                    Label(timer.state == .running ? "暂停" : "继续", systemImage: timer.state == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: metrics.buttonHeight)
                        .contentShape(Capsule())
                        .background(AppTheme.card, in: Capsule())
                        .overlay {
                            Capsule().stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
                        }
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.985, pressedOpacity: 0.86))
                .foregroundStyle(AppTheme.primary)

                Button(role: .destructive) {
                    let result = timer.stop()
                    editingDraft = .fromTimer(startTime: result.startTime, duration: result.duration)
                } label: {
                    Label("结束", systemImage: "stop.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: metrics.buttonHeight)
                        .contentShape(Capsule())
                        .background(AppTheme.error, in: Capsule())
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.985, pressedOpacity: 0.86))
                .foregroundStyle(.white)
                .disabled(timer.elapsedSeconds <= 0)
            }
        }
    }

    @ViewBuilder
    private func timerTimeDisplay(metrics: AdaptiveMetrics) -> some View {
        let hours = timer.elapsedSeconds / 3600
        let minutes = (timer.elapsedSeconds % 3600) / 60
        let seconds = timer.elapsedSeconds % 60
        let showsHours = timer.elapsedSeconds >= 3600

        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if showsHours {
                Text(String(format: "%02d:%02d", hours, minutes))
                    .font(.system(size: metrics.timerFontSize - 9, weight: .semibold, design: .rounded))
                Text(":")
                    .font(.system(size: metrics.timerFontSize - 12, weight: .semibold, design: .rounded))
                Text(String(format: "%02d", seconds))
                    .font(.system(size: metrics.timerFontSize - 18, weight: .semibold, design: .rounded))
                    .baselineOffset(1)
            } else {
                Text(String(format: "%02d", minutes))
                    .font(.system(size: metrics.timerFontSize - 2, weight: .semibold, design: .rounded))
                Text(":")
                    .font(.system(size: metrics.timerFontSize - 6, weight: .semibold, design: .rounded))
                Text(String(format: "%02d", seconds))
                    .font(.system(size: metrics.timerFontSize - 11, weight: .semibold, design: .rounded))
                    .baselineOffset(1)
            }
        }
        .monospacedDigit()
        .foregroundStyle(AppTheme.onSurface)
        .contentTransition(.numericText())
        .lineLimit(1)
        .minimumScaleFactor(0.62)
        .padding(.horizontal, 14)
    }

    private func recordAction(metrics: AdaptiveMetrics) -> some View {
        Button {
            guard !isOpeningRecorder else { return }
            isOpeningRecorder = true
            showingRecorder = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                isOpeningRecorder = false
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "video.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .frame(width: 42)

                VStack(alignment: .leading, spacing: 3) {
                    Text("录制")
                        .font(.title3.weight(.semibold))
                    Text("练习视频")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppTheme.primary.opacity(0.58))
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .frame(height: metrics.quickActionHeight)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.68), lineWidth: 1)
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(AppTheme.outline.opacity(0.36), lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.985, pressedOpacity: 0.86))
        .foregroundStyle(AppTheme.primary)
        .shadow(color: Color.black.opacity(0.04), radius: 16, x: 0, y: 8)
        .disabled(isOpeningRecorder)
    }

    @ViewBuilder
    private func recentSummary(metrics: AdaptiveMetrics) -> some View {
        if let session = sessions.first {
            NavigationLink {
                SessionDetailView(session: session)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.title3)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: 36, height: 36)
                        .background(.regularMaterial, in: Circle())

                    VStack(alignment: .leading, spacing: 3) {
                        Text("最近一次")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(AppFormatters.pieceDisplayName(session.pieceNameSnapshot))
                            .font(.headline)
                            .lineLimit(1)
                    }

                    Spacer()

                    Text(AppFormatters.compactDuration(session.durationSeconds))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(14)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
                }
            }
            .buttonStyle(PressableButtonStyle())
        } else {
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(.regularMaterial, in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("还没有练习记录")
                        .font(.headline)
                    Text("开始一次练习后会显示最近记录")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(14)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
            }
        }
    }
}

struct SessionDraft: Identifiable {
    let id = UUID()
    var startTime: Date
    var durationSeconds: Int
    var note: String

    static func manual() -> SessionDraft {
        SessionDraft(startTime: Date(), durationSeconds: 30 * 60, note: "")
    }

    static func fromTimer(startTime: Date, duration: Int) -> SessionDraft {
        SessionDraft(startTime: startTime, durationSeconds: max(duration, 1), note: "")
    }
}
