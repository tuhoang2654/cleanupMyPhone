//
//  OldScreenshotScanner.swift
//  cleanupMyPhone
//
//  Feature 2: Lọc screenshot cũ qua PhotoKit + GCD.
//  - Fetch: `mediaSubtype` chứa `.photoScreenshot`
//  - Lọc: `creationDate` cũ hơn N ngày (mặc định 30)
//

import Foundation
import Photos

final class OldScreenshotScanner {

    /// Số ngày: ảnh chụp trước mốc này được coi là «cũ».
    var minimumAgeDays: Int = ScanThresholds.oldScreenshotListDays

    // MARK: - Đồng bộ (dùng trong DispatchGroup của AdvancedScanManager)

    /// Chạy trên **background queue**. Trả về danh sách đã lọc.
    func scan() -> [MediaAssetRecord] {
        let assets = PhotoLibraryFetcher.fetchScreenshotAssets()
        let cutoff = cutoffDate()
        return filterOldScreenshots(from: assets, olderThan: cutoff)
    }

    // MARK: - Bất đồng bộ (Feature 2 — demo GCD rõ ràng cho phỏng vấn)

    /// Fetch trên caller thread (PhotoKit nhanh), **lọc** trên background, **completion** trên main.
    func scanAsync(completion: @escaping ([MediaAssetRecord]) -> Void) {
        let assets = PhotoLibraryFetcher.fetchScreenshotAssets()
        let cutoff = cutoffDate()

        DispatchQueue.global(qos: .userInitiated).async {
            let filtered = Self.filterRecords(
                from: assets,
                olderThan: cutoff
            )
            DispatchQueue.main.async {
                completion(filtered)
            }
        }
    }

    // MARK: - Private

    private func cutoffDate() -> Date {
        Calendar.current.date(byAdding: .day, value: -minimumAgeDays, to: Date()) ?? Date.distantPast
    }

    private func filterOldScreenshots(from assets: [PHAsset], olderThan cutoff: Date) -> [MediaAssetRecord] {
        Self.filterRecords(from: assets, olderThan: cutoff)
    }

    private static func filterRecords(from assets: [PHAsset], olderThan cutoff: Date) -> [MediaAssetRecord] {
        assets.compactMap { asset -> MediaAssetRecord? in
            guard let created = asset.creationDate, created < cutoff else { return nil }
            let size = AssetResourceHelper.totalFileSizeBytes(for: asset)
            return MediaAssetRecord(asset: asset, fileSizeBytes: size)
        }
        .sorted { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }
    }
}
