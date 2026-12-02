import WindowCore

/// Shows motion with window pictures while the real windows move once, underneath.
///
/// The landing sequence:
/// - Pictures go up first, then the real windows are written 0.034 s later.
/// - Write completions are counted to know when the windows landed.
/// - The pictures fade only when the
///   motion has settled, every window has landed and fresh pictures exist, or a time-out passes.
/// - Without pictures, windows are written directly, the windows with no animation.
@MainActor
public protocol StripPresenter: AnyObject {
    /// The pictures move at `velocity` (screen points per second, the strip's coordinates) as the next motion begins,
    /// so a swipe's landing carries on from the fingers. Applies only to the next `begin`.
    func carry(velocity: Point)
    /// Starts a motion. `focused` is the window that has focus once it lands, so the focus border
    /// can travel with the pictures. `lifted` is the window a command moved: its picture shrinks,
    /// travels over the others, then grows back. Returns a token for it, or nil when pictures are unavailable.
    /// `zoomed` shows each tiled picture at its destination, growing from a little smaller and fading in,
    /// as when focus comes from a floating or fullscreen window.
    func begin(moves: [String: (from: Rect, to: Rect)], still: [String: Rect], focused: String?, lifted: String?, zoomed: Bool) -> Int?
    /// Seconds to wait after `begin` before writing the real windows.
    var writeDelay: Double { get }
    /// Called when the system confirms a real window reached its frame for motion `token`.
    func landed(_ id: String, token: Int)
    /// Called after every write for motion `token` has been issued, with the windows involved.
    func writesIssued(_ ids: Set<String>, token: Int)
    /// Called when a window written without motion reached its frame, as on startup or a retile.
    func wrote(_ id: String)
    /// Draws the strip at `frames` right now, without animation, while fingers drag it.
    /// `ring` overrides the stationary border with a window rect and opacity.
    /// Returns false when pictures are unavailable.
    func preview(frames: [String: Rect], focused: String?, ring: (rect: Rect, opacity: Double)?) -> Bool
    /// Ends a drag preview that no motion took over, e.g. a swipe that settled where it began.
    func endPreview()
    /// Moves the pictures to `frames` with the motion springs, without writing any window.
    /// While a window is dragged, this opens the gap where it would land. Returns false when
    /// pictures are unavailable.
    func arrange(frames: [String: Rect]) -> Bool
}

public extension StripPresenter {
    func carry(velocity: Point) {}
    func preview(frames: [String: Rect], focused: String?) -> Bool {
        preview(frames: frames, focused: focused, ring: nil)
    }
    func arrange(frames: [String: Rect]) -> Bool { preview(frames: frames, focused: nil) }
    func wrote(_ id: String) {}
}
