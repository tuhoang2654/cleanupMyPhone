//
//  ScanResultsViewController.swift
//  cleanupMyPhone
//
//  Hiển thị ảnh trùng (theo nhóm) và video lớn dạng lưới + chọn & xóa.
//

import Photos
import UIKit

final class ScanResultsViewController: UIViewController {

    private enum DisplayMode: Int {
        case duplicates = 0
        case largeVideos = 1
    }

    private var scanResult: MediaScanResult
    private var displayMode: DisplayMode = .duplicates
    private var selectedIDs = Set<String>()
    private var thumbnailSize = CGSize(width: 200, height: 200)

    private lazy var segmentedControl: UISegmentedControl = {
        let control = UISegmentedControl(items: ["Ảnh trùng", "Video lớn"])
        control.selectedSegmentIndex = 0
        control.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        return control
    }()

    private lazy var collectionView: UICollectionView = {
        let collection = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
        collection.backgroundColor = .systemBackground
        collection.allowsMultipleSelection = true
        collection.dataSource = self
        collection.delegate = self
        collection.register(
            MediaThumbnailCell.self,
            forCellWithReuseIdentifier: MediaThumbnailCell.reuseIdentifier
        )
        collection.register(
            DuplicateGroupHeaderView.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: DuplicateGroupHeaderView.reuseIdentifier
        )
        return collection
    }()

    private let emptyLabel: UILabel = {
        let label = UILabel()
        label.text = "Không có mục nào trong tab này."
        label.textAlignment = .center
        label.textColor = .secondaryLabel
        label.font = .preferredFont(forTextStyle: .body)
        label.isHidden = true
        return label
    }()

    private var deleteBarButton: UIBarButtonItem!
    private var selectDuplicatesBarButton: UIBarButtonItem!

    // MARK: - Init

    init(scanResult: MediaScanResult) {
        self.scanResult = scanResult
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Kết quả quét"
        view.backgroundColor = .systemBackground

        setupNavigationItems()
        setupLayout()
        updateEmptyState()
        updateDeleteButton()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let columnWidth = (collectionView.bounds.width - 32) / 3
        thumbnailSize = CGSize(
            width: columnWidth * UIScreen.main.scale,
            height: columnWidth * UIScreen.main.scale
        )
    }

    // MARK: - Layout

