//
//  OldScreenshotsViewController.swift
//  cleanupMyPhone
//
//  Feature 2 — hiển thị danh sách screenshot cũ hơn 30 ngày.
//

import UIKit

final class OldScreenshotsViewController: UIViewController {

    private var items: [MediaAssetRecord]
    private var selectedIDs = Set<String>()
    private var thumbnailSize = CGSize(width: 200, height: 200)

    private let scanner = OldScreenshotScanner()

    private lazy var collectionView: UICollectionView = {
        let cv = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
        cv.backgroundColor = .systemBackground
        cv.allowsMultipleSelection = true
        cv.dataSource = self
        cv.delegate = self
        cv.register(
            MediaThumbnailCell.self,
            forCellWithReuseIdentifier: MediaThumbnailCell.reuseIdentifier
        )
        return cv
    }()

    private let statusLabel: UILabel = {
        let label = UILabel()
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        return label
    }()

    private let activityIndicator = UIActivityIndicatorView(style: .medium)

    init(prefetchedItems: [MediaAssetRecord]? = nil) {
        self.items = prefetchedItems ?? []
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Screenshot cũ"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Xóa",
            style: .done,
            target: self,
            action: #selector(deleteSelected)
        )

        setupLayout()
        updateStatusLabel()

        if items.isEmpty {
            loadScreenshotsAsync()
        }
    }

    private func setupLayout() {
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(statusLabel)
        view.addSubview(activityIndicator)
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),

            collectionView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    /// Demo luồng GCD: lọc background → UI main (OldScreenshotScanner.scanAsync).
    private func loadScreenshotsAsync() {
        activityIndicator.startAnimating()
        statusLabel.text = "Đang lọc screenshot cũ hơn \(scanner.minimumAgeDays) ngày…"

        scanner.scanAsync { [weak self] records in
            guard let self else { return }
            self.activityIndicator.stopAnimating()
            self.items = records
            self.updateStatusLabel()
            self.collectionView.reloadData()
        }
    }

    private func updateStatusLabel() {
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
        let sizeText = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        statusLabel.text = "\(items.count) screenshot cũ · \(sizeText) (>{scanner.minimumAgeDays} ngày)"
    }

    @objc private func deleteSelected() {
        guard !selectedIDs.isEmpty else { return }
        PhotoDeletionService.shared.deleteAssets(localIdentifiers: Array(selectedIDs)) { [weak self] result in
            guard let self else { return }
            if case .failure(let error) = result {
                self.showToast(error.localizedDescription)
                return
            }
            self.items.removeAll { self.selectedIDs.contains($0.localIdentifier) }
            self.selectedIDs.removeAll()
            self.updateStatusLabel()
            self.collectionView.reloadData()
            self.showToast("Đã xóa")
        }
    }

    private func makeLayout() -> UICollectionViewLayout {
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0 / 3.0),
            heightDimension: .fractionalWidth(1.0 / 3.0)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        item.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 2, bottom: 2, trailing: 2)
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: itemSize, subitems: [item])
        let section = NSCollectionLayoutSection(group: group)
        return UICollectionViewCompositionalLayout(section: section)
    }

    private func showToast(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            alert.dismiss(animated: true)
        }
    }
}

// MARK: - Collection

extension OldScreenshotsViewController: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: MediaThumbnailCell.reuseIdentifier,
            for: indexPath
        ) as! MediaThumbnailCell
        let record = items[indexPath.item]
        let selected = selectedIDs.contains(record.localIdentifier)
        cell.configure(
            localIdentifier: record.localIdentifier,
            thumbnailSize: thumbnailSize,
            isVideo: false,
            videoDurationText: nil,
            isSelected: selected
        )
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let id = items[indexPath.item].localIdentifier
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
        collectionView.reloadItems(at: [indexPath])
    }
}
