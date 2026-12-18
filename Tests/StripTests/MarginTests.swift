import Testing
import WindowCore

@Suite struct MarginTests {
    let frame = Rect(x: 0, y: 0, width: 2416, height: 1410)
    let visible = Rect(x: 24, y: 14, width: 2368, height: 1382)

    @Test func chatGPT() throws {
        let margin = try #require(Margin.between(frame: frame, visible: visible))
        #expect([margin.left, margin.top, margin.right, margin.bottom] == [24, 0, 24, 0])
    }

    @Test func verticalOnly() {
        let inset = Rect(x: frame.x, y: 41, width: frame.width, height: frame.height - 82)
        #expect(Margin.between(frame: frame, visible: inset) == .zero)
    }

    @Test func equalFrames() {
        #expect(Margin.between(frame: frame, visible: frame) == .zero)
    }

    @Test func roundingNoise() {
        #expect(Margin.between(frame: frame, visible: frame.insetBy(0.5)) == .zero)
    }

    @Test func laggingBounds() {
        var shifted = frame
        shifted.x += 1
        #expect(Margin.between(frame: frame, visible: shifted) == nil)
    }

    @Test func excessiveMargin() {
        #expect(Margin.between(frame: frame, visible: frame.insetBy(41)) == nil)
    }

    @Test func roundTrip() throws {
        let margin = try #require(Margin.between(frame: frame, visible: visible))
        #expect(margin.grow(visible) == Rect(x: frame.x, y: visible.y, width: frame.width, height: visible.height))
        #expect(margin.shrink(margin.grow(visible)) == visible)
    }
}
