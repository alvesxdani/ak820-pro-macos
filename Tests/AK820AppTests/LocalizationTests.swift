import Foundation
import Testing

/// As tabelas ficam em Packaging e só entram no `.app`; aqui são lidas direto do repositório.
private func table(_ language: String) throws -> [String: String] {
    let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let data = try Data(contentsOf: root.appending(path: "Packaging/\(language).lproj/Localizable.strings"))
    return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
}

@Test func languagesHaveTheSameTexts() throws {
    let english = try table("en"), portuguese = try table("pt-BR")
    #expect(Set(english.keys) == Set(portuguese.keys))
    for (key, text) in portuguese { #expect(key == text) }
}

/// Um marcador trocado mostraria lixo ou derrubaria o app.
@Test func translationsKeepThePlaceholders() throws {
    for (key, text) in try table("en") {
        #expect(key.matches(of: /%(lld|@)/).map(\.output.0) == text.matches(of: /%(lld|@)/).map(\.output.0), "\(key)")
    }
}
