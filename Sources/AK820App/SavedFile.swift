import Foundation

/// Um valor guardado em JSON na pasta de dados do app.
struct SavedFile<Value: Codable> {
    let url: URL

    init(_ url: URL) { self.url = url }

    init(named name: String) {
        url = .applicationSupportDirectory.appending(path: "AK820Pro/\(name).json")
    }

    func load() -> Value? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    func save(_ value: Value) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
