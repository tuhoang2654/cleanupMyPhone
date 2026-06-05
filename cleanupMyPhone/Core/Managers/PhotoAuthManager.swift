//
//  PhotoAuthManager.swift
//  cleanupMyPhone
//
//  Helper tập trung xử lý quyền Photo Library (PhotoKit).
//  Tách riêng khỏi ViewController để tái sử dụng và dễ test.
//

import Photos
import UIKit

/// Kết quả gọn cho UI sau khi kiểm tra / xin quyền.
enum PhotoLibraryAccessResult {
    /// Đủ quyền đọc (full hoặc limited trên iOS 14+).
    case authorized
    /// Người dùng chưa được hỏi — cần gọi request.
    case notDetermined
    /// Từ chối hoặc bị hạn chế (MDM, Screen Time…) — cần hướng vào Settings.
    case denied
}

/// Quản lý trạng thái và yêu cầu quyền truy cập thư viện ảnh.
///
/// **Lưu ý GCD / Thread:** Callback của `PHPhotoLibrary.requestAuthorization`
/// có thể **không** chạy trên main thread. Mọi cập nhật UI phải qua
/// `DispatchQueue.main.async` — class này đã bọc sẵn cho bạn.
final class PhotoAuthManager {

    // MARK: - Singleton (tuỳ chọn — có thể đổi thành struct static nếu thích)

    static let shared = PhotoAuthManager()

    private init() {}

    // MARK: - Đọc trạng thái hiện tại (đồng bộ, nhẹ — an toàn gọi trên main)

    /// Trạng thái quyền **đọc** thư viện (dùng cho quét ảnh/video).
    var currentReadStatus: PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    /// Ánh xạ `PHAuthorizationStatus` → kết quả đơn giản cho màn hình.
    func evaluateAccess(from status: PHAuthorizationStatus) -> PhotoLibraryAccessResult {
        switch status {
        case .authorized, .limited:
            // `.limited`: iOS 14+ user chọn subset ảnh — app vẫn quét được phần đó.
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    /// Kiểm tra nhanh: app đã có quyền đọc chưa?
    var hasReadAccess: Bool {
        evaluateAccess(from: currentReadStatus) == .authorized
    }

    // MARK: - Xin quyền (bất đồng bộ)

    /// Yêu cầu quyền đọc/ghi thư viện ảnh (cần cho xóa hàng loạt ở bước sau).
    ///
    /// - Parameter completion: Luôn được gọi trên **main queue** để bạn cập nhật UI an toàn.
    func requestReadWriteAccess(completion: @escaping (PhotoLibraryAccessResult) -> Void) {
        let existing = currentReadStatus
        let existingResult = evaluateAccess(from: existing)

        // Đã có kết luận rồi thì không gọi lại dialog hệ thống.
        if existingResult != .notDetermined {
            DispatchQueue.main.async {
                completion(existingResult)
            }
            return
        }

        // readWrite: đọc metadata + sau này xóa asset qua PhotoKit.
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            // ⚠️ Closure này có thể chạy trên background thread.
            // Quy tắc UIKit: mọi thao tác UI → main thread.
            let result = self.evaluateAccess(from: status)
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    // MARK: - UI khi bị từ chối

    /// Hiển thị alert hướng người dùng mở Settings > ứng dụng > Photos.
    ///
    /// - Parameters:
    ///   - presenter: ViewController hiện tại (phải gọi từ main thread).
    ///   - onCancel: Tuỳ chọn — ví dụ ẩn loading hoặc pop màn hình.
    func presentOpenSettingsAlert(
        on presenter: UIViewController,
        onCancel: (() -> Void)? = nil
    ) {
        let title = "Cần quyền truy cập Ảnh"
        let message = """
        Cleanup My Phone cần quyền Thư viện ảnh để quét và dọn dẹp. \
        Vui lòng bật quyền trong Cài đặt → Cleanup My Phone → Ảnh.
        """

        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)

        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel) { _ in
            onCancel?()
        })

        alert.addAction(UIAlertAction(title: "Mở Cài đặt", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            // Mở deep link tới trang Settings của app (không phải Photos app).
            UIApplication.shared.open(url)
        })

        presenter.present(alert, animated: true)
    }

    /// Luồng tiện ích: xin quyền → nếu denied thì tự hiện alert Settings.
    func requestAccessOrPromptSettings(
        on presenter: UIViewController,
        onAuthorized: @escaping () -> Void,
        onDenied: (() -> Void)? = nil
    ) {
        requestReadWriteAccess { result in
            switch result {
            case .authorized:
                onAuthorized()
            case .denied:
                self.presentOpenSettingsAlert(on: presenter, onCancel: onDenied)
            case .notDetermined:
                // Hệ thống hiếm khi trả về notDetermined sau request; phòng thủ.
                break
            }
        }
    }
}
