import SwiftData
import SwiftUI

struct SessionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Piece> { !$0.isArchived }, sort: \Piece.name) private var pieces: [Piece]
    @Query(sort: \MoodTag.sortOrder) private var moods: [MoodTag]
    @Query(sort: \PracticeVideo.recordedAt, order: .reverse) private var videos: [PracticeVideo]

    let draft: SessionDraft
    @State private var startTime: Date
    @State private var durationHours: Int
    @State private var durationMinutes: Int
    @State private var selectedPieceID: UUID?
    @State private var selectedMoodID: UUID?
    @State private var selectedVideoID: UUID?
    @State private var note: String
    @State private var newPieceName = ""

    init(draft: SessionDraft) {
        self.draft = draft
        _startTime = State(initialValue: draft.startTime)
        let totalMinutes = max(1, draft.durationSeconds / 60)
        _durationHours = State(initialValue: min(totalMinutes / 60, 10))
        _durationMinutes = State(initialValue: totalMinutes % 60)
        _note = State(initialValue: draft.note)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("时间") {
                    DatePicker("开始时间", selection: $startTime, in: ...Date())
                    durationWheelPicker
                }

                Section("曲目") {
                    Picker("选择曲目", selection: $selectedPieceID) {
                        Text("自由练习").tag(UUID?.none)
                        ForEach(pieces) { piece in
                            Text(piece.name).tag(Optional(piece.id))
                        }
                    }

                    HStack {
                        TextField("新曲目名称", text: $newPieceName)
                        Button("添加") {
                            addPiece()
                        }
                        .disabled(newPieceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("心情") {
                    Picker("练习状态", selection: $selectedMoodID) {
                        Text("未选择").tag(UUID?.none)
                        ForEach(moods) { mood in
                            Label(mood.name, systemImage: mood.symbolName).tag(Optional(mood.id))
                        }
                    }
                }

                Section("关联视频") {
                    Picker("视频", selection: $selectedVideoID) {
                        Text("不关联").tag(UUID?.none)
                        ForEach(videos.prefix(30)) { video in
                            Text("\(AppFormatters.pieceDisplayName(video.pieceNameSnapshot)) · \(AppFormatters.day.string(from: video.recordedAt))")
                                .tag(Optional(video.id))
                        }
                    }
                }

                Section("备注") {
                    TextEditor(text: $note)
                        .frame(minHeight: 100)
                }
            }
            .navigationTitle("保存练习")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(totalDurationMinutes < 1)
                }
            }
        }
    }

    private var totalDurationMinutes: Int {
        durationHours * 60 + durationMinutes
    }

    private var durationWheelPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("练习时长")
                Spacer()
                Text(durationSummary)
                    .foregroundStyle(totalDurationMinutes < 1 ? AppTheme.error : AppTheme.primary)
                    .fontWeight(.semibold)
            }

            HStack(spacing: 0) {
                Picker("小时", selection: $durationHours) {
                    ForEach(0...10, id: \.self) { hour in
                        Text("\(hour) 小时").tag(hour)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()

                Picker("分钟", selection: $durationMinutes) {
                    ForEach(0...59, id: \.self) { minute in
                        Text("\(minute) 分钟").tag(minute)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()
            }
            .frame(height: 132)
        }
    }

    private var durationSummary: String {
        guard totalDurationMinutes > 0 else { return "请选择时长" }
        let hours = totalDurationMinutes / 60
        let minutes = totalDurationMinutes % 60
        if hours > 0 && minutes > 0 {
            return "\(hours)小时 \(minutes)分钟"
        }
        if hours > 0 {
            return "\(hours)小时"
        }
        return "\(minutes)分钟"
    }

    private func addPiece() {
        let name = newPieceName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let piece = Piece(name: name)
        modelContext.insert(piece)
        selectedPieceID = piece.id
        newPieceName = ""
        try? modelContext.save()
    }

    private func save() {
        guard totalDurationMinutes >= 1 else { return }
        let piece = pieces.first { $0.id == selectedPieceID }
        let mood = moods.first { $0.id == selectedMoodID }
        let session = PracticeSession(
            startTime: startTime,
            durationSeconds: totalDurationMinutes * 60,
            pieceID: piece?.id,
            pieceNameSnapshot: piece?.name,
            moodID: mood?.id,
            moodNameSnapshot: mood?.name,
            note: note
        )
        modelContext.insert(session)

        if let selectedVideoID, let video = videos.first(where: { $0.id == selectedVideoID }) {
            video.sessionID = session.id
            if video.pieceID == nil {
                video.pieceID = piece?.id
                video.pieceNameSnapshot = piece?.name
            }
            video.updatedAt = Date()
        }

        try? modelContext.save()
        dismiss()
    }
}

struct SessionDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PracticeVideo.recordedAt, order: .reverse) private var videos: [PracticeVideo]
    let session: PracticeSession
    @State private var confirmDelete = false

    private var linkedVideos: [PracticeVideo] {
        videos.filter { $0.sessionID == session.id }
    }

    var body: some View {
        List {
            Section {
                LabeledContent("时长", value: AppFormatters.compactDuration(session.durationSeconds))
                LabeledContent("日期", value: AppFormatters.day.string(from: session.startTime))
                LabeledContent("开始", value: AppFormatters.time.string(from: session.startTime))
                LabeledContent("曲目", value: AppFormatters.pieceDisplayName(session.pieceNameSnapshot))
                LabeledContent("心情", value: session.moodNameSnapshot?.isEmpty == false ? session.moodNameSnapshot! : "未选择")
            }

            if !session.note.isEmpty {
                Section("备注") {
                    Text(session.note)
                }
            }

            Section("关联视频") {
                if linkedVideos.isEmpty {
                    Text("暂无关联视频")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(linkedVideos) { video in
                        NavigationLink {
                            VideoDetailView(video: video)
                        } label: {
                            VideoRow(video: video)
                        }
                    }
                }
            }
        }
        .navigationTitle("练习详情")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Image(systemName: "trash")
                }
            }
        }
        .confirmationDialog("删除这条练习记录？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除记录", role: .destructive) {
                linkedVideos.forEach { $0.sessionID = nil }
                modelContext.delete(session)
                try? modelContext.save()
                dismiss()
            }
        }
    }
}