    private func setupLayout() {
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(segmentedControl)
        view.addSubview(collectionView)
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            segmentedControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            collectionView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 12),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor)
        ])
    }

    private func setupNavigationItems() {
        deleteBarButton = UIBarButtonItem(
            title: "Xóa",
            style: .plain,
            target: self,
            action: #selector(didTapDelete)
        )
        deleteBarButton.tintColor = .systemRed

        selectDuplicatesBarButton = UIBarButtonItem(
            title: "Chọn bản sao",
            style: .plain,
            target: self,
            action: #selector(didTapSelectDuplicates)
        )

        navigationItem.rightBarButtonItems = [deleteBarButton, selectDuplicatesBarButton]
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Bỏ chọn",
            style: .plain,
            target: self,
            action: #selector(didTapDeselectAll)
        )
    }

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { [weak self] sectionIndex, environment in
            guard let self else { return nil }

            let itemSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0 / 3.0),
                heightDimension: .fractionalWidth(1.0 / 3.0)
            )
            let item = NSCollectionLayoutItem(layoutSize: itemSize)
            item.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)

            let groupSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .fractionalWidth(1.0 / 3.0)
            )
            let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])

            let section = NSCollectionLayoutSection(group: group)
            section.interGroupSpacing = 4
            section.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 16, trailing: 8)

            if self.displayMode == .duplicates {
                let headerSize = NSCollectionLayoutSize(
                    widthDimension: .fractionalWidth(1.0),
                    heightDimension: .estimated(44)
                )
                let header = NSCollectionLayoutBoundarySupplementaryItem(
                    layoutSize: headerSize,
                    elementKind: UICollectionView.elementKindSectionHeader,
                    alignment: .top
                )
                section.boundarySupplementaryItems = [header]
            }

            return section
        }
    }

    // MARK: - Actions

    @objc private func segmentChanged() {
        displayMode = DisplayMode(rawValue: segmentedControl.selectedSegmentIndex) ?? .duplicates
        selectedIDs.removeAll()
        collectionView.setCollectionViewLayout(makeLayout(), animated: false)
        collectionView.reloadData()
        updateEmptyState()
        updateDeleteButton()

        selectDuplicatesBarButton.isHidden = displayMode == .largeVideos
    }

    @objc private func didTapSelectDuplicates() {
        selectedIDs.removeAll()
        for group in scanResult.duplicateGroups {
            let sorted = group.assets.sorted { $0.fileSizeBytes > $1.fileSizeBytes }
            for asset in sorted.dropFirst() {
                selectedIDs.insert(asset.localIdentifier)
            }
        }
        collectionView.reloadData()
        updateDeleteButton()
    }

    @objc private func didTapDeselectAll() {
        selectedIDs.removeAll()
        collectionView.reloadData()
        updateDeleteButton()
    }

    @objc private func didTapDelete() {
        guard !selectedIDs.isEmpty else { return }

        let count = selectedIDs.count
        let alert = UIAlertController(
            title: "Xóa \(count) mục?",
            message: "Ảnh/video sẽ chuyển vào «Recently Deleted» trong Photos. Bạn có thể khôi phục trong 30 ngày.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        alert.addAction(UIAlertAction(title: "Xóa", style: .destructive) { [weak self] _ in
            self?.performDeletion()
        })
        present(alert, animated: true)
    }

    private func performDeletion() {
        let ids = Array(selectedIDs)
        deleteBarButton.isEnabled = false

        PhotoDeletionService.shared.deleteAssets(localIdentifiers: ids) { [weak self] result in
            guard let self else { return }
            self.deleteBarButton.isEnabled = true

            switch result {
            case .success:
                self.removeDeletedItems(ids: Set(ids))
                self.selectedIDs.removeAll()
                self.collectionView.reloadData()
                self.updateEmptyState()
                self.updateDeleteButton()
                self.showToast("Đã xóa \(ids.count) mục.")

            case .failure(let error):
                self.showError(error.localizedDescription)
            }
        }
    }

    private func removeDeletedItems(ids: Set<String>) {
        let newGroups: [DuplicatePhotoGroup] = scanResult.duplicateGroups.compactMap { group in
            let remaining = group.assets.filter { !ids.contains($0.localIdentifier) }
            guard remaining.count >= 2 else { return nil }
            return DuplicatePhotoGroup(kind: group.kind, assets: remaining)
        }

        let newVideos = scanResult.largeVideos.filter { !ids.contains($0.localIdentifier) }

        scanResult = MediaScanResult(
            duplicateGroups: newGroups,
            largeVideos: newVideos,
            scannedPhotoCount: scanResult.scannedPhotoCount,
            scannedVideoCount: scanResult.scannedVideoCount
        )
    }

    private func updateEmptyState() {
        let isEmpty: Bool
        switch displayMode {
        case .duplicates:
            isEmpty = scanResult.duplicateGroups.isEmpty
        case .largeVideos:
            isEmpty = scanResult.largeVideos.isEmpty
        }
        emptyLabel.isHidden = !isEmpty
        collectionView.isHidden = isEmpty
    }

    private func updateDeleteButton() {
        let count = selectedIDs.count
        deleteBarButton.title = count == 0 ? "Xóa" : "Xóa (\(count))"
        deleteBarButton.isEnabled = count > 0
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Lỗi", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            alert.dismiss(animated: true)
        }
    }

    // MARK: - Data helpers

    private func asset(at indexPath: IndexPath) -> MediaAssetRecord? {
        guard displayMode == .duplicates else { return nil }
        guard indexPath.section < scanResult.duplicateGroups.count else { return nil }
        let assets = scanResult.duplicateGroups[indexPath.section].assets
        guard indexPath.item < assets.count else { return nil }
        return assets[indexPath.item]
    }

    private func video(at indexPath: IndexPath) -> LargeVideoItem? {
        guard displayMode == .largeVideos else { return nil }
        guard indexPath.item < scanResult.largeVideos.count else { return nil }
        return scanResult.largeVideos[indexPath.item]
    }

    private func identifiersForVisiblePrefetch() -> [String] {
        collectionView.indexPathsForVisibleItems.compactMap { indexPath in
            if displayMode == .duplicates {
                return asset(at: indexPath)?.localIdentifier
            }
            return video(at: indexPath)?.localIdentifier
        }
    }
}

