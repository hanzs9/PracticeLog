import SwiftData
import SwiftUI

struct StatsView: View {
    @Query private var sessions: [PracticeSession]

    private func bodyContent(snapshot: StatsSnapshot) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                header
                topStats(snapshot: snapshot)
                AnnualActivityCard(days: snapshot.annualActivityDays)
                PracticeBreakdownCard(pieces: snapshot.pieceTotals)
                PracticeTrendCard(days: snapshot.lastSevenDays, averageMinutes: snapshot.weeklyAverageMinutes)
            }
            .padding(.horizontal, 18)
            .padding(.top, AppLayout.pageTopPadding)
            .padding(.bottom, 122)
        }
    }

    var body: some View {
        let snapshot = StatsSnapshot(sessions: sessions)

        ZStack {
            AppTheme.sereneBackground
            bodyContent(snapshot: snapshot)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        PageHeader(title: "统计", subtitle: "练习投入、趋势和曲目分布")
    }

    private func topStats(snapshot: StatsSnapshot) -> some View {
        HStack(spacing: 14) {
            MetricTile(title: "总时长", value: "\(snapshot.totalHoursText)h", accessory: nil)
            MetricTile(title: "本周日均", value: "\(snapshot.weeklyAverageMinutes)分", accessory: nil)
            MetricTile(title: "连续天数", value: "\(snapshot.currentStreak)", accessory: "flame")
        }
    }
}

private struct StatsSnapshot {
    let totalHoursText: String
    let weeklyAverageMinutes: Int
    let currentStreak: Int
    let lastSevenDays: [DayStat]
    let annualActivityDays: [ActivityDay]
    let pieceTotals: [PieceStat]

    init(sessions: [PracticeSession], now: Date = Date(), calendar: Calendar = .current) {
        let totalSeconds = sessions.reduce(0) { $0 + $1.durationSeconds }
        totalHoursText = String(format: "%.1f", Double(totalSeconds) / 3600)

        var secondsByDay: [Date: Int] = [:]
        var secondsByPiece: [String: Int] = [:]
        for session in sessions {
            let day = calendar.startOfDay(for: session.startTime)
            secondsByDay[day, default: 0] += session.durationSeconds
            secondsByPiece[AppFormatters.pieceDisplayName(session.pieceNameSnapshot), default: 0] += session.durationSeconds
        }

        let week = Self.makeLastSevenDays(secondsByDay: secondsByDay, now: now, calendar: calendar)
        lastSevenDays = week
        weeklyAverageMinutes = week.reduce(0) { $0 + $1.minutes } / 7
        currentStreak = Self.makeCurrentStreak(secondsByDay: secondsByDay, now: now, calendar: calendar)
        annualActivityDays = Self.makeAnnualActivityDays(secondsByDay: secondsByDay, now: now, calendar: calendar)
        pieceTotals = secondsByPiece
            .map { name, seconds in PieceStat(name: name, minutes: seconds / 60) }
            .sorted { $0.minutes > $1.minutes }
            .prefix(3)
            .map { $0 }
    }

    private static func makeLastSevenDays(secondsByDay: [Date: Int], now: Date, calendar: Calendar) -> [DayStat] {
        (0..<7).reversed().map { offset in
            let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -offset, to: now) ?? now)
            let seconds = secondsByDay[day] ?? 0
            return DayStat(label: weekdayLabel(for: day, calendar: calendar), minutes: max(seconds / 60, 0))
        }
    }

    private static func makeCurrentStreak(secondsByDay: [Date: Int], now: Date, calendar: Calendar) -> Int {
        var streak = 0
        var day = calendar.startOfDay(for: now)

        while (secondsByDay[day] ?? 0) > 0 {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }

        return streak
    }

    private static func makeAnnualActivityDays(secondsByDay: [Date: Int], now: Date, calendar: Calendar) -> [ActivityDay] {
        guard
            let yearInterval = calendar.dateInterval(of: .year, for: now),
            let firstVisibleDay = calendar.date(byAdding: .day, value: -calendar.component(.weekday, from: yearInterval.start) + 1, to: yearInterval.start)
        else { return [] }

        return (0..<371).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: firstVisibleDay) else { return nil }
            let day = calendar.startOfDay(for: date)
            return ActivityDay(date: day, seconds: secondsByDay[day] ?? 0, isCurrentYear: yearInterval.contains(day), isFuture: day > now)
        }
    }

    private static func weekdayLabel(for date: Date, calendar: Calendar) -> String {
        let weekday = calendar.component(.weekday, from: date)
        return ["日", "一", "二", "三", "四", "五", "六"][weekday - 1]
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let accessory: String?

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(AppTheme.onSurfaceVariant)
                .frame(minHeight: 32)

            HStack(spacing: 5) {
                if let accessory {
                    Image(systemName: accessory)
                        .font(.system(size: 15, weight: .semibold))
                }

                Text(value)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(AppTheme.primary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 118)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
        }
        .shadow(color: AppTheme.primary.opacity(0.05), radius: 16, x: 0, y: 8)
    }
}

