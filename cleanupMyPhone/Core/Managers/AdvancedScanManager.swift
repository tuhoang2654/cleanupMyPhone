//
//  AdvancedScanManager.swift
//  cleanupMyPhone
//
//  Smart Cleaner (Feature 1): điều phối 4 tác vụ quét **song song** bằng DispatchGroup.
//
//  Luồng thread (ghi nhớ cho phỏng vấn):
//  1. Caller gọi `runSmartClean` — thường từ Main (ViewModel).
//  2. `onScanStarted` / `onProgress` → luôn `AppDispatchQueues.main` (UIKit).
//  3. Mỗi nhánh `group.enter()` rồi `parallelQueue.async { defer { group.leave() }; ... }`.
//  4. Khi 4 nhánh xong, `group.notify(main)` → SmartCleanerRules → `onScanFinished`.
//  5. Không bao giờ cập nhật UIProgressView từ background trực tiếp.
//

import Foundation

final class AdvancedScanManager {

    enum ScanTask: Int, CaseIterable {
        case duplicates = 0
        case largeVideos
        case blurryPhotos
        case oldScreenshots

        var progressMessage: String {
            switch self {
            case .duplicates: return "Đang quét ảnh trùng / gần giống…"
            case .largeVideos: return "Đang lọc video dung lượng lớn…"
            case .blurryPhotos: return "Đang phát hiện ảnh mờ…"
            case .oldScreenshots: return "Đang lọc ảnh chụp màn hình cũ…"
            }
        }
    }

    // MARK: - Callbacks (Main Thread)

    var onScanStarted: (() -> Void)?
    /// `fraction` ∈ [0, 1], `message` mô tả nhánh đang chạy.
    var onProgress: ((_ fraction: Float, _ message: String) -> Void)?
    var onScanFinished: ((AdvancedScanResult) -> Void)?
    var onScanFailed: ((String) -> Void)?

    private(set) var isScanning = false

    private let duplicateScanner = DuplicatePhotoScanner()
    private let largeVideoScanner = LargeVideoScanner()
    private let blurryScanner = BlurryPhotoScanner()
    private let screenshotScanner = OldScreenshotScanner()

    /// Queue concurrent cho 4 nhánh quét — QoS userInitiated (user đang chờ).
    private let parallelQueue = DispatchQueue.global(qos: .userInitiated)

    // MARK: - Smart Clean

    func runSmartClean() {
        guard !isScanning else { return }
        isScanning = true

        AppDispatchQueues.main.async { [weak self] in
            self?.onScanStarted?()
            self?.onProgress?(0, "Bắt đầu quét thông minh…")
        }

        let group = DispatchGroup()
        let totalTasks = Float(ScanTask.allCases.count)
        let progressLock = NSLock()
        var completedTasks: Float = 0

        func bumpProgress(for task: ScanTask) {
            progressLock.lock()
            completedTasks += 1
            let fraction = min(completedTasks / totalTasks, 0.95)
            progressLock.unlock()

            AppDispatchQueues.main.async { [weak self] in
                self?.onProgress?(fraction, task.progressMessage)
            }
        }

        // Kết quả từng nhánh — mỗi biến chỉ ghi bởi đúng 1 queue con → không cần lock.
        var duplicateGroups: [DuplicatePhotoGroup] = []
        var largeVideos: [LargeVideoItem] = []
        var blurryPhotos: [BlurryPhotoItem] = []
        var oldScreenshots: [MediaAssetRecord] = []
        var screenshotRecordsForRules: [MediaAssetRecord] = []
        var photoCount = 0
        var videoCount = 0

        // --- Nhánh 1: Ảnh trùng ---
        group.enter()
        AppDispatchQueues.main.async { [weak self] in
            self?.onProgress?(0.05, ScanTask.duplicates.progressMessage)
        }
        parallelQueue.async { [weak self] in
            defer {
                bumpProgress(for: .duplicates)
                group.leave()
            }
            guard let self else { return }
            let images = PhotoLibraryFetcher.fetchImageAssets()
            photoCount = images.count
            duplicateGroups = self.duplicateScanner.scan()
        }

        // --- Nhánh 2: Video lớn ---
        group.enter()
        AppDispatchQueues.main.async { [weak self] in
            self?.onProgress?(0.05, ScanTask.largeVideos.progressMessage)
        }
        parallelQueue.async { [weak self] in
            defer {
                bumpProgress(for: .largeVideos)
                group.leave()
            }
            guard let self else { return }
            videoCount = PhotoLibraryFetcher.fetchVideoAssets().count
            largeVideos = self.largeVideoScanner.scan()
        }

        // --- Nhánh 3: Ảnh mờ ---
        group.enter()
        AppDispatchQueues.main.async { [weak self] in
            self?.onProgress?(0.05, ScanTask.blurryPhotos.progressMessage)
        }
        parallelQueue.async { [weak self] in
            defer {
                bumpProgress(for: .blurryPhotos)
                group.leave()
            }
            guard let self else { return }
            blurryPhotos = self.blurryScanner.scan()
        }

        // --- Nhánh 4: Screenshot cũ (30 ngày cho danh sách) ---
        group.enter()
        AppDispatchQueues.main.async { [weak self] in
            self?.onProgress?(0.05, ScanTask.oldScreenshots.progressMessage)
        }
        parallelQueue.async { [weak self] in
            defer {
                bumpProgress(for: .oldScreenshots)
                group.leave()
            }
            guard let self else { return }
            oldScreenshots = self.screenshotScanner.scan()
            // Toàn bộ screenshot (mọi tuổi) cho Smart Rule 3 tháng.
            screenshotRecordsForRules = PhotoLibraryFetcher.fetchScreenshotAssets().map { asset in
                MediaAssetRecord(
                    asset: asset,
                    fileSizeBytes: AssetResourceHelper.totalFileSizeBytes(for: asset)
                )
            }
        }

        // --- Tổng hợp trên Main sau khi counter DispatchGroup = 0 ---
        group.notify(queue: AppDispatchQueues.main) { [weak self] in
            guard let self else { return }

            AppDispatchQueues.main.async { [weak self] in
                self?.onProgress?(0.97, "Đang áp dụng gợi ý thông minh…")
            }

            // Smart rules nhẹ — có thể giữ trên main; nếu nặng hơn thì bọc global → notify main.
            let payload = SmartCleanerRules.RawPayload(
                duplicateGroups: duplicateGroups,
                blurryPhotos: blurryPhotos,
                screenshotAssets: screenshotRecordsForRules
            )
            let suggestions = SmartCleanerRules.buildSuggestions(from: payload)

            let result = AdvancedScanResult(
                duplicateGroups: duplicateGroups,
                largeVideos: largeVideos,
                blurryPhotos: blurryPhotos,
                oldScreenshots: oldScreenshots,
                smartSuggestions: suggestions,
                scannedPhotoCount: photoCount,
                scannedVideoCount: videoCount
            )

            self.isScanning = false
            self.onProgress?(1.0, "Hoàn tất")
            self.onScanFinished?(result)
        }
    }

    func cancelScan() {
        isScanning = false
    }
}
