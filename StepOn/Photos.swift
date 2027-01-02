import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

enum PhotoFile {
    /// Reads an image no larger than needed, turned the right way up.
    static func read(_ source: CGImageSource?, pixels: Int) -> CGImage? {
        guard let source else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
        ] as CFDictionary)
    }

    static func read(_ url: URL, pixels: Int) -> CGImage? {
        read(CGImageSourceCreateWithURL(url as CFURL, nil), pixels: pixels)
    }

    /// Saves a smaller copy without the location the camera adds. Returns what was saved.
    static func save(_ data: Data, to url: URL) -> CGImage? {
        guard let image = read(CGImageSourceCreateWithData(data as CFData, nil), pixels: 1600),
              let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(out, image, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
        return CGImageDestinationFinalize(out) ? image : nil
    }
}

/// A saved photo that fills whatever space it is given.
struct PhotoView: View {
    let url: URL
    let pixels: Int
    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(Color(uiColor: .secondarySystemBackground))
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .clipped()
            .task(id: url) {
                let (url, pixels) = (url, pixels)
                image = await Task.detached { PhotoFile.read(url, pixels: pixels).map { UIImage(cgImage: $0) } }.value
            }
    }
}

/// "Take photo" and "Choose photo" side by side.
struct AddPhotoButtons: View {
    let limit: Int
    let onPhotos: ([Data]) -> Void

    @State private var picked: [PhotosPickerItem] = []
    @State private var showingCamera = false

    var body: some View {
        HStack(spacing: 12) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { showingCamera = true } label: {
                    Label("Take photo", systemImage: "camera").frame(maxWidth: .infinity)
                }
            }
            PhotosPicker(selection: $picked, maxSelectionCount: limit, matching: .images) {
                Label(limit == 1 ? "Choose photo" : "Choose photos", systemImage: "photo").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            Task {
                var photos: [Data] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self) { photos.append(data) }
                }
                if !photos.isEmpty { onPhotos(photos) }
            }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraView { onPhotos([$0]) }.ignoresSafeArea()
        }
    }
}

struct CameraView: UIViewControllerRepresentable {
    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraView
        init(_ parent: CameraView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9) {
                parent.onPhoto(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
