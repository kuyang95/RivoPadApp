import CoreImage
import Foundation
import ImageIO
@preconcurrency import StreamWebRTC

nonisolated final class
    VisionLinkVideoFrameSampler:
    NSObject,
    RTCVideoRenderer,
    @unchecked Sendable
{
    typealias ResultHandler =
        @MainActor @Sendable
            (Result<CGImage, Error>) -> Void
    typealias FrameHandler =
        @MainActor @Sendable () -> Void

    private let lock = NSLock()
    private let conversionQueue =
        DispatchQueue(
            label:
                "net.rivo.visionlink.live-reading-frame",
            qos: .userInitiated
        )
    // Only the serial conversion queue touches these lazy resources.
    private lazy var converter = RTCVideoFrameConverter()
    private lazy var renderContext = CIContext(options: [.cacheIntermediates: false])
    private let handler: ResultHandler
    private let frameHandler: FrameHandler
    private var frameRequested = false
    private var generation = 0
    private var lastHeartbeatNanoseconds:
        UInt64 = 0

    private static let heartbeatIntervalNanoseconds:
        UInt64 = 1_000_000_000

    init(
        frameHandler:
            @escaping FrameHandler,
        handler: @escaping ResultHandler
    ) {
        self.frameHandler = frameHandler
        self.handler = handler
        super.init()
    }

    func requestFrame() {
        lock.lock()
        frameRequested = true
        lock.unlock()
    }

    func cancelRequest() {
        lock.lock()
        frameRequested = false
        generation &+= 1
        lastHeartbeatNanoseconds = 0
        lock.unlock()
    }

    func setSize(_ size: CGSize) {}

    func renderFrame(
        _ frame: RTCVideoFrame?
    ) {
        guard let frame else {
            return
        }

        let now =
            DispatchTime.now()
            .uptimeNanoseconds
        lock.lock()
        let shouldReportHeartbeat =
            lastHeartbeatNanoseconds == 0
            || now &- lastHeartbeatNanoseconds
                >= Self
                .heartbeatIntervalNanoseconds
        if shouldReportHeartbeat {
            lastHeartbeatNanoseconds = now
        }
        let shouldConvertFrame =
            frameRequested
        if shouldConvertFrame {
            frameRequested = false
        }
        let requestedGeneration = generation
        lock.unlock()

        if shouldReportHeartbeat {
            Task { @MainActor in
                frameHandler()
            }
        }

        guard shouldConvertFrame else {
            return
        }

        conversionQueue.async { [weak self] in
            guard let self, self.isCurrent(requestedGeneration) else {
                return
            }
            let result = Result {
                try self.makeCGImage(
                    from: frame
                )
            }
            Task { @MainActor in
                guard self.isCurrent(requestedGeneration) else { return }
                self.handler(result)
            }
        }
    }

    private func isCurrent(
        _ requestedGeneration: Int
    ) -> Bool {
        lock.lock()
        let current =
            requestedGeneration == generation
        lock.unlock()
        return current
    }

    private func makeCGImage(
        from frame: RTCVideoFrame
    ) throws -> CGImage {
        guard let pixelBuffer =
                converter.copyPixelBuffer(
                    from: frame,
                    targetSize: .zero
                )
        else {
            throw VisionLinkVideoFrameSamplerError
                .conversionFailed
        }

        let source = CIImage(
            cvPixelBuffer: pixelBuffer
        )
        let oriented = source.oriented(
            Self.orientation(for: frame.rotation)
        )
        guard let image = renderContext.createCGImage(
            oriented,
            from: oriented.extent
        ) else {
            throw VisionLinkVideoFrameSamplerError
                .conversionFailed
        }
        return image
    }

    private static func orientation(
        for rotation: RTCVideoRotation
    ) -> CGImagePropertyOrientation {
        switch rotation {
        case ._0:
            return .up
        case ._90:
            return .right
        case ._180:
            return .down
        case ._270:
            return .left
        @unknown default:
            return .up
        }
    }
}

nonisolated enum
    VisionLinkVideoFrameSamplerError:
    Error,
    LocalizedError,
    Equatable
{
    case conversionFailed

    var errorDescription: String? {
        AppLocalization.string(
            "카메라 화면을 읽을 이미지로 변환하지 못했습니다."
        )
    }
}
