//
//  SmartCleanSuggestion.swift
//  cleanupMyPhone
//
//  Một mục được thuật toán Smart Rule đánh dấu «Nên xóa».
//

import Foundation

enum SmartCleanReason: String, CaseIterable {
    case oldScreenshot = "Ảnh chụp màn hình cũ (> 3 tháng)"
    case heavyBlur = "Ảnh mờ nặng"
    case duplicateCopy = "Bản sao trùng (giữ ảnh nét nhất trong nhóm)"

    var displayTitle: String { rawValue }
}

struct SmartCleanSuggestion: Identifiable, Hashable {
    let asset: MediaAssetRecord
    let reason: SmartCleanReason

    var id: String { asset.localIdentifier }

    var recoverableBytes: Int64 { asset.fileSizeBytes }
}
