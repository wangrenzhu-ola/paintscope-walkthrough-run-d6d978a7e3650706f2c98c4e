import Foundation
import UIKit

final class MediaStore {
    static let shared = MediaStore()

    private let directoryURL: URL

    private init() {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directoryURL = baseURL.appendingPathComponent("PaintScope/Media", isDirectory: true)
    }

    func saveMetadataStrippedImage(_ image: UIImage) throws -> String {
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
            attributes: nil
        )
        let normalized = image.normalizedForEvidence(maxDimension: 1800)
        guard let data = normalized.jpegData(compressionQuality: 0.76) else {
            throw MediaStoreError.encodingFailed
        }
        let name = UUID().uuidString + ".jpg"
        try data.write(to: directoryURL.appendingPathComponent(name), options: .atomic)
        return name
    }

    func image(named name: String?) -> UIImage? {
        guard let name = name else { return nil }
        return UIImage(contentsOfFile: directoryURL.appendingPathComponent(name).path)
    }

    func data(named name: String?) -> Data? {
        guard let name = name else { return nil }
        return try? Data(contentsOf: directoryURL.appendingPathComponent(name))
    }

    func remove(name: String?) {
        guard let name = name else { return }
        try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(name))
    }

    func removeAssets(for walkthrough: Walkthrough) {
        walkthrough.rooms.flatMap(\.evidence).forEach { remove(name: $0.localAssetName) }
    }
}

enum MediaStoreError: Error {
    case encodingFailed
}

private extension UIImage {
    func normalizedForEvidence(maxDimension: CGFloat) -> UIImage {
        let scale = min(1, maxDimension / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
