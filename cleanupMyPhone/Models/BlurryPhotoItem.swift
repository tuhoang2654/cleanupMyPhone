//
//  BlurryPhotoItem.swift
//  cleanupMyPhone
//
//  Ảnh bị phát hiện mờ — đi kèm điểm sắc nét (Laplacian variance).
//  Giá trị càng **thấp** → ảnh càng mờ.
//

import Foundation

struct BlurryPhotoItem: Identifiable, Hashable {
    let localIdentifier: String
    let pixelWidth: Int
    let pixelHeight: Int
    let fileSizeBytes: Int64
    let creationDate: Date?
    /// Độ sắc nét (variance of Laplacian). So sánh với `BlurDetector.heavyBlurThreshold`.
    let sharpnessScore: Double

    var id: String { localIdentifier }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}
