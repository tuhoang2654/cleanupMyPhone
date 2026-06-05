//
//  MediaScanViewModel.swift
//  cleanupMyPhone
//
//  Điều phối quét song song bằng DispatchGroup:
//  - Nhánh A: DuplicatePhotoScanner
//  - Nhánh B: LargeVideoScanner
//  Khi xong → notify main → UI tắt loading.
//

import Foundation

final class MediaScanViewModel {

    // MARK: - Output cho ViewController

    var onScanStarted: (() -> Void)?
    var onProgress: ((String) -> Void)?
    var onScanFinished: ((MediaScanResult) -> Void)?
    var onScanFailed: ((String) -> Void)?

    private(set) var isScanning = false
    private(set) var lastResult: MediaScanResult?

    private let duplicateScanner = DuplicatePhotoScanner()
    private let largeVideoScanner = LargeVideoScanner()

    // MARK: - Scan

    func startScan() {
        guard !isScanning else { return }
        isScanning = true

        AppDispatchQueues.main.async { [weak self] in
            self?.onScanStarted?()
        }

        /*
         DispatchGroup = “cổng” đếm task con.
         - enter() trước khi bắt đầu mỗi nhánh quét.
         - leave() khi nhánh xong (kể cả trong queue khác).
         - notify(queue: .main): chạy 1 lần khi counter về 0 → cập nhật UI an toàn.
         */
        let group = DispatchGroup()
        var duplicateGroups: [DuplicatePhotoGroup] = []
        var largeVideos: [LargeVideoItem] = []
        var photoCount = 0
        var videoCount = 0

        // --- Nhánh 1: ảnh trùng / gần giống ---
        group.enter()
        AppDispatchQueues.main.async { [weak self] in
            self?.onProgress?("Đang quét ảnh trùng / gần giống…")
        }

        // Hai nhánh chạy song song trên queue concurrent (QoS userInitiated).
        let parallelScan = DispatchQueue.global(qos: .userInitiated)

        parallelScan.async { [weak self] in
            defer { group.leave() }
            guard let self else { return }

            photoCount = PhotoLibraryFetcher.fetchImageAssets().count
            duplicateGroups = self.duplicateScanner.scan()
        }

        // --- Nhánh 2: video dung lượng lớn ---
        group.enter()
        AppDispatchQueues.main.async { [weak self] in
            self?.onProgress?("Đang lọc video dung lượng lớn…")
        }

        parallelScan.async { [weak self] in
            defer { group.leave() }
            guard let self else { return }

            videoCount = PhotoLibraryFetcher.fetchVideoAssets().count
            largeVideos = self.largeVideoScanner.scan()
        }

        group.notify(queue: AppDispatchQueues.main) { [weak self] in
            guard let self else { return }
            self.isScanning = false

            let result = MediaScanResult(
                duplicateGroups: duplicateGroups,
                largeVideos: largeVideos,
                scannedPhotoCount: photoCount,
                scannedVideoCount: videoCount
            )
            self.lastResult = result
            self.onScanFinished?(result)
        }
    }

    func cancelScan() {
        // Phiên bản sau: lưu WorkItem và cancel. Hiện tại scan chạy đến hết.
        isScanning = false
    }
}
