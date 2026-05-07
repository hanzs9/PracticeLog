import SwiftData
import SwiftUI

struct RecordsView: View {
    @Query(sort: \PracticeSession.startTime, order: .reverse) private var sessions: [PracticeSession]
    @State private var showingManualAdd = false

    var body: some View {
        let groups = groupedDays

        ZStack {
            AppTheme.sereneBackground

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    PageHeader(title: "记录", subtitle: "\(sessions.count) 条练习历史") {
                        AppIconButton(systemImage: "plus") {
                            showingManualAdd = true
                        }
                        .accessibilityLabel("手动添加练习")
                    }
                    .padding(.top, AppLayout.pageTopPadding)

                    if sessions.isEmpty {
                        EmptyStateView(
                            systemImage: "list.bullet.rectangle",
                            title: "还没有记录",
                            message: "计时结束或手动补录后，练习历史会显示在这里。"
                        )
                        .frame(minHeight: 360)
                    } else {
                        VStack(spacing: 16) {
                            ForEach(groups, id: \.day) { group in
                                RecordDaySection(group: group)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 122)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingManualAdd) {
            SessionEditorView(draft: .manual())
        }
    }

    private var groupedDays: [(day: Date, title: String, sessions: [PracticeSession])] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: sessions) { session in
            calendar.startOfDay(for: session.startTime)
        }
        return groups.keys.sorted(by: >).map { day in
            (day, AppFormatters.day.string(from: day), groups[day] ?? [])
        }
    }
}

private struct RecordDaySection: View {
    let group: (day: Date, title: String, sessions: [PracticeSession])

    private var totalSeconds: Int {
        group.sessions.reduce(0) { $0 + $1.durationSeconds }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .lastTextBaseline) {
                Text(group.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AppTheme.onSurface)

                Spacer()

                Text(AppFormatters.compactDuration(totalSeconds))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
            }

            VStack(spacing: 0) {
                ForEach(Array(group.sessions.enumerated()), id: \.element.id) { index, session in
                    NavigationLink {
                        SessionDetailView(session: session)
                    } label: {
                        RecordSessionRow(session: session)
                    }
                    .buttonStyle(PressableButtonStyle())

                    if index < group.sessions.count - 1 {
                        Divider()
                            .padding(.leading, 48)
                    }
                }
            }
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
            }
            .shadow(color: AppTheme.primary.opacity(0.05), radius: 16, x: 0, y: 8)
        }
    }
}

private struct RecordSessionRow: View {
    let session: PracticeSession

    private var title: String {
        AppFormatters.pieceDisplayName(session.pieceNameSnapshot)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "timer")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppTheme.primary)
                .frame(width: 36, height: 36)
                .background(AppTheme.primaryContainer.opacity(0.75), in: Circle())

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.onSurface)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(AppFormatters.time.string(from: session.startTime))
                    if let mood = session.moodNameSnapshot, !mood.isEmpty {
                        Text(mood)
                    }
                }
                .font(.caption)
                .foregroundStyle(AppTheme.onSurfaceVariant)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(AppFormatters.compactDuration(session.durationSeconds))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.outline)
            }
        }
        .padding(14)
        .contentShape(Rectangle())
    }
}
