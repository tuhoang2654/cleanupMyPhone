//
//  AdvancedScanResult.swift
//  cleanupMyPhone
//
//  Kết quả tổng hợp sau Smart Clean — dùng cập nhật UI trên Main Thread.
//

import Foundation

struct AdvancedScanResult {
    let duplicateGroups: [DuplicatePhotoGroup]
    let largeVideos: [LargeVideoItem]
    let blurryPhotos: [BlurryPhotoItem]
    /// Screenshot cũ hơn ngưỡng danh sách (mặc định 30 ngày).
    let oldScreenshots: [MediaAssetRecord]
    /// Các mục Smart Rule gợi ý xóa (đã gộp, không trùng ID).
    let smartSuggestions: [SmartCleanSuggestion]

    let scannedPhotoCount: Int
    let scannedVideoCount: Int

    var duplicatePhotoCount: Int {
        duplicateGroups.reduce(0) { $0 + $1.count }
    }

    /// Tổng dung lượng ước tính có thể giải phóng nếu xóa theo gợi ý.
    var totalRecoverableBytes: Int64 {
        smartSuggestions.reduce(0) { $0 + $1.recoverableBytes }
    }

    var formattedRecoverableSize: String {
        ByteCountFormatter.string(fromByteCount: totalRecoverableBytes, countStyle: .file)
    }

    /// Chuyển sang `MediaScanResult` để tái dùng màn gallery hiện có (ảnh trùng + video lớn).
    var mediaScanResult: MediaScanResult {
        MediaScanResult(
            duplicateGroups: duplicateGroups,
            largeVideos: largeVideos,
            scannedPhotoCount: scannedPhotoCount,
            scannedVideoCount: scannedVideoCount
        )
    }
}
