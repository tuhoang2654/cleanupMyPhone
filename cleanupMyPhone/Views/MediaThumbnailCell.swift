//
//  MediaThumbnailCell.swift
//  cleanupMyPhone
//

import UIKit

final class MediaThumbnailCell: UICollectionViewCell {

    static let reuseIdentifier = "MediaThumbnailCell"

    private let imageView: UIImageView = {
        let view = UIImageView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.backgroundColor = .secondarySystemFill
        return view
    }()

    private let selectionOverlay: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.35)
        view.isHidden = true
        return view
    }()

    private let checkmarkView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 22, weight: .bold)
        let image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: config)
        let view = UIImageView(image: image)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.tintColor = .systemBlue
        view.isHidden = true
        return view
    }()

    private let videoBadge: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        label.layer.cornerRadius = 4
        label.clipsToBounds = true
        label.isHidden = true
        return label
    }()

    private(set) var localIdentifier: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 8
        contentView.clipsToBounds = true
        contentView.addSubview(imageView)
        contentView.addSubview(selectionOverlay)
        contentView.addSubview(checkmarkView)
        contentView.addSubview(videoBadge)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            selectionOverlay.topAnchor.constraint(equalTo: contentView.topAnchor),
            selectionOverlay.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            selectionOverlay.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            selectionOverlay.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            checkmarkView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            checkmarkView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),

            videoBadge.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            videoBadge.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        if let localIdentifier {
            ThumbnailImageLoader.shared.cancelLoad(for: localIdentifier)
        }
        localIdentifier = nil
        imageView.image = nil
        setSelected(false)
        videoBadge.isHidden = true
    }

    func configure(
        localIdentifier: String,
        thumbnailSize: CGSize,
        isVideo: Bool,
        videoDurationText: String?,
        isSelected: Bool
    ) {
        self.localIdentifier = localIdentifier
        setSelected(isSelected)

        if isVideo {
            videoBadge.isHidden = false
            videoBadge.text = "  \(videoDurationText ?? "")  "
        } else {
            videoBadge.isHidden = true
        }

        ThumbnailImageLoader.shared.loadThumbnail(
            localIdentifier: localIdentifier,
            targetSize: thumbnailSize,
            isVideo: isVideo
        ) { [weak self] image in
            guard self?.localIdentifier == localIdentifier else { return }
            self?.imageView.image = image
        }
    }

    func setSelected(_ selected: Bool) {
        selectionOverlay.isHidden = !selected
        checkmarkView.isHidden = !selected
    }
}
