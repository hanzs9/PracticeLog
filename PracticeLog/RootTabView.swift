import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            NavigationStack {
                PracticeView()
            }
            .tabItem {
                Label("练习", systemImage: "timer")
            }

            NavigationStack {
                VideoLibraryView()
            }
            .tabItem {
                Label("视频库", systemImage: "play.rectangle.on.rectangle")
            }

            NavigationStack {
                RecordsView()
            }
            .tabItem {
                Label("记录", systemImage: "list.bullet.rectangle")
            }

            NavigationStack {
                StatsView()
            }
            .tabItem {
                Label("统计", systemImage: "chart.bar.xaxis")
            }
        }
        .tint(AppTheme.primary)
    }
}
