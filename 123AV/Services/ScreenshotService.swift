import AVFoundation
import CoreImage
import Photos
import UIKit

enum ScreenshotService {
    static func capture(item: AVPlayerItem?, time: CMTime, videoOutput: AVPlayerItemVideoOutput?) async -> UIImage? {
        if let videoOutput,
           videoOutput.hasNewPixelBuffer(forItemTime: time),
           let buffer = videoOutput.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil),
           let image = image(from: buffer) {
            return image
        }

        guard let asset = item?.asset else { return nil }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        if let result = try? await generator.image(at: time) {
            return UIImage(cgImage: result.image)
        }
        return nil
    }

    private static func image(from pixelBuffer: CVPixelBuffer) -> UIImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    static func saveToPhotos(_ image: UIImage) async -> Bool {
        let status = await requestAddOnlyAuthorization()
        guard status == .authorized || status == .limited else { return false }
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { success, _ in
                continuation.resume(returning: success)
            })
        }
    }

    private static func requestAddOnlyAuthorization() async -> PHAuthorizationStatus {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                continuation.resume(returning: status)
            }
        }
    }
}
