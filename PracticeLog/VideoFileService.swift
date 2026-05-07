import AVFoundation
import UIKit

enum VideoFileService {
    static var videosDirectory: URL {
        let directory = documentsDirectory.appendingPathComponent("PracticeVideos", isDirectory: true)
        createDirectoryIfNeeded(directory)
        return directory
    }

    static var thumbnailsDirectory: URL {
        let directory = documentsDirectory.appendingPathComponent("Thumbnails", isDirectory: true)
        createDirectoryIfNeeded(directory)
        return directory
    }

    static func newVideoURL() -> URL {
        videosDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
    }

    static func newTrimmedVideoURL() -> URL {
        videosDirectory.appendingPathComponent("trimmed-\(UUID().uuidString)").appendingPathExtension("mov")
    }

    static func thumbnailURL(for videoID: UUID) -> URL {
        thumbnailsDirectory.appendingPathComponent(videoID.uuidString).appendingPathExtension("jpg")
    }

    static func resolvedVideoURL(for video: PracticeVideo) -> URL {
        resolvedURL(storedPath: video.filePath, fallbackDirectory: videosDirectory)
    }

    static func resolvedThumbnailURL(for video: PracticeVideo) -> URL {
        if video.thumbnailPath.isEmpty {
            return thumbnailURL(for: video.id)
        }
        return resolvedURL(storedPath: video.thumbnailPath, fallbackDirectory: thumbnailsDirectory)
    }

    static func fileSize(at url: URL) -> Int64 {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return attributes?[.size] as? Int64 ?? 0
    }

    static func duration(of url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration) else { return 0 }
        return CMTimeGetSeconds(duration)
    }

    static func generateThumbnail(for videoURL: URL, destination: URL) async throws {
        let asset = AVURLAsset(url: videoURL)
        let duration = (try? await asset.load(.duration)) ?? .zero
        let durationSeconds = max(CMTimeGetSeconds(duration), 0)
        let requestedSeconds = min(0.5, durationSeconds * 0.1)
        let requestedTime = CMTime(seconds: requestedSeconds, preferredTimescale: 600)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 720, height: 720)
        let image = try await generator.image(at: requestedTime).image
        let uiImage = UIImage(cgImage: image)
        guard let data = uiImage.jpegData(compressionQuality: 0.82) else { return }
        try data.write(to: destination, options: [.atomic])
    }

    static func deleteVideo(_ video: PracticeVideo) {
        removeFileIfExists(resolvedVideoURL(for: video))
        removeFileIfExists(resolvedThumbnailURL(for: video))
    }

    private static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func createDirectoryIfNeeded(_ url: URL) {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private static func removeFileIfExists(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private static func resolvedURL(storedPath: String, fallbackDirectory: URL) -> URL {
        let storedURL = URL(fileURLWithPath: storedPath)
        if FileManager.default.fileExists(atPath: storedURL.path) {
            return storedURL
        }

        let fallbackURL = fallbackDirectory.appendingPathComponent(storedURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: fallbackURL.path) {
            return fallbackURL
        }

        return fallbackURL
    }
}
