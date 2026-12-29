import Combine
import Foundation
import ShelfLifeCore

/// 食品清单。清单存成一个 JSON 文件，照片各存一个文件，都只在本机。
final class FoodStore: ObservableObject {
    @Published private(set) var items: [FoodItem] = []
    @Published private(set) var errorMessage: String?

    private let folder: URL
    private var listURL: URL { folder.appendingPathComponent("items.json") }

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        folder = support.appendingPathComponent("ShelfLife", isDirectory: true)
        load()
    }

    func photoURL(for item: FoodItem) -> URL {
        folder.appendingPathComponent("\(item.id.uuidString).jpg")
    }

    /// 新增或更新；photo 为 nil 时保留原有照片。
    func save(_ item: FoodItem, photo: Data?) {
        var updated = items.filter { $0.id != item.id }
        updated.append(item)
        updated.sort { $0.expiry < $1.expiry }
        write(updated)
        if let photo {
            do {
                try photo.write(to: photoURL(for: item), options: .atomic)
            } catch {
                errorMessage = "照片没有保存成功，请检查剩余空间。"
            }
        }
    }

    func remove(_ item: FoodItem) {
        write(items.filter { $0.id != item.id })
        try? FileManager.default.removeItem(at: photoURL(for: item))
    }

    private func load() {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard FileManager.default.fileExists(atPath: listURL.path) else { return }
            items = try JSONDecoder().decode([FoodItem].self, from: Data(contentsOf: listURL))
        } catch {
            // 留下读不出的文件，避免下次保存时把它覆盖掉。
            let backup = folder.appendingPathComponent("items-\(Int(Date().timeIntervalSince1970)).bak")
            try? FileManager.default.moveItem(at: listURL, to: backup)
            errorMessage = "清单读取失败，原文件已备份，请重新添加食品。"
        }
    }

    private func write(_ updated: [FoodItem]) {
        items = updated
        do {
            try JSONEncoder().encode(updated).write(to: listURL, options: .atomic)
            errorMessage = nil
        } catch {
            errorMessage = "清单没有保存成功，请检查剩余空间。"
        }
    }
}
