//
//  BlurryPhotoScanner.swift
//  cleanupMyPhone
//
//  Quét ảnh mờ bằng Laplacian variance — concurrent + semaphore giới hạn RAM.
//  Gọi từ background (AdvancedScanManager / DispatchGroup).
//

import Photos

final class BlurryPhotoScanner {

    /// Giới hạn số ảnh gần đây cần phân tích (tránh quét 10k+ ảnh trên máy thật).
    var maximumAssetsToAnalyze: Int = 800
    var maximumResults: Int = 150

    func scan() -> [BlurryPhotoItem] {
        var imageAssets = PhotoLibraryFetcher.fetchImageAssets()
        if imageAssets.count > maximumAssetsToAnalyze {
            imageAssets = Array(imageAssets.prefix(maximumAssetsToAnalyze))
        }
        guard !imageAssets.isEmpty else { return [] }

        var blurry: [BlurryPhotoItem] = []
        let lock = NSLock()
        let semaphore = DispatchSemaphore(value: 4)
        let group = DispatchGroup()

        for asset in imageAssets {
            // Bỏ qua screenshot — xử lý ở nhánh OldScreenshot.
            if asset.mediaSubtypes.contains(.photoScreenshot) { continue }

            group.enter()
            AppDispatchQueues.imageProcessing.async {
                semaphore.wait()
                defer {
                    semaphore.signal()
                    group.leave()
                }

                guard let score = BlurDetector.sharpnessScore(for: asset),
                      BlurDetector.isHeavilyBlurred(score: score) else { return }

                let size = AssetResourceHelper.totalFileSizeBytes(for: asset)
                let item = BlurryPhotoItem(
                    localIdentifier: asset.localIdentifier,
                    pixelWidth: asset.pixelWidth,
                    pixelHeight: asset.pixelHeight,
                    fileSizeBytes: size,
                    creationDate: asset.creationDate,
                    sharpnessScore: score
                )

                lock.lock()
                blurry.append(item)
                lock.unlock()
            }
        }

        group.wait()

        return blurry
            .sorted { $0.sharpnessScore < $1.sharpnessScore }
            .prefix(maximumResults)
            .map { $0 }
    }
}
