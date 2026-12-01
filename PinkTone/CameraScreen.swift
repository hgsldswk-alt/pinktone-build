import AVFoundation
import CoreImage
import SwiftUI

struct CameraScreen: View {
    let recipe: Recipe
    let limit: Int?
    let close: () -> Void
    let done: ([URL]) -> Void

    @StateObject private var camera = LiveToneCamera()
    @State private var shots: [URL] = []

    private var full: Bool { limit.map { shots.count >= $0 } ?? false }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L.t("camera.title")) {
                HeaderButton(icon: "xmark", title: L.t("nav.close"), id: "closeCamera") {
                    shots.forEach { try? FileManager.default.removeItem(at: $0) }
                    close()
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(Theme.ink)
                if let frame = camera.frame {
                    Image(decorative: frame, scale: 1, orientation: .right)
                        .resizable().scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: camera.denied ? "camera.badge.ellipsis" : "camera")
                            .font(.system(size: 38, weight: .semibold))
                        Text(L.t(camera.denied ? "camera.denied" : (camera.unavailable ? "camera.unavailable" : "camera.starting")))
                            .font(.subheadline).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.white.opacity(0.85)).padding(24)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("camera.status")
                }
                VStack {
                    HStack {
                        Label(L.t("camera.live"), systemImage: "sparkles")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                        Spacer()
                    }
                    Spacer()
                }
                .padding(12)
            }
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)
            HStack(spacing: 28) {
                Text(L.f("camera.count", shots.count))
                    .font(.subheadline.weight(.semibold)).frame(width: 84, alignment: .leading)
                    .accessibilityIdentifier("camera.count")
                Button {
                    camera.capture { url in if let url { shots.append(url) } }
                } label: {
                    Circle().fill(.white).frame(width: 66, height: 66)
                        .overlay { Circle().strokeBorder(Theme.rose, lineWidth: 5) }
                        .padding(4)
                        .overlay { Circle().strokeBorder(Theme.line, lineWidth: 2) }
                }
                .buttonStyle(.plain)
                .disabled(camera.frame == nil || full)
                .accessibilityLabel(L.t("camera.shutter")).accessibilityIdentifier("camera.shutter")
                Button(L.t("camera.done")) { done(shots) }
                    .font(.headline).foregroundStyle(Theme.roseText)
                    .frame(width: 84, height: 44, alignment: .trailing)
                    .disabled(shots.isEmpty)
                    .accessibilityIdentifier("camera.done")
            }
            .padding(.vertical, 18)
            if full {
                Text(L.t("camera.full")).toneNote().padding(.bottom, 8)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear { camera.start(recipe: recipe) }
        .onDisappear { camera.stop() }
    }
}

final class LiveToneCamera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    @Published var frame: CGImage?
    @Published var denied = false
    @Published var unavailable = false

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "pinktone.camera")
    private let photo = AVCapturePhotoOutput()
    private let engine = ToneEngine()
    private var recipe = Recipe()
    private var configured = false
    private var pending: ((URL?) -> Void)?

    func start(recipe: Recipe) {
        queue.async { [self] in self.recipe = recipe }
        Task { @MainActor in
            var status = AVCaptureDevice.authorizationStatus(for: .video)
            if status == .notDetermined {
                status = await AVCaptureDevice.requestAccess(for: .video) ? .authorized : .denied
            }
            guard status == .authorized else { denied = true; return }
            queue.async { [self] in
                if !configured { configure() }
                if configured && !session.isRunning { session.startRunning() }
            }
        }
    }

    func stop() {
        queue.async { [self] in if session.isRunning { session.stopRunning() } }
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            DispatchQueue.main.async { self.unavailable = true }
            return
        }
        session.beginConfiguration()
        session.sessionPreset = .photo
        let video = AVCaptureVideoDataOutput()
        video.alwaysDiscardsLateVideoFrames = true
        video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        video.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddInput(input), session.canAddOutput(video), session.canAddOutput(photo) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.unavailable = true }
            return
        }
        session.addInput(input)
        session.addOutput(video)
        session.addOutput(photo)
        session.commitConfiguration()
        configured = true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let image = engine.live(CIImage(cvPixelBuffer: buffer), recipe: recipe, maxSide: 1280)
        DispatchQueue.main.async { self.frame = image }
    }

    func capture(_ finished: @escaping (URL?) -> Void) {
        queue.async { [self] in
            guard configured, pending == nil else { DispatchQueue.main.async { finished(nil) }; return }
            pending = finished
            photo.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        var url: URL?
        if error == nil, let data = photo.fileDataRepresentation() {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("camera-\(UUID().uuidString).jpg")
            if (try? data.write(to: file)) != nil { url = file }
        }
        let done = pending
        pending = nil
        DispatchQueue.main.async { done?(url) }
    }
}
