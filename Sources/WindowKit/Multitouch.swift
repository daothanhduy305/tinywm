import Foundation
import os

/// Raw trackpad contacts from Apple's private MultitouchSupport framework, through
/// MTDeviceCreateList, MTRegisterContactFrameCallback, MTDeviceStart, MTDeviceStop.
///
/// The framework is opened at runtime, so nothing private is linked. Public gesture events
/// only reach the app under the pointer; these contacts arrive whichever app is in front.
@MainActor
public final class Multitouch {
    /// Each finger touching now, with an ID it keeps until it lifts and its position (0…1, y up), and the frame time in seconds.
    public var onFrame: ([(id: Int, x: Double, y: Double)], Double) -> Void = { _, _ in }
    /// Fingers touching now, and a count of touches that goes up each time the first finger lands.
    /// Set on the framework's thread so event taps read it without lag.
    public nonisolated static let touching = OSAllocatedUnfairLock(initialState: (fingers: 0, touch: 0))

    nonisolated fileprivate static func setTouching(_ n: Int) {
        touching.withLock { if $0.fingers == 0 && n > 0 { $0.touch += 1 }; $0.fingers = n }
    }

    /// Frames waiting for the main thread. While it is busy, a frame replaces the one before it
    /// when the finger count is the same, so a swipe catches up instead of replaying old frames.
    /// Positions are absolute, so no travel is lost; a change in finger count still arrives in order.
    private nonisolated static let pending = OSAllocatedUnfairLock(initialState: [([(id: Int, x: Double, y: Double)], Double)]())

    /// Queues a frame. Returns true when the main thread must be asked to take the queue.
    nonisolated fileprivate static func enqueue(_ touches: [(id: Int, x: Double, y: Double)], _ t: Double) -> Bool {
        pending.withLock {
            let wasEmpty = $0.isEmpty
            if let last = $0.last, last.0.count == touches.count { $0[$0.count - 1] = (touches, t) }
            else { $0.append((touches, t)) }
            return wasEmpty
        }
    }

    private var deviceList: CFArray?
    // shortcut: a stopped device must never be freed, or its dealloc stops it again and crashes; this keeps a few small objects per wake.
    private var retiredLists: [CFArray] = []
    private var devices: [UnsafeMutableRawPointer] = []
    private var stop: StopFn?
    nonisolated(unsafe) fileprivate static var current: Multitouch?

    private typealias Callback = @convention(c) (
        UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32
    ) -> Int32
    private typealias CreateListFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias RegisterFn = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void
    private typealias StartFn = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
    private typealias StopFn = @convention(c) (UnsafeMutableRawPointer) -> Void

    public init() {}

    /// Starts listening. Returns false when the framework or a trackpad is missing.
    @discardableResult
    public func start() -> Bool {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let lib = dlopen(path, RTLD_NOW),
              let createSym = dlsym(lib, "MTDeviceCreateList"),
              let registerSym = dlsym(lib, "MTRegisterContactFrameCallback"),
              let startSym = dlsym(lib, "MTDeviceStart"),
              let stopSym = dlsym(lib, "MTDeviceStop") else { return false }
        let create = unsafeBitCast(createSym, to: CreateListFn.self)
        let register = unsafeBitCast(registerSym, to: RegisterFn.self)
        let startDevice = unsafeBitCast(startSym, to: StartFn.self)
        stop = unsafeBitCast(stopSym, to: StopFn.self)

        guard let list = create()?.takeRetainedValue() else { return false }
        deviceList = list
        Self.current = self
        for i in 0..<CFArrayGetCount(list) {
            guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
            let device = UnsafeMutableRawPointer(mutating: raw)
            register(device, contactCallback)
            startDevice(device, 0)
            devices.append(device)
        }
        return !devices.isEmpty
    }

    /// Stops the old devices once and keeps them. Lists the replacement trackpads after wake.
    @discardableResult
    public func restart() -> Bool {
        for device in devices { stop?(device) }
        if let deviceList { retiredLists.append(deviceList) }
        deviceList = nil
        devices = []
        Self.pending.withLock { $0 = [] }
        Self.setTouching(0)
        return start()
    }

    fileprivate func drain() {
        let frames = Self.pending.withLock { f in defer { f = [] }; return f }
        for (touches, t) in frames { onFrame(touches, t) }
    }
}

/// One finger in MultitouchSupport's 96-byte contact record.
private enum Touch {
    static let stride = 96
    /// Stays the same from when a contact lands until it lifts.
    static let idOffset = 16
    static let stateOffset = 20
    static let xOffset = 32
    static let yOffset = 36
    /// "Make touch" and "touching": a finger resting on the pad.
    static let touchingStates: Set<Int32> = [3, 4]
    /// Which finger the pad thinks this is: 1 (thumb) to 5, briefly 12 while a thumb lands.
    static let fingerOffset = 24
    /// A still contact at the pad's bottom edge, such as a resting palm. It is not a finger,
    /// and counting it turns a 5-finger pinch into 6 and a 4-finger pinch into 5.
    static let restingID: Int32 = 10
}

/// Records the fingers touching and hands the frame to the main thread, unless a hop is already waiting.
private func post(_ touches: [(id: Int, x: Double, y: Double)], _ t: Double) {
    Multitouch.setTouching(touches.count)
    guard Multitouch.enqueue(touches, t) else { return }
    DispatchQueue.main.async { MainActor.assumeIsolated { Multitouch.current?.drain() } }
}

/// Runs on MultitouchSupport's own thread, so it copies the touches and hops to the main thread.
private let contactCallback: @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32
) -> Int32 = { _, data, count, timestamp, _ in
    guard let data, count > 0 else { post([], timestamp); return 0 }
    var touches: [(id: Int, x: Double, y: Double)] = []
    for i in 0..<Int(count) {
        let base = data + i * Touch.stride
        let state = base.load(fromByteOffset: Touch.stateOffset, as: Int32.self)
        guard Touch.touchingStates.contains(state),
              base.load(fromByteOffset: Touch.fingerOffset, as: Int32.self) != Touch.restingID else { continue }
        let x = Double(base.load(fromByteOffset: Touch.xOffset, as: Float.self))
        let y = Double(base.load(fromByteOffset: Touch.yOffset, as: Float.self))
        touches.append((Int(base.load(fromByteOffset: Touch.idOffset, as: Int32.self)), x, y))
    }
    post(touches, timestamp)
    return 0
}
