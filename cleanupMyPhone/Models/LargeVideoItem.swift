//
//  LargeVideoItem.swift
//  cleanupMyPhone
//

import Foundation

struct LargeVideoItem: Identifiable, Hashable {
    let localIdentifier: String
    let fileSizeBytes: Int64
    let durationSeconds: TimeInterval
    let creationDate: Date?

    var id: String { localIdentifier }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    var formattedDuration: String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = durationSeconds >= 3600 ? [.hour, .minute, .second] : [.minute, .second]
        formatter.zeroFormattingBehavior = .pad
        return formatter.string(from: durationSeconds) ?? "—"
    }
}
