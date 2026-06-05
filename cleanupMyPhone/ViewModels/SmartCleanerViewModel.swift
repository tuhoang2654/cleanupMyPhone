//
//  SmartCleanerViewModel.swift
//  cleanupMyPhone
//
//  Lớp trung gian giữa ViewController và AdvancedScanManager.
//  ViewController chỉ bind closure → không chứa logic DispatchGroup.
//

import Foundation

final class SmartCleanerViewModel {

    var onScanStarted: (() -> Void)?
    var onProgress: ((_ fraction: Float, _ message: String) -> Void)?
    var onScanFinished: ((AdvancedScanResult) -> Void)?
    var onScanFailed: ((String) -> Void)?

    private(set) var isScanning = false
    private(set) var lastResult: AdvancedScanResult?

    private let scanManager = AdvancedScanManager()

    init() {
        scanManager.onScanStarted = { [weak self] in
            self?.isScanning = true
            self?.onScanStarted?()
        }
        scanManager.onProgress = { [weak self] fraction, message in
            self?.onProgress?(fraction, message)
        }
        scanManager.onScanFinished = { [weak self] result in
            self?.isScanning = false
            self?.lastResult = result
            self?.onScanFinished?(result)
        }
        scanManager.onScanFailed = { [weak self] message in
            self?.isScanning = false
            self?.onScanFailed?(message)
        }
    }

    func startSmartClean() {
        guard PhotoAuthManager.shared.hasReadAccess else {
            onScanFailed?("Chưa có quyền đọc Thư viện ảnh.")
            return
        }
        scanManager.runSmartClean()
    }

    func cancelScan() {
        scanManager.cancelScan()
        isScanning = false
    }
}
