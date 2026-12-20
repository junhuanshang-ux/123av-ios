import Foundation

final class PlaybackProgressStore {
    static let shared = PlaybackProgressStore()

    private let storageKey = "playback_progress_v1"
    private var positions: [String: Double] = [:]

    private init() {
        load()
    }

    func position(for key: String) -> Double {
        positions[key] ?? 0
    }

    func set(_ position: Double, for key: String) {
        guard position.isFinite, position > 0 else { return }
        positions[key] = position
        save()
    }

    func clear(for key: String) {
        positions.removeValue(forKey: key)
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: Double].self, from: data) else {
            return
        }
        positions = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(positions) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
