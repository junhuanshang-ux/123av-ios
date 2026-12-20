import Foundation
import Combine

final class FavoritesStore: ObservableObject {
    static let shared = FavoritesStore()

    @Published private(set) var items: [VideoItem] = []

    private let storageKey = "favorite_videos_v1"

    private init() {
        load()
    }

    func contains(_ item: VideoItem) -> Bool {
        items.contains { $0.code.caseInsensitiveCompare(item.code) == .orderedSame }
    }

    func toggle(_ item: VideoItem) {
        if let index = items.firstIndex(where: { $0.code.caseInsensitiveCompare(item.code) == .orderedSame }) {
            items.remove(at: index)
        } else {
            items.insert(item, at: 0)
        }
        save()
    }

    func clear() {
        items.removeAll()
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        if let decoded = try? JSONDecoder().decode([VideoItem].self, from: data) {
            items = decoded
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
