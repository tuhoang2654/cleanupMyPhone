//
//  DuplicatePhotoGroup.swift
//  cleanupMyPhone
//

import Foundation

enum DuplicateMatchKind: String {
    case exactMetadata = "Trùng metadata (kích thước + dung lượng file)"
    case similarHash = "Gần giống (perceptual hash)"
}

/// Một nhóm ảnh nghi trùng / gần giống.
struct DuplicatePhotoGroup: Identifiable {
    let id = UUID()
    let kind: DuplicateMatchKind
    let assets: [MediaAssetRecord]

    var count: Int { assets.count }

    var estimatedRecoverableBytes: Int64 {
        // Giữ 1 ảnh, phần còn lại coi là có thể xóa (ước lượng cho UI).
        guard assets.count > 1 else { return 0 }
        let sorted = assets.sorted { $0.fileSizeBytes > $1.fileSizeBytes }
        return sorted.dropFirst().reduce(0) { $0 + $1.fileSizeBytes }
    }
}
