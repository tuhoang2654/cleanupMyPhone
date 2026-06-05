//
//  BlurDetector.swift
//  cleanupMyPhone
//
//  Đo độ mờ bằng **Variance of Laplacian** trên thumbnail nhỏ.
//  Chỉ gọi từ background queue (PHImageManager + CoreGraphics).
//

import Photos
import UIKit

enum BlurDetector {

    /// Dưới ngưỡng này → coi là «mờ nặng» (có thể tinh chỉnh theo thư viện thật).
    static let heavyBlurThreshold: Double = 80.0

    // MARK: - Laplacian variance

    /// Tính độ sắc nét từ UIImage đã có sẵn (grayscale + kernel 3×3).
    static func sharpnessScore(from image: UIImage) -> Double? {
        guard let cgImage = image.cgImage else { return nil }

        let width = 64
        let height = 64
        let colorSpace = CGColorSpaceCreateDeviceGray()
        var pixels = [UInt8](repeating: 0, count: width * height)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        // Kernel Laplacian 3×3: [0 1 0; 1 -4 1; 0 1 0]
        var sum: Double = 0
        var sumSq: Double = 0
        var count = 0

        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                func p(_ dx: Int, _ dy: Int) -> Double {
                    Double(pixels[(y + dy) * width + (x + dx)])
                }
                let lap = p(0, -1) + p(-1, 0) + p(1, 0) + p(0, 1) - 4 * p(0, 0)
                sum += lap
                sumSq += lap * lap
                count += 1
            }
        }

        guard count > 0 else { return nil }
        let mean = sum / Double(count)
        let variance = (sumSq / Double(count)) - (mean * mean)
        return max(variance, 0)
    }

    // MARK: - PhotoKit

    /// Tải thumbnail đồng bộ và trả về điểm sắc nét. Gọi từ `AppDispatchQueues.imageProcessing`.
    static func sharpnessScore(for asset: PHAsset) -> Double? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = true

        var score: Double?
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 64, height: 64),
            contentMode: .aspectFill,
            options: options
        ) { image, info in
            let cancelled = (info?[PHImageCancelledKey] as? Bool) == true
            let error = info?[PHImageErrorKey] as? Error
            if cancelled || error != nil { return }
            guard let image else { return }
            score = sharpnessScore(from: image)
        }
        return score
    }

    static func isHeavilyBlurred(score: Double) -> Bool {
        score < heavyBlurThreshold
    }
}
