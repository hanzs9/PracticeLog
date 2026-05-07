import AVFoundation
import Observation
import SwiftUI

@Observable
final class VideoRecorder: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()
    var isConfigured = false
    var isRecording = false
    var recordingStartedAt: Date?
    var permissionDenied = false
    var lastError: String?

    private let output = AVCaptureMovieFileOutput()
    private let queue = DispatchQueue(label: "PracticeLog.VideoRecorder")
    private var activePosition: AVCaptureDevice.Position = .back
    private var completion: ((URL?) -> Void)?

    func configure() async {
        guard !isConfigured else { return }
        let granted = await requestPermissions()
        guard granted else {
            await MainActor.run { permissionDenied = true }
            return
        }

        queue.async {
            self.session.beginConfiguration()
            self.session.sessionPreset = .hd1920x1080
            self.session.inputs.forEach { self.session.removeInput($0) }
            self.session.outputs.forEach { self.session.removeOutput($0) }

            do {
                try self.addCamera(position: self.activePosition)
                try self.addMicrophone()
                if self.session.canAddOutput(self.output) {
                    self.session.addOutput(self.output)
                }
                self.session.commitConfiguration()
                DispatchQueue.main.async { self.isConfigured = true }
            } catch {
                self.session.commitConfiguration()
                DispatchQueue.main.async { self.lastError = error.localizedDescription }
            }
        }
    }

    func startSession() {
        queue.async {
            guard self.isConfigured, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    func stopSession() {
        queue.async {
            guard self.session.isRunning, !self.isRecording else { return }
            self.session.stopRunning()
        }
    }

    func switchCamera() {
        queue.async {
            self.activePosition = self.activePosition == .back ? .front : .back
            self.session.beginConfiguration()
            self.session.inputs
                .filter { ($0 as? AVCaptureDeviceInput)?.device.hasMediaType(.video) == true }
                .forEach { self.session.removeInput($0) }
            do {
                try self.addCamera(position: self.activePosition)
            } catch {
                DispatchQueue.main.async { self.lastError = error.localizedDescription }
            }
            self.session.commitConfiguration()
        }
    }

    func startRecording() {
        guard !isRecording else { return }
        let url = VideoFileService.newVideoURL()
        recordingStartedAt = Date()
        isRecording = true
        output.startRecording(to: url, recordingDelegate: self)
    }

    func stopRecording(completion: @escaping (URL?) -> Void) {
        guard isRecording else {
            completion(nil)
            return
        }
        self.completion = completion
        output.stopRecording()
    }

    private func requestPermissions() async -> Bool {
        async let camera = AVCaptureDevice.requestAccess(for: .video)
        async let microphone = AVCaptureDevice.requestAccess(for: .audio)
        let cameraGranted = await camera
        let microphoneGranted = await microphone
        return cameraGranted && microphoneGranted
    }

    private func addCamera(position: AVCaptureDevice.Position) throws {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            throw RecorderError.cameraUnavailable
        }
        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else { throw RecorderError.cannotAddInput }
        session.addInput(input)
    }

    private func addMicrophone() throws {
        guard let device = AVCaptureDevice.default(for: .audio) else { return }
        let input = try AVCaptureDeviceInput(device: device)
        if session.canAddInput(input) {
            session.addInput(input)
        }
    }
}

extension VideoRecorder: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.isRecording = false
            self.recordingStartedAt = nil
            self.lastError = error?.localizedDescription
            self.completion?(error == nil ? outputFileURL : nil)
            self.completion = nil
        }
    }
}

enum RecorderError: LocalizedError {
    case cameraUnavailable
    case cannotAddInput

    var errorDescription: String? {
        switch self {
        case .cameraUnavailable:
            "无法找到可用摄像头。"
        case .cannotAddInput:
            "无法配置摄像头输入。"
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var videoPreviewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}
