//
//  AppDispatchQueues.swift
//  cleanupMyPhone
//
//  Tập trung khai báo queue GCD — tránh tạo queue rải rác, dễ debug Instruments.
//

import Foundation

/// Các hàng đợi dùng xuyên suốt app.
///
/// **QoS (Quality of Service):**
/// - `.userInitiated`: việc user chủ động chờ (quét thư viện) — ưu tiên cao, không chặn UI.
/// - `.utility`: công việc dài, có progress (tính hash hàng loạt).
/// - `main`: duy nhất được cập nhật UIKit.
enum AppDispatchQueues {

    /// Queue **tuần tự** cho metadata PhotoKit (fetch, đọc file size).
    /// Serial tránh race khi ghi vào dictionary kết quả chung.
    static let photoMetadata = DispatchQueue(
        label: "com.cleanupMyPhone.photoMetadata",
        qos: .userInitiated
    )

    /// Queue **đồng thời** cho tải thumbnail + tính perceptual hash.
    /// Concurrent + semaphore (trong scanner) giới hạn ~4 request ảnh cùng lúc → tránh spike RAM.
    static let imageProcessing = DispatchQueue(
        label: "com.cleanupMyPhone.imageProcessing",
        qos: .utility,
        attributes: .concurrent
    )

    static let main = DispatchQueue.main
}
