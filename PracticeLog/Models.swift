import Foundation
import SwiftData
import SwiftUI

@Model
final class PracticeSession {
    @Attribute(.unique) var id: UUID
    var startTime: Date
    var durationSeconds: Int
    var pieceID: UUID?
    var pieceNameSnapshot: String?
    var moodID: UUID?
    var moodNameSnapshot: String?
    var note: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        startTime: Date,
        durationSeconds: Int,
        pieceID: UUID? = nil,
        pieceNameSnapshot: String? = nil,
        moodID: UUID? = nil,
        moodNameSnapshot: String? = nil,
        note: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.startTime = startTime
        self.durationSeconds = durationSeconds
        self.pieceID = pieceID
        self.pieceNameSnapshot = pieceNameSnapshot
        self.moodID = moodID
        self.moodNameSnapshot = moodNameSnapshot
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

@Model
final class Piece {
    @Attribute(.unique) var id: UUID
    var name: String
    var category: String
    var isArchived: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        category: String = "",
        isArchived: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

@Model
final class MoodTag {
    @Attribute(.unique) var id: UUID
    var name: String
    var symbolName: String
    var colorHex: String
    var sortOrder: Int
    var isDefault: Bool

    init(
        id: UUID = UUID(),
        name: String,
        symbolName: String,
        colorHex: String,
        sortOrder: Int,
        isDefault: Bool = true
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.isDefault = isDefault
    }
}

@Model
final class PracticeVideo {
    @Attribute(.unique) var id: UUID
    var filePath: String
    var thumbnailPath: String
    var durationSeconds: Double
    var fileSizeBytes: Int64
    var recordedAt: Date
    var pieceID: UUID?
    var pieceNameSnapshot: String?
    var sessionID: UUID?
    var isBestTake: Bool
    var trimStartSeconds: Double?
    var trimEndSeconds: Double?
    var note: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        filePath: String,
        thumbnailPath: String = "",
        durationSeconds: Double,
        fileSizeBytes: Int64,
        recordedAt: Date = Date(),
        pieceID: UUID? = nil,
        pieceNameSnapshot: String? = nil,
        sessionID: UUID? = nil,
        isBestTake: Bool = false,
        trimStartSeconds: Double? = nil,
        trimEndSeconds: Double? = nil,
        note: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.filePath = filePath
        self.thumbnailPath = thumbnailPath
        self.durationSeconds = durationSeconds
        self.fileSizeBytes = fileSizeBytes
        self.recordedAt = recordedAt
        self.pieceID = pieceID
        self.pieceNameSnapshot = pieceNameSnapshot
        self.sessionID = sessionID
        self.isBestTake = isBestTake
        self.trimStartSeconds = trimStartSeconds
        self.trimEndSeconds = trimEndSeconds
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

enum SeedData {
    @MainActor
    static func ensureDefaultMoods(in context: ModelContext) async {
        let descriptor = FetchDescriptor<MoodTag>()
        guard let count = try? context.fetchCount(descriptor), count == 0 else { return }

        let moods = [
            MoodTag(name: "完美达成", symbolName: "sparkles", colorHex: "#34C759", sortOrder: 0),
            MoodTag(name: "轻轻松松", symbolName: "leaf", colorHex: "#30D158", sortOrder: 1),
            MoodTag(name: "继续战斗", symbolName: "flame", colorHex: "#FF9F0A", sortOrder: 2),
            MoodTag(name: "不容易", symbolName: "mountain.2", colorHex: "#64D2FF", sortOrder: 3),
            MoodTag(name: "好艰难", symbolName: "cloud.rain", colorHex: "#5E5CE6", sortOrder: 4),
            MoodTag(name: "一言难尽", symbolName: "ellipsis.bubble", colorHex: "#BF5AF2", sortOrder: 5),
            MoodTag(name: "筋疲力尽", symbolName: "battery.25percent", colorHex: "#FF453A", sortOrder: 6),
            MoodTag(name: "奖励自己", symbolName: "gift", colorHex: "#FFD60A", sortOrder: 7)
        ]

        moods.forEach(context.insert)
        try? context.save()
    }
}
