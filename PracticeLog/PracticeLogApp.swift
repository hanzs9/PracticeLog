import SwiftData
import SwiftUI

@main
struct PracticeLogApp: App {
    private let modelContainer: ModelContainer

    init() {
        do {
            modelContainer = try ModelContainer(
                for: PracticeSession.self,
                Piece.self,
                MoodTag.self,
                PracticeVideo.self
            )
        } catch {
            fatalError("Unable to create SwiftData container: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .modelContainer(modelContainer)
                .task {
                    await SeedData.ensureDefaultMoods(in: modelContainer.mainContext)
                }
        }
    }
}
