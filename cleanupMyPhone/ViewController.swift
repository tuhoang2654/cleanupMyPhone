//
//  ViewController.swift
//  cleanupMyPhone
//
//  Màn chính: quyền ảnh + Smart Clean (1-chạm) + quét cơ bản.
//

import UIKit

final class ViewController: UIViewController {

    private let viewModel = MediaScanViewModel()
    private let smartCleanerViewModel = SmartCleanerViewModel()

    private let statusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .body)
        label.text = "Đang kiểm tra quyền Thư viện ảnh…"
        return label
    }()

    /// Kết quả Smart Clean — cập nhật trên Main khi `onScanFinished`.
    private let resultLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = .secondaryLabel
        label.isHidden = true
        return label
    }()

    private let scanProgressView: UIProgressView = {
        let progress = UIProgressView(progressViewStyle: .default)
        progress.translatesAutoresizingMaskIntoConstraints = false
        progress.progress = 0
        progress.isHidden = true
        return progress
    }()

    private let requestButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "Cho phép truy cập Ảnh"
        config.cornerStyle = .medium
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isHidden = true
        return button
    }()

    /// Nút lớn — Smart Cleaner (Feature 1).
    private let smartCleanButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "Dọn dẹp thông minh"
        config.subtitle = "Quét song song · Gợi ý xóa"
        config.cornerStyle = .large
        config.baseBackgroundColor = .systemGreen
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isHidden = true
        return button
    }()

    private let scanButton: UIButton = {
        var config = UIButton.Configuration.bordered()
        config.title = "Quét thư viện (cơ bản)"
        config.cornerStyle = .medium
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isHidden = true
        return button
    }()

    private let oldScreenshotsButton: UIButton = {
        var config = UIButton.Configuration.bordered()
        config.title = "Screenshot cũ (> 30 ngày)"
        config.cornerStyle = .medium
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isHidden = true
        return button
    }()

    private let activityIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.hidesWhenStopped = true
        return indicator
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Cleanup My Phone"
        view.backgroundColor = .systemBackground
        setupLayout()
        bindViewModels()

        requestButton.addTarget(self, action: #selector(didTapRequestAccess), for: .touchUpInside)
        smartCleanButton.addTarget(self, action: #selector(didTapSmartClean), for: .touchUpInside)
        scanButton.addTarget(self, action: #selector(didTapScan), for: .touchUpInside)
        oldScreenshotsButton.addTarget(self, action: #selector(didTapOldScreenshots), for: .touchUpInside)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        checkPhotoLibraryAccess()
    }

    // MARK: - Layout

    private func setupLayout() {
        view.addSubview(statusLabel)
        view.addSubview(resultLabel)
        view.addSubview(scanProgressView)
        view.addSubview(requestButton)
        view.addSubview(smartCleanButton)
        view.addSubview(scanButton)
        view.addSubview(oldScreenshotsButton)
        view.addSubview(activityIndicator)

        NSLayoutConstraint.activate([
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -80),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            resultLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),
            resultLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            resultLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            scanProgressView.topAnchor.constraint(equalTo: resultLabel.bottomAnchor, constant: 16),
            scanProgressView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            scanProgressView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            smartCleanButton.topAnchor.constraint(equalTo: scanProgressView.bottomAnchor, constant: 24),
            smartCleanButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            smartCleanButton.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            smartCleanButton.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),

            scanButton.topAnchor.constraint(equalTo: smartCleanButton.bottomAnchor, constant: 12),
            scanButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            oldScreenshotsButton.topAnchor.constraint(equalTo: scanButton.bottomAnchor, constant: 8),
            oldScreenshotsButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            requestButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 24),
            requestButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            activityIndicator.topAnchor.constraint(equalTo: oldScreenshotsButton.bottomAnchor, constant: 24),
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }

    // MARK: - ViewModel binding

    private func bindViewModels() {
        viewModel.onScanStarted = { [weak self] in
            self?.setBasicScanningUI(true)
        }
        viewModel.onProgress = { [weak self] message in
            self?.statusLabel.text = message
        }
        viewModel.onScanFinished = { [weak self] result in
            guard let self else { return }
            self.setBasicScanningUI(false)
            self.statusLabel.text = """
            Quét xong: \(result.duplicateGroups.count) nhóm trùng, \(result.largeVideos.count) video lớn.
            """
            let resultsVC = ScanResultsViewController(scanResult: result)
            self.navigationController?.pushViewController(resultsVC, animated: true)
        }

        smartCleanerViewModel.onScanStarted = { [weak self] in
            self?.setSmartCleanUI(scanning: true)
        }
        smartCleanerViewModel.onProgress = { [weak self] fraction, message in
            guard let self else { return }
            // onProgress luôn được post từ Main Thread (AdvancedScanManager).
            self.statusLabel.text = message
            self.scanProgressView.setProgress(fraction, animated: true)
        }
        smartCleanerViewModel.onScanFinished = { [weak self] result in
            guard let self else { return }
            self.setSmartCleanUI(scanning: false)
            self.resultLabel.isHidden = false
            self.resultLabel.text = """
            Có thể giải phóng ~\(result.formattedRecoverableSize)
            · \(result.smartSuggestions.count) mục gợi ý xóa
            · \(result.oldScreenshots.count) screenshot cũ (>30 ngày)
            """
            self.statusLabel.text = "Smart Clean hoàn tất. Mở gallery để xem chi tiết."

            let resultsVC = ScanResultsViewController(scanResult: result.mediaScanResult)
            self.navigationController?.pushViewController(resultsVC, animated: true)
        }
        smartCleanerViewModel.onScanFailed = { [weak self] message in
            self?.setSmartCleanUI(scanning: false)
            self?.statusLabel.text = message
        }
    }

    // MARK: - Photo permission

    private func checkPhotoLibraryAccess() {
        let manager = PhotoAuthManager.shared
        let result = manager.evaluateAccess(from: manager.currentReadStatus)
        updateUI(for: result)
        if result == .notDetermined {
            requestPhotoAccess()
        }
    }

    @objc private func didTapRequestAccess() {
        requestPhotoAccess()
    }

    private func requestPhotoAccess() {
        statusLabel.text = "Đang chờ bạn cho phép trong hộp thoại hệ thống…"
        requestButton.isHidden = true

        PhotoAuthManager.shared.requestAccessOrPromptSettings(
            on: self,
            onAuthorized: { [weak self] in
                self?.updateUI(for: .authorized)
            },
            onDenied: { [weak self] in
                self?.updateUI(for: .denied)
            }
        )
    }

    private func updateUI(for result: PhotoLibraryAccessResult) {
        switch result {
        case .authorized:
            statusLabel.text = "Nhấn «Dọn dẹp thông minh» để quét song song toàn bộ."
            requestButton.isHidden = true
            smartCleanButton.isHidden = false
            scanButton.isHidden = false
            oldScreenshotsButton.isHidden = false
        case .notDetermined:
            statusLabel.text = "Ứng dụng cần quyền Thư viện ảnh để hoạt động."
            requestButton.isHidden = false
            smartCleanButton.isHidden = true
            scanButton.isHidden = true
            oldScreenshotsButton.isHidden = true
        case .denied:
            statusLabel.text = "Quyền bị từ chối. Mở Cài đặt để bật lại."
            requestButton.configuration?.title = "Thử lại / Mở Cài đặt"
            requestButton.isHidden = false
            smartCleanButton.isHidden = true
            scanButton.isHidden = true
            oldScreenshotsButton.isHidden = true
        }
    }

    // MARK: - Actions

    @objc private func didTapSmartClean() {
        guard PhotoAuthManager.shared.hasReadAccess else {
            checkPhotoLibraryAccess()
            return
        }
        resultLabel.isHidden = true
        smartCleanerViewModel.startSmartClean()
    }

    @objc private func didTapScan() {
        guard PhotoAuthManager.shared.hasReadAccess else {
            checkPhotoLibraryAccess()
            return
        }
        viewModel.startScan()
    }

    @objc private func didTapOldScreenshots() {
        guard PhotoAuthManager.shared.hasReadAccess else {
            checkPhotoLibraryAccess()
            return
        }
        navigationController?.pushViewController(OldScreenshotsViewController(), animated: true)
    }

    // MARK: - UI state

    private func setSmartCleanUI(scanning: Bool) {
        smartCleanButton.isEnabled = !scanning
        scanButton.isEnabled = !scanning
        oldScreenshotsButton.isEnabled = !scanning
        scanProgressView.isHidden = !scanning
        if scanning {
            scanProgressView.progress = 0
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
        }
    }

    private func setBasicScanningUI(_ isScanning: Bool) {
        scanButton.isEnabled = !isScanning
        smartCleanButton.isEnabled = !isScanning
        if isScanning {
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
        }
    }
}
