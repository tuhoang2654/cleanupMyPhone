//
//  LargeVideoScanner.swift
//  cleanupMyPhone
//
//  Lọc video theo dung lượng file — sort giảm dần, lấy top N.
//

import Photos

final class LargeVideoScanner {

    /// Ngưỡng mặc định: 50 MB (có thể chỉnh trên UI sau).
    var minimumSizeBytes: Int64 = 50 * 1024 * 1024
    var maximumResults: Int = 100

    /// Quét trên background thread.
    func scan() -> [LargeVideoItem] {
        let videoAssets = PhotoLibraryFetcher.fetchVideoAssets()
        var items: [LargeVideoItem] = []
        items.reserveCapacity(videoAssets.count)

        for asset in videoAssets {
            let size = AssetResourceHelper.totalFileSizeBytes(for: asset)
            guard size >= minimumSizeBytes else { continue }

            items.append(LargeVideoItem(
                localIdentifier: asset.localIdentifier,
                fileSizeBytes: size,
                durationSeconds: asset.duration,
                creationDate: asset.creationDate
            ))
        }

        return items
            .sorted { $0.fileSizeBytes > $1.fileSizeBytes }
            .prefix(maximumResults)
            .map { $0 }
    }
}