// MARK: - UICollectionViewDataSource

extension ScanResultsViewController: UICollectionViewDataSource {

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        switch displayMode {
        case .duplicates:
            return scanResult.duplicateGroups.count
        case .largeVideos:
            return 1
        }
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        switch displayMode {
        case .duplicates:
            return scanResult.duplicateGroups[section].assets.count
        case .largeVideos:
            return scanResult.largeVideos.count
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: MediaThumbnailCell.reuseIdentifier,
            for: indexPath
        ) as? MediaThumbnailCell else {
            return UICollectionViewCell()
        }

        switch displayMode {
        case .duplicates:
            guard let record = asset(at: indexPath) else { return cell }
            cell.configure(
                localIdentifier: record.localIdentifier,
                thumbnailSize: thumbnailSize,
                isVideo: false,
                videoDurationText: nil,
                isSelected: selectedIDs.contains(record.localIdentifier)
            )

        case .largeVideos:
            guard let video = video(at: indexPath) else { return cell }
            cell.configure(
                localIdentifier: video.localIdentifier,
                thumbnailSize: thumbnailSize,
                isVideo: true,
                videoDurationText: video.formattedDuration,
                isSelected: selectedIDs.contains(video.localIdentifier)
            )
        }

        return cell
    }

    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        guard kind == UICollectionView.elementKindSectionHeader,
              displayMode == .duplicates,
              let header = collectionView.dequeueReusableSupplementaryView(
                  ofKind: kind,
                  withReuseIdentifier: DuplicateGroupHeaderView.reuseIdentifier,
                  for: indexPath
              ) as? DuplicateGroupHeaderView else {
            return UICollectionReusableView()
        }

        let group = scanResult.duplicateGroups[indexPath.section]
        let sizeText = ByteCountFormatter.string(
            fromByteCount: group.estimatedRecoverableBytes,
            countStyle: .file
        )
        header.configure(
            title: "Nhóm \(indexPath.section + 1) · \(group.count) ảnh",
            subtitle: "\(group.kind.rawValue) · ~\(sizeText) có thể xóa"
        )
        return header
    }
}

// MARK: - UICollectionViewDelegate

extension ScanResultsViewController: UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let id: String?
        switch displayMode {
        case .duplicates:
            id = asset(at: indexPath)?.localIdentifier
        case .largeVideos:
            id = video(at: indexPath)?.localIdentifier
        }

        guard let id else { return }

        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }

        if let cell = collectionView.cellForItem(at: indexPath) as? MediaThumbnailCell {
            cell.setSelected(selectedIDs.contains(id))
        }
        collectionView.deselectItem(at: indexPath, animated: false)
        updateDeleteButton()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let ids = identifiersForVisiblePrefetch()
        ThumbnailImageLoader.shared.startCaching(identifiers: ids, targetSize: thumbnailSize)
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        // Có thể stopCaching cho vùng đã rời — tối ưu thêm ở phiên bản sau.
    }
}

// MARK: - Header

final class DuplicateGroupHeaderView: UICollectionReusableView {

    static let reuseIdentifier = "DuplicateGroupHeaderView"

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .headline)
        return label
    }()

    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .caption1)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        return label
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, subtitle: String) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
    }
}
