//
//  MediaAssetRecord.swift
//  cleanupMyPhone
//

import Photos

/// Bản ghi nhẹ — chỉ metadata, không giữ `UIImage` trong RAM.
struct MediaAssetRecord: Identifiable, Hashable {
    let localIdentifier: String
    let pixelWidth: Int
    let pixelHeight: Int
    let creationDate: Date?
    /// Dung lượng file (bytes) — đọc từ PHAssetResource trên background.
    let fileSizeBytes: Int64
    /// dHash 64-bit — nil nếu chưa tính hoặc lỗi tải thumbnail.
    var perceptualHash: UInt64?

    var id: String { localIdentifier }

    init(asset: PHAsset, fileSizeBytes: Int64, perceptualHash: UInt64? = nil) {
        localIdentifier = asset.localIdentifier
        pixelWidth = asset.pixelWidth
        pixelHeight = asset.pixelHeight
        creationDate = asset.creationDate
        self.fileSizeBytes = fileSizeBytes
        self.perceptualHash = perceptualHash
    }

    init(
        localIdentifier: String,
        pixelWidth: Int,
        pixelHeight: Int,
        creationDate: Date?,
        fileSizeBytes: Int64,
        perceptualHash: UInt64? = nil
    ) {
        self.localIdentifier = localIdentifier
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.creationDate = creationDate
        self.fileSizeBytes = fileSizeBytes
        self.perceptualHash = perceptualHash
    }
}
