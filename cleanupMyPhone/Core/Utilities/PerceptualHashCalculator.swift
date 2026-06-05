//
//  PerceptualHashCalculator.swift
//  cleanupMyPhone
//
//  dHash (difference hash) — so sánh ảnh **gần giống** mà không cần từng pixel giống hệt.
//  Chạy trên background; thumbnail nhỏ qua PHImageManager.
//

import Photos
import UIKit

enum PerceptualHashCalculator {

    /// Ngưỡng Hamming: càng nhỏ càng khắt khe (0 = gần như giống hệt).
    static let similarHammingThreshold = 10

    // MARK: - dHash

    /// Tính hash 64-bit từ UIImage đã resize ~ 9×8 grayscale.
    static func dHash(from image: UIImage) -> UInt64? {
        guard let cgImage = image.cgImage else { return nil }

        let width = 9
        let height = 8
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

        var hash: UInt64 = 0
        var bitIndex = 0
        for y in 0..<height {
            for x in 0..<(width - 1) {
                let left = pixels[y * width + x]
                let right = pixels[y * width + x + 1]
                if left > right {
                    hash |= (1 << bitIndex)
                }
                bitIndex += 1
            }
        }
        return hash
    }

    static func hammingDistance(_ lhs: UInt64, _ rhs: UInt64) -> Int {
        (lhs ^ rhs).nonzeroBitCount
    }

    // MARK: - PhotoKit thumbnail (đồng bộ — gọi từ background queue)

    /// Tải thumbnail nhỏ và tính dHash. `isSynchronous = true` khi đã ở background.
    static func hash(for asset: PHAsset) -> UInt64? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = true

        var resultHash: UInt64?
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 9, height: 8),
            contentMode: .aspectFill,
            options: options
        ) { image, info in
            let cancelled = (info?[PHImageCancelledKey] as? Bool) == true
            let error = info?[PHImageErrorKey] as? Error
            if cancelled || error != nil {
                return
            }
            guard let image else { return }
            resultHash = dHash(from: image)
        }
        return resultHash
    }
}