private struct AnnualActivityCard: View {
    let days: [ActivityDay]

    private var activeDays: Int {
        days.filter { $0.isCurrentYear && $0.seconds > 0 }.count
    }

    private var yearText: String {
        String(Calendar.current.component(.year, from: Date()))
    }

    var body: some View {
        StatsPanel {
            HStack(alignment: .firstTextBaseline) {
                Text("年度活跃")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AppTheme.onSurface)
                Spacer()
                Text("\(yearText) 年 \(activeDays) 天")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.onSurfaceVariant)
            }

            GeometryReader { proxy in
                let gap: CGFloat = 2.2
                let cell = min(5.8, max(3.5, (proxy.size.width - gap * 52) / 53))
                let weeks = days.chunked(into: 7)

                HStack(alignment: .top, spacing: gap) {
                    ForEach(weeks.indices, id: \.self) { weekIndex in
                        VStack(spacing: gap) {
                            ForEach(weeks[weekIndex]) { day in
                                RoundedRectangle(cornerRadius: cell * 0.28, style: .continuous)
                                    .fill(color(for: day))
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
            }
            .frame(height: 48)
            .padding(.top, 10)
            .accessibilityLabel("年度练习活跃图")
        }
    }

    private func color(for day: ActivityDay) -> Color {
        guard day.isCurrentYear, !day.isFuture else { return AppTheme.surfaceLow.opacity(0.65) }
        let minutes = day.seconds / 60

        switch minutes {
        case 0:
            return AppTheme.surfaceLow
        case 1..<30:
            return AppTheme.primaryContainer.opacity(0.72)
        case 30..<60:
            return Color(hex: "#43C87E").opacity(0.78)
        case 60..<120:
            return AppTheme.primary.opacity(0.68)
        default:
            return AppTheme.primary
        }
    }
}

private struct PracticeBreakdownCard: View {
    let pieces: [PieceStat]

    private var maxMinutes: Int {
        max(pieces.map(\.minutes).max() ?? 1, 1)
    }

    var body: some View {
        StatsPanel {
            Text("曲目投入")
                .font(.headline.weight(.bold))
                .foregroundStyle(AppTheme.onSurface)

            if pieces.isEmpty {
                    Text("开始练习后，这里会显示曲目投入占比。")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.onSurfaceVariant)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 18) {
                    ForEach(pieces) { piece in
                        VStack(spacing: 7) {
                            HStack {
                                Text(piece.name)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.onSurface)
                                    .lineLimit(1)

                                Spacer()

                                Text(String(format: "%.1fh", Double(piece.minutes) / 60))
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.onSurfaceVariant)
                            }

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(AppTheme.surfaceLow)

                                    Capsule()
                                        .fill(AppTheme.primary)
                                        .frame(width: proxy.size.width * CGFloat(piece.minutes) / CGFloat(maxMinutes))
                                }
                            }
                            .frame(height: 8)
                        }
                    }
                }
            }
        }
    }
}

private struct PracticeTrendCard: View {
    let days: [DayStat]
    let averageMinutes: Int

    private var maxMinutes: Int {
        max(days.map(\.minutes).max() ?? 1, 1)
    }

    var body: some View {
        StatsPanel(spacing: 18) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("练习趋势")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.primary)

                    Text("最近 7 天表现")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.onSurfaceVariant)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("日均")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.onSurfaceVariant)
                    Text("\(averageMinutes) 分钟")
                        .font(.title2.bold())
                        .foregroundStyle(AppTheme.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }

            Divider()
                .overlay(AppTheme.outline.opacity(0.12))

            HStack(alignment: .bottom, spacing: 14) {
                ForEach(days) { day in
                    VStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(LinearGradient(colors: [AppTheme.primaryContainer, AppTheme.primary], startPoint: .top, endPoint: .bottom))
                            .frame(height: barHeight(for: day.minutes))
                            .frame(maxHeight: 180, alignment: .bottom)

                        Text(day.label)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .frame(maxWidth: .infinity, maxHeight: 210, alignment: .bottom)
                }
            }
            .frame(height: 224)
        }
    }

    private func barHeight(for minutes: Int) -> CGFloat {
        guard minutes > 0 else { return 12 }
        return max(24, 180 * CGFloat(minutes) / CGFloat(maxMinutes))
    }
}

private struct StatsPanel<Content: View>: View {
    var spacing: CGFloat = 16
    let content: Content

    init(spacing: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppTheme.outline.opacity(0.8), lineWidth: 1)
        }
        .shadow(color: AppTheme.primary.opacity(0.05), radius: 16, x: 0, y: 8)
    }
}

private struct DayStat: Identifiable {
    let label: String
    let minutes: Int

    var id: String { label }
}

private struct PieceStat: Identifiable {
    let name: String
    let minutes: Int

    var id: String { name }
}

private struct ActivityDay: Identifiable {
    let date: Date
    let seconds: Int
    let isCurrentYear: Bool
    let isFuture: Bool

    var id: Date { date }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
