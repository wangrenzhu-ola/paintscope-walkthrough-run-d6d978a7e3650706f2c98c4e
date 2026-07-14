import Combine
import Foundation

final class WalkthroughStore: ObservableObject {
    @Published private(set) var walkthroughs: [Walkthrough] = []
    @Published var lastError: String?

    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(fileURL: URL? = nil) {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let appDirectory = baseURL.appendingPathComponent("PaintScope", isDirectory: true)
        self.fileURL = fileURL ?? appDirectory.appendingPathComponent("walkthroughs.json")
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        load()
    }

    func walkthrough(id: UUID) -> Walkthrough? {
        walkthroughs.first(where: { $0.id == id })
    }

    @discardableResult
    func create(title: String, addressNote: String) -> UUID {
        let walkthrough = Walkthrough(title: title, addressNote: addressNote)
        walkthroughs.insert(walkthrough, at: 0)
        persist()
        return walkthrough.id
    }

    func update(_ walkthrough: Walkthrough) {
        guard let index = walkthroughs.firstIndex(where: { $0.id == walkthrough.id }) else { return }
        var updated = walkthrough
        updated.updatedAt = Date()
        walkthroughs[index] = updated
        walkthroughs.sort { $0.updatedAt > $1.updatedAt }
        persist()
    }

    func delete(at offsets: IndexSet) {
        let deleted = offsets.map { walkthroughs[$0] }
        for index in offsets.sorted(by: >) {
            walkthroughs.remove(at: index)
        }
        for walkthrough in deleted {
            MediaStore.shared.removeAssets(for: walkthrough)
        }
        persist()
    }

    private func load() {
        do {
            guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
            let data = try Data(contentsOf: fileURL)
            walkthroughs = try decoder.decode([Walkthrough].self, from: data)
        } catch {
            lastError = "Saved walkthroughs could not be opened. The original file was left unchanged."
        }
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true,
                attributes: nil
            )
            let data = try encoder.encode(walkthroughs)
            try data.write(to: fileURL, options: .atomic)
            lastError = nil
        } catch {
            lastError = "Changes could not be saved locally. Try again before leaving the project."
        }
    }
}
