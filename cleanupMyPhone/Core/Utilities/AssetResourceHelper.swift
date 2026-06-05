//
//  AssetResourceHelper.swift
//  cleanupMyPhone
//
//  Đọc dung lượng file từ PHAssetResource — chỉ gọi trên background queue.
//

import Photos

enum AssetResourceHelper {

    /// Tổng dung lượng bytes của mọi resource gắn với asset (ảnh RAW + JPEG, v.v.).
    static func totalFileSizeBytes(for asset: PHAsset) -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        return resources.reduce(Int64(0)) { partial, resource in
            guard let number = resource.value(forKey: "fileSize") as? NSNumber else {
                return partial
            }
            return partial + number.int64Value
        }
    }
}
