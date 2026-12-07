import UIKit

/// Saves the user's collection (and their attached photos) in the app's Documents folder.

final class CollectionStore {
    static let shared = CollectionStore()

    private(set) var items: [HealthTopic] = []

    private let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!

    private var archiveURL: URL {
        documentsDirectory.appendingPathComponent("my_collection").appendingPathExtension("json")
    }

    private init() {
        items = loadFromDisk()
    }

    // MARK: - Reading

    func contains(_ topic: HealthTopic) -> Bool {
        items.contains(topic)   // Uses HealthTopic's == (compares ids)
    }

    func item(withID id: String) -> HealthTopic? {
        items.first { $0.id == id }
    }

    // MARK: - Changing

    func add(_ topic: HealthTopic) {
        guard !contains(topic) else { return }
        items.append(topic)
        saveToDisk()
    }

    func update(_ topic: HealthTopic) {
        guard let index = items.firstIndex(of: topic) else { return }
        items[index] = topic
        saveToDisk()
    }

    func remove(at index: Int) {
        let removed = items.remove(at: index)
        if let filename = removed.customImageFilename {
            deleteImage(named: filename)
        }
        saveToDisk()
    }

    func move(from sourceIndex: Int, to destinationIndex: Int) {
        let moved = items.remove(at: sourceIndex)
        items.insert(moved, at: destinationIndex)
        saveToDisk()
    }

    // MARK: - Disk

    private func saveToDisk() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        do {
            let data = try encoder.encode(items)
            try data.write(to: archiveURL, options: .atomic)
        } catch {
            print("Couldn't save collection: \(error)")
        }
    }

    private func loadFromDisk() -> [HealthTopic] {
        guard let data = try? Data(contentsOf: archiveURL) else { return [] }
        do {
            return try JSONDecoder().decode([HealthTopic].self, from: data)
        } catch {
            print("Couldn't read saved collection: \(error)")
            return []
        }
    }

    // MARK: - User photos
    func saveImage(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        let filename = UUID().uuidString + ".jpg"
        do {
            try data.write(to: documentsDirectory.appendingPathComponent(filename), options: .atomic)
            return filename
        } catch {
            print("Couldn't save photo: \(error)")
            return nil
        }
    }

    func loadImage(named filename: String) -> UIImage? {
        UIImage(contentsOfFile: documentsDirectory.appendingPathComponent(filename).path)
    }

    func deleteImage(named filename: String) {
        try? FileManager.default.removeItem(at: documentsDirectory.appendingPathComponent(filename))
    }
}
