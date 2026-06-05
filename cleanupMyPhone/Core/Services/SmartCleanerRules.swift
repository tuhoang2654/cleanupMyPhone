//
//  SmartCleanerRules.swift
//  cleanupMyPhone
//
//  Thuật toán «Gợi ý thông minh» — chạy trên background sau khi 4 nhánh quét xong.
//  Không đụng UIKit; kết quả đưa về Main Thread qua AdvancedScanManager.
//

import Foundation

enum ScanThresholds {
    /// Tab / danh sách «Screenshot cũ» (Feature 2).
    static let oldScreenshotListDays = 30
    /// Smart Clean: screenshot cũ hơn 3 tháng → nên xóa.
    static let smartOldScreenshotDays = 90
}

enum SmartCleanerRules {

    struct RawPayload {
        let duplicateGroups: [DuplicatePhotoGroup]
        let blurryPhotos: [BlurryPhotoItem]
        let screenshotAssets: [MediaAssetRecord]
    }

    // MARK: - Smart suggestions (Feature 1)

    /// Gộp các rule, ưu tiên lý do đầu tiên nếu một asset khớp nhiều rule.
    static func buildSuggestions(from payload: RawPayload) -> [SmartCleanSuggestion] {
        var byID: [String: SmartCleanSuggestion] = [:]
        let calendar = Calendar.current
        let screenshotCutoff = calendar.date(
            byAdding: .day,
            value: -ScanThresholds.smartOldScreenshotDays,
            to: Date()
        ) ?? Date.distantPast

        // Rule 1: Screenshot > 3 tháng
        for record in payload.screenshotAssets {
            guard let created = record.creationDate, created < screenshotCutoff else { continue }
            insert(
                SmartCleanSuggestion(asset: record, reason: .oldScreenshot),
                into: &byID
            )
        }

        // Rule 2: Ảnh mờ nặng
        for item in payload.blurryPhotos where BlurDetector.isHeavilyBlurred(score: item.sharpnessScore) {
            let record = MediaAssetRecord(
                localIdentifier: item.localIdentifier,
                pixelWidth: item.pixelWidth,
                pixelHeight: item.pixelHeight,
                creationDate: item.creationDate,
                fileSizeBytes: item.fileSizeBytes
            )
            insert(
                SmartCleanSuggestion(asset: record, reason: .heavyBlur),
                into: &byID
            )
        }

        // Rule 3: Trong nhóm trùng — giữ 1 ảnh «nét nhất», đánh dấu phần còn lại.
        // Ở đây dùng fileSizeBytes làm proxy (ảnh gốc thường lớn hơn bản nén).
        // Production: có thể thay bằng sharpnessScore Laplacian cho từng asset trong nhóm.
        for group in payload.duplicateGroups where group.count >= 2 {
            let keeper = group.assets.max(by: { $0.fileSizeBytes < $1.fileSizeBytes })
            let keeperID = keeper?.localIdentifier
            for asset in group.assets where asset.localIdentifier != keeperID {
                insert(
                    SmartCleanSuggestion(asset: asset, reason: .duplicateCopy),
                    into: &byID
                )
            }
        }

        return byID.values.sorted { $0.recoverableBytes > $1.recoverableBytes }
    }

    private static func insert(_ suggestion: SmartCleanSuggestion, into map: inout [String: SmartCleanSuggestion]) {
        if map[suggestion.id] == nil {
            map[suggestion.id] = suggestion
        }
    }
}
