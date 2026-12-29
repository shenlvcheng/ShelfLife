import PhotosUI
import SwiftUI

/// 系统相册选择器，不需要相册权限。读取失败时回传 nil。
struct PhotoPicker: UIViewControllerRepresentable {
    let onPhoto: (UIImage?) -> Void
    let onClose: () -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let parent: PhotoPicker

        init(_ parent: PhotoPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.onClose()
            guard let provider = results.first?.itemProvider else { return }
            let onPhoto = parent.onPhoto
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                let image = object as? UIImage
                DispatchQueue.main.async { onPhoto(image) }
            }
        }
    }
}
