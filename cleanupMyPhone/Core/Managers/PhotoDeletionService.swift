//
//  PhotoDeletionService.swift
//  cleanupMyPhone
//
//  Xóa asset qua PhotoKit — performChanges trên background callback, báo UI trên main.
//

import Photos

enum PhotoDeletionError: LocalizedError {
    case noAssetsFound
    case systemFailed(String)

    var errorDescription: String? {
        switch self {
        case .noAssetsFound:
            return "Không tìm thấy ảnh/video trong thư viện."
        case .systemFailed(let message):
            return message
        }
    }
}

final class PhotoDeletionService {

    static let shared = PhotoDeletionService()

    private init() {}

    /// Xóa hàng loạt theo `localIdentifier`. Cần quyền readWrite.
    func deleteAssets(
        localIdentifiers: [String],
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard !localIdentifiers.isEmpty else {
            AppDispatchQueues.main.async { completion(.success(())) }
            return
        }

        AppDispatchQueues.photoMetadata.async {
            let fetchResult = PHAsset.fetchAssets(
                withLocalIdentifiers: localIdentifiers,
                options: nil
            )

            var assets: [PHAsset] = []
            fetchResult.enumerateObjects { asset, _, _ in
                assets.append(asset)
            }

            guard !assets.isEmpty else {
                AppDispatchQueues.main.async {
                    completion(.failure(PhotoDeletionError.noAssetsFound))
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }) { success, error in
                AppDispatchQueues.main.async {
                    if success {
                        ThumbnailImageLoader.shared.clearMemoryCache()
                        completion(.success(()))
                    } else {
                        let message = error?.localizedDescription ?? "Không thể xóa."
                        completion(.failure(PhotoDeletionError.systemFailed(message)))
                    }
                }
            }
        }
    }
}
