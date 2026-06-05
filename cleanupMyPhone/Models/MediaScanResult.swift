//
//  MediaScanResult.swift
//  cleanupMyPhone
//

import Foundation

struct MediaScanResult {
    let duplicateGroups: [DuplicatePhotoGroup]
    let largeVideos: [LargeVideoItem]
    let scannedPhotoCount: Int
    let scannedVideoCount: Int

    var duplicatePhotoCount: Int {
        duplicateGroups.reduce(0) { $0 + $1.count }
    }
}
