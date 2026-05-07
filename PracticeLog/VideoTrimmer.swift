import AVFoundation

enum VideoTrimmer {
    static func trim(sourceURL: URL, start: Double, end: Double) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        let duration = try await asset.load(.duration)
        let assetSeconds = CMTimeGetSeconds(duration)
        let safeStart = max(0, min(start, assetSeconds))
        let safeEnd = max(safeStart + 1, min(end, assetSeconds))
        let timeRange = CMTimeRange(
            start: CMTime(seconds: safeStart, preferredTimescale: 600),
            end: CMTime(seconds: safeEnd, preferredTimescale: 600)
        )

        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            throw TrimError.exportUnavailable
        }

        let destination = VideoFileService.newTrimmedVideoURL()
        export.timeRange = timeRange
        try await export.export(to: destination, as: .mov)

        return destination
    }
}

enum TrimError: LocalizedError {
    case exportUnavailable
    case exportFailed

    var errorDescription: String? {
        switch self {
        case .exportUnavailable:
            "当前视频无法裁剪。"
        case .exportFailed:
            "视频裁剪导出失败。"
        }
    }
}
