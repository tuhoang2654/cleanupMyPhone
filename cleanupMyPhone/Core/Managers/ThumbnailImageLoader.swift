//
//  ThumbnailImageLoader.swift
//  cleanupMyPhone
//
//  Tải thumbnail PhotoKit trên background, cache RAM, throttle request.
//  Callback UI luôn về main thread.
//

import Photos
import UIKit

final class ThumbnailImageLoader {

    static let shared = ThumbnailImageLoader()

    private let cachingManager = PHCachingImageManager()
    private let cache = NSCache<NSString, UIImage>()
    private let requestLock = NSLock()
    private var requestIDs: [String: PHImageRequestID] = [:]

    private init() {
        cache.countLimit = 300
        cache.totalCostLimit = 80 * 1024 * 1024
    }

    // MARK: - Request

    @discardableResult
    func loadThumbnail(
        localIdentifier: String,
        targetSize: CGSize,
        isVideo: Bool = false,
        completion: @escaping (UIImage?) -> Void
    ) -> PHImageRequestID? {
        let cacheKey = cacheKey(identifier: localIdentifier, size: targetSize) as NSString

        if let cached = cache.object(forKey: cacheKey) {
            AppDispatchQueues.main.async { completion(cached) }
            return nil
        }

        guard let asset = PHAsset.fetchAssets(
            withLocalIdentifiers: [localIdentifier],
            options: nil
        ).firstObject else {
            AppDispatchQueues.main.async { completion(nil) }
            return nil
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false

        let requestID = cachingManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        ) { [weak self] image, info in
            guard let self else { return }

            let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) == true
            let cancelled = (info?[PHImageCancelledKey] as? Bool) == true
            if cancelled { return }

            if let image, !degraded {
                let cost = image.pngData()?.count ?? 1
                self.cache.setObject(image, forKey: cacheKey, cost: cost)
            }

            if degraded && image == nil { return }

            AppDispatchQueues.main.async {
                completion(image)
            }
        }

        requestLock.lock()
        requestIDs[localIdentifier] = requestID
        requestLock.unlock()

        return requestID
    }

    func cancelLoad(for localIdentifier: String) {
        requestLock.lock()
        let requestID = requestIDs.removeValue(forKey: localIdentifier)
        requestLock.unlock()

        if let requestID {
            cachingManager.cancelImageRequest(requestID)
        }
    }

    // MARK: - Prefetch (cuộn mượt ~60 FPS)

    func startCaching(identifiers: [String], targetSize: CGSize) {
        let assets = fetchAssets(identifiers: identifiers)
        guard !assets.isEmpty else { return }

        cachingManager.startCachingImages(
            for: assets,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: nil
        )
    }

    func stopCaching(identifiers: [String], targetSize: CGSize) {
        let assets = fetchAssets(identifiers: identifiers)
        guard !assets.isEmpty else { return }

        cachingManager.stopCachingImages(
            for: assets,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: nil
        )
    }

    func clearMemoryCache() {
        cache.removeAllObjects()
    }

    // MARK: - Helpers

    private func cacheKey(identifier: String, size: CGSize) -> String {
        "\(identifier)_\(Int(size.width))x\(Int(size.height))"
    }

    private func fetchAssets(identifiers: [String]) -> [PHAsset] {
        let result = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        var assets: [PHAsset] = []
        result.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }
        return assets
    }
}
