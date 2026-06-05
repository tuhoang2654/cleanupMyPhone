//
//  DuplicatePhotoScanner.swift
//  cleanupMyPhone
//
//  Hai pha quét (đều trên background):
//  1. Exact: cùng width × height × fileSize → nhóm trùng metadata.
//  2. Similar: cùng kích thước + dHash gần nhau (Hamming ≤ ngưỡng).
//

import Photos

final class DuplicatePhotoScanner {

    private struct MetadataBucketKey: Hashable {
        let width: Int
        let height: Int
        let fileSize: Int64
    }

    private struct DimensionKey: Hashable {
        let width: Int
        let height: Int
    }

    // MARK: - Public

    /// Quét toàn bộ ảnh. Gọi từ background hoặc bọc trong `DispatchQueue.global`.
    func scan() -> [DuplicatePhotoGroup] {
        let imageAssets = PhotoLibraryFetcher.fetchImageAssets()
        guard !imageAssets.isEmpty else { return [] }

        let records = buildRecords(from: imageAssets)
        let exactGroups = findExactDuplicateGroups(from: records)
        let similarGroups = findSimilarGroups(from: records, excluding: exactGroupedIDs(from: exactGroups))

        return (exactGroups + similarGroups)
            .sorted { $0.assets.count > $1.assets.count }
    }

    // MARK: - Phase 0: metadata + file size

    private func buildRecords(from assets: [PHAsset]) -> [MediaAssetRecord] {
        assets.map { asset in
            let size = AssetResourceHelper.totalFileSizeBytes(for: asset)
            return MediaAssetRecord(asset: asset, fileSizeBytes: size)
        }
    }

    // MARK: - Phase 1: exact duplicates

    private func findExactDuplicateGroups(from records: [MediaAssetRecord]) -> [DuplicatePhotoGroup] {
        var buckets: [MetadataBucketKey: [MediaAssetRecord]] = [:]

        for record in records where record.fileSizeBytes > 0 {
            let key = MetadataBucketKey(
                width: record.pixelWidth,
                height: record.pixelHeight,
                fileSize: record.fileSizeBytes
            )
            buckets[key, default: []].append(record)
        }

        return buckets.values
            .filter { $0.count >= 2 }
            .map { DuplicatePhotoGroup(kind: .exactMetadata, assets: $0) }
    }

    private func exactGroupedIDs(from groups: [DuplicatePhotoGroup]) -> Set<String> {
        Set(groups.flatMap { $0.assets.map(\.localIdentifier) })
    }

    // MARK: - Phase 2: similar (perceptual hash)

    private func findSimilarGroups(
        from records: [MediaAssetRecord],
        excluding alreadyGrouped: Set<String>
    ) -> [DuplicatePhotoGroup] {
        var byDimension: [DimensionKey: [MediaAssetRecord]] = [:]

        for var record in records where !alreadyGrouped.contains(record.localIdentifier) {
            let key = DimensionKey(width: record.pixelWidth, height: record.pixelHeight)
            byDimension[key, default: []].append(record)
        }

        // Chỉ xét bucket có từ 2 ảnh trở lên cùng kích thước.
        let candidateBuckets = byDimension.values.filter { $0.count >= 2 }

        var groups: [DuplicatePhotoGroup] = []
        let semaphore = DispatchSemaphore(value: 4)
        let lock = NSLock()

        for bucket in candidateBuckets {
            var hashed: [(MediaAssetRecord, UInt64)] = []
            let hashGroup = DispatchGroup()

            for record in bucket {
                hashGroup.enter()
                AppDispatchQueues.imageProcessing.async {
                    semaphore.wait()
                    defer {
                        semaphore.signal()
                        hashGroup.leave()
                    }

                    guard let asset = PHAsset.fetchAssets(
                        withLocalIdentifiers: [record.localIdentifier],
                        options: nil
                    ).firstObject else { return }

                    guard let hash = PerceptualHashCalculator.hash(for: asset) else { return }

                    lock.lock()
                    var copy = record
                    copy.perceptualHash = hash
                    hashed.append((copy, hash))
                    lock.unlock()
                }
            }

            hashGroup.wait()

            groups.append(contentsOf: clusterByHash(hashed))
        }

        return groups
    }

    /// Gom các record có hash Hamming ≤ ngưỡng (Union-Find đơn giản).
    private func clusterByHash(_ items: [(MediaAssetRecord, UInt64)]) -> [DuplicatePhotoGroup] {
        guard items.count >= 2 else { return [] }

        let threshold = PerceptualHashCalculator.similarHammingThreshold
        var parent = Array(0..<items.count)

        func find(_ index: Int) -> Int {
            var i = index
            while parent[i] != i {
                parent[i] = parent[parent[i]]
                i = parent[i]
            }
            return i
        }

        func union(_ a: Int, _ b: Int) {
            let ra = find(a)
            let rb = find(b)
            if ra != rb { parent[rb] = ra }
        }

        for i in 0..<items.count {
            for j in (i + 1)..<items.count {
                let distance = PerceptualHashCalculator.hammingDistance(items[i].1, items[j].1)
                if distance <= threshold {
                    union(i, j)
                }
            }
        }

        var clusters: [Int: [MediaAssetRecord]] = [:]
        for index in items.indices {
            let root = find(index)
            clusters[root, default: []].append(items[index].0)
        }

        return clusters.values
            .filter { $0.count >= 2 }
            .map { DuplicatePhotoGroup(kind: .similarHash, assets: $0) }
    }
}
