import AK820Kit
import Testing
@testable import AK820App

@MainActor @Test func officialAnimationIsReadyToSend() async throws {
    let source = try SourceImage(contentsOf: #require(ScreenModel.officialAnimation))
    #expect(source.frames.count == 132)
    let animation = source.render(Framing())
    #expect(animation.frames.allSatisfy { $0.milliseconds == 50 })
    #expect(animation.blocks().count == 1057)
    #expect(Set(animation.frames.map(\.pixels)).count > 1)
}
