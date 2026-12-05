import Testing
import WindowCore
private let halfWidth: StripSettings = { var s = StripSettings(); s.defaultWidth = 0.5; return s }()

@testable import StripEngine
@testable import StripModel

private let screen = Rect(x: 0, y: 0, width: 1000, height: 600)
private let m = StripMetrics(viewport: screen, gap: 0)

private func strip(_ widths: [Double], focus: Int? = 0) -> Strip {
    var s = Strip()
    s.columns = widths.enumerated().map { Column(id: "c\($0)", windows: ["w\($0)"], width: $1) }
    s.focusedColumn = focus
    return s
}

@Suite struct StripLayoutTests {
    @Test func twoHalfColumnsFillTheScreenWithGaps() {
        let g = StripMetrics(viewport: screen, gap: 10)
        let f = stripFrames(strip([0.5, 0.5]), g)
        #expect(f["w0"] == Rect(x: 10, y: 10, width: 485, height: 580))
        #expect(f["w1"] == Rect(x: 505, y: 10, width: 485, height: 580))
    }

    @Test func columnsPastTheScreenEdgeLeaveASliver() {
        var s = strip([0.5, 0.5, 0.5])
        s.scroll = 0
        let f = stripFrames(s, m)
        #expect(f["w2"]?.x == 998)
        s.scroll = 1000
        let g = stripFrames(s, m)
        #expect(g["w0"]?.x == -498)
        #expect(g["w2"]?.x == 0)
    }

    @Test func stackedWindowsShareTheColumnHeight() {
        var s = strip([0.5])
        s.columns[0].windows = ["a", "b"]
        let f = stripFrames(s, StripMetrics(viewport: screen, gap: 10))
        #expect(f["a"] == Rect(x: 10, y: 10, width: 485, height: 285))
        #expect(f["b"] == Rect(x: 10, y: 305, width: 485, height: 285))
    }

    @Test func fitScrollsJustEnoughToShowTheFocusedColumn() {
        var s = strip([0.5, 0.5, 0.5], focus: 2)
        #expect(scrollToFocus(s, m, mode: .fit) == 500)
        s.scroll = 500
        s.focusedColumn = 0
        #expect(scrollToFocus(s, m, mode: .fit) == 0)
        s.focusedColumn = 1
        s.scroll = 0
        #expect(scrollToFocus(s, m, mode: .fit) == 0)
    }

    @Test func centreNeverScrollsPastTheStripEnds() {
        let s = strip([0.5, 0.5, 0.5], focus: 1)
        #expect(scrollToFocus(s, m, mode: .center) == 250)
        let first = strip([0.5, 0.5, 0.5], focus: 0)
        #expect(scrollToFocus(first, m, mode: .center) == 0)
        let narrow = strip([0.3], focus: 0)
        #expect(scrollToFocus(narrow, m, mode: .center) == 0)
    }
}

@Suite struct StripCommandTests {
    @Test func newWindowsGoRightOfTheFocusedColumn() {
        var s = strip([0.5, 0.5], focus: 0)
        s.insert("new", width: 0.5, columnID: "n", focus: true)
        #expect(s.columns.map(\.id) == ["c0", "n", "c1"])
        #expect(s.focusedColumn == 1)
    }

    @Test func backgroundWindowsDoNotStealFocus() {
        var s = strip([0.5, 0.5], focus: 1)
        s.insert("bg", width: 0.5, columnID: "n", focus: false)
        #expect(s.focusedWindow == "w1")
    }

    @Test func removingTheFocusedColumnFocusesItsLeftNeighbour() {
        var s = strip([0.5, 0.5, 0.5], focus: 1)
        s.remove("w1")
        #expect(s.columns.map(\.id) == ["c0", "c2"])
        #expect(s.focusedColumn == 0)
        s.remove("w0")
        #expect(s.focusedWindow == "w2")
        s.remove("w2")
        #expect(s.focusedColumn == nil)
    }

    @Test func removingAColumnLeftOfFocusKeepsTheSameWindowFocused() {
        var s = strip([0.5, 0.5, 0.5], focus: 2)
        s.remove("w0")
        #expect(s.focusedWindow == "w2")
    }

    @Test func removingAWindowAboveTheFocusedOneInAStackKeepsItFocused() {
        var s = Strip()
        s.columns = [Column(id: "c", windows: ["a", "b", "c"], width: 0.5, focused: 1)]
        s.focusedColumn = 0
        s.remove("a")
        #expect(s.focusedWindow == "b")
        s.remove("b")
        #expect(s.focusedWindow == "c")
    }

    @Test func stackingMovesTheWindowIntoTheNeighbourColumn() {
        var s = strip([0.5, 0.5], focus: 1)
        s.stack(.left)
        #expect(s.columns.count == 1)
        #expect(s.columns[0].windows == ["w0", "w1"])
        #expect(s.focusedWindow == "w1")
        s.popOut(columnID: "p")
        #expect(s.columns.map(\.windows) == [["w0"], ["w1"]])
        #expect(s.focusedWindow == "w1")
    }

    @Test func moveSwapsColumnsAndStackedWindows() {
        var s = strip([0.3, 0.5], focus: 0)
        s.move(.right)
        #expect(s.columns.map(\.id) == ["c1", "c0"])
        #expect(s.focusedColumn == 1)
        s.columns[1].windows = ["w0", "x"]
        s.columns[1].focused = 1
        s.move(.up)
        #expect(s.columns[1].windows == ["x", "w0"])
    }

    @Test func nextWidthPresetUsesTheSameOrderAndWraps() {
        let presets = [0.333, 0.5, 0.667]
        #expect(nextWidthPreset(after: 0.4, presets) == 0.5)
        #expect(nextWidthPreset(after: 0.667, presets) == 0.333)
        #expect(nextWidthPreset(after: 0.333, presets, backward: true) == 0.667)
        #expect(nextWidthPreset(after: 0.4, presets, backward: true) == 0.333)
        #expect(nextWidthPreset(after: 0.5, []) == nil)
    }

    @Test func widthPresetsCycleAndFullWidthRestores() {
        var s = strip([0.5])
        s.cycleWidth([1.0 / 3, 0.5, 2.0 / 3])
        #expect(s.columns[0].width == 2.0 / 3)
        s.cycleWidth([1.0 / 3, 0.5, 2.0 / 3])
        #expect(s.columns[0].width == 1.0 / 3)
        s.cycleWidth([1.0 / 3, 0.5, 2.0 / 3], backward: true)
        #expect(s.columns[0].width == 2.0 / 3)
        s.cycleWidth([1.0 / 3, 0.5, 2.0 / 3], backward: true)
        #expect(s.columns[0].width == 0.5)
        s.cycleWidth([1.0 / 3, 0.5, 2.0 / 3])
        #expect(s.columns[0].width == 2.0 / 3)
        s.cycleWidth([1.0 / 3, 0.5, 2.0 / 3])
        #expect(s.columns[0].width == 1.0 / 3)
        s.setWidth(1)
        #expect(s.columns[0].width == 1)
        s.setWidth(1)
        #expect(s.columns[0].width == 1)
        s.nudgeWidth(by: -1)
        #expect(s.columns[0].width == 0.1)
        s.setWidth(0.5)
        #expect(s.columns[0].width == 0.5)
    }

    @Test func floatingTakesAWindowOffTheStripAndBack() {
        var s = strip([0.5, 0.5], focus: 0)
        s.toggleFloat("w0", width: 0.5, columnID: "f")
        #expect(s.floating == ["w0"])
        #expect(s.allWindows == ["w1"])
        s.toggleFloat("w0", width: 0.5, columnID: "f")
        #expect(s.floating.isEmpty)
        #expect(s.focusedWindow == "w0")
    }
}

@MainActor
final class FakeWindows: WindowSystem {
    var frames: [String: Rect] = [:]
    var focusedWindow: String?
    var fullScreen: Set<String> = []
    func setFrame(_ id: String, _ rect: Rect, completion: @escaping @MainActor (Rect?) -> Void) {
        frames[id] = rect
        completion(rect)
    }
    func focus(_ id: String) { focusedWindow = id }
    func isFullScreen(_ id: String) -> Bool { fullScreen.contains(id) }
    func frameOf(_ id: String) -> Rect? { frames[id] }
}

@MainActor
@Suite struct StripEngineTests {
    @Test func aDropBringsTheFocusedWindowBackOnScreen() {
        let (e, f) = make()
        for id in ["a", "b", "c", "d"] { f.focusedWindow = id; e.windowAdded(id) }
        e.beginDrag("d")
        // Edge scrolling went all the way back to the strip's start, away from d.
        e.dragScroll(by: -5000)
        e.endDrag(from: Rect(x: 0, y: 0, width: 10, height: 10))
        let r = f.frames["d"]!
        #expect(e.strip.focusedWindow == "d")
        #expect(r.x >= screen.x && r.maxX <= screen.maxX)
    }

    func make() -> (StripEngine, FakeWindows) {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5
        s.gap = 0
        return (StripEngine(windows: f, viewport: screen, settings: s), f)
    }

    @Test func openingWindowsAddsColumnsWithoutResizingOthers() {
        let (e, f) = make()
        f.focusedWindow = "a"; e.windowAdded("a")
        f.focusedWindow = "b"; e.windowAdded("b")
        f.focusedWindow = "c"; e.windowAdded("c")
        #expect(f.frames["a"]?.width == 500)
        #expect(f.frames["b"]?.width == 500)
        #expect(f.frames["c"] == Rect(x: 500, y: 0, width: 500, height: 600))
        #expect(e.strip.scroll == 500)
    }

    @Test(arguments: [true, false]) func backgroundWindowChangesPreserveFullscreenFocus(isFullScreen: Bool) {
        let (e, f) = make()
        for id in ["a", "b"] { f.focusedWindow = id; e.windowAdded(id) }
        f.fullScreen = isFullScreen ? ["fs"] : []
        let expectedFocus = isFullScreen ? "fs" : "b"

        f.focusedWindow = "fs"
        e.windowAdded("c")
        #expect(f.focusedWindow == expectedFocus)

        f.focusedWindow = "fs"
        e.windowRemoved("a")
        #expect(f.focusedWindow == expectedFocus)
    }

    @Test func focusLeftScrollsBackAndFocusesTheWindow() {
        let (e, f) = make()
        for id in ["a", "b", "c"] { f.focusedWindow = id; e.windowAdded(id) }
        e.focus(.left)
        e.focus(.left)
        #expect(f.focusedWindow == "a")
        #expect(f.frames["a"]?.x == 0)
        #expect(e.strip.scroll == 0)
    }

    @Test func clickingAWindowScrollsItIntoView() {
        let (e, f) = make()
        for id in ["a", "b", "c"] { f.focusedWindow = id; e.windowAdded(id) }
        e.windowFocused("a")
        #expect(e.strip.scroll == 0)
        #expect(f.frames["a"]?.x == 0)
    }

    @Test func focusThatMovesNothingIsNotMotion() {
        let (e, f) = make()
        for id in ["a", "b"] { f.focusedWindow = id; e.windowAdded(id) }
        f.focusedWindow = "a"; e.windowFocused("a")
        #expect(e.strip.focusedWindow == "a")
        #expect(!e.moved)
        f.focusedWindow = "c"; e.windowAdded("c")
        #expect(e.moved)
    }

    @Test func closingAWindowClosesTheGap() {
        let (e, f) = make()
        for id in ["a", "b"] { f.focusedWindow = id; e.windowAdded(id) }
        e.windowRemoved("a")
        #expect(f.frames["b"]?.x == 0)
    }

    @Test func aNewTabTakesTheOldTabsColumnAndWidth() {
        let (e, f) = make()
        for id in ["a", "b", "c"] { f.focusedWindow = id; e.windowAdded(id) }
        f.focusedWindow = "b"; e.windowFocused("b")
        e.fullWidth()
        f.focusedWindow = "t"
        e.windowReplaced("b", by: "t")
        #expect(e.strip.columns.map(\.windows) == [["a"], ["t"], ["c"]])
        #expect(e.strip.columns[1].width == 1)
        #expect(e.strip.focusedWindow == "t")
        #expect(f.frames["t"]?.width == 1000)
    }

    @Test func aTabSwapIsNotMotion() {
        let (e, f) = make()
        for id in ["a", "b"] { f.focusedWindow = id; e.windowAdded(id) }
        f.focusedWindow = "t"
        e.windowReplaced("b", by: "t")
        #expect(!e.moved)
    }

    @Test func aTabShownBeforeTheOldOneHidLeavesItsOwnColumn() {
        let (e, f) = make()
        for id in ["a", "b"] { f.focusedWindow = id; e.windowAdded(id) }
        e.fullWidth()
        f.focusedWindow = "t"; e.windowAdded("t")
        e.windowReplaced("b", by: "t")
        #expect(e.strip.columns.map(\.windows) == [["a"], ["t"]])
        #expect(e.strip.columns[1].width == 1)
        #expect(e.strip.focusedWindow == "t")
    }

    @Test func aWindowLeavingForFullscreenKeepsFocus() {
        let (e, f) = make()
        for id in ["a", "b"] { f.focusedWindow = id; e.windowAdded(id) }
        e.windowRemoved("b", refocus: false)
        #expect(f.focusedWindow == "b")
        #expect(e.strip.allWindows == ["a"])
    }
}

@Suite struct WorkspaceTests {
    private func filled(_ windows: [String]) -> Strip {
        var s = Strip()
        for w in windows { s.insert(w, width: 0.5, columnID: "c-\(w)", focus: true) }
        return s
    }

    private func start(_ windows: [String]) -> Workspaces {
        var ws = Workspaces()
        ws.current = filled(windows)
        ws.normalize()
        return ws
    }

    @Test func summaryStarsTheActiveWorkspaceAndFocusedColumnAndListsFloats() {
        var ws = start(["a", "b"])
        ws.current.addFloating("f")
        #expect(ws.summary == """
             ws0: empty
            *ws1 scroll=0: 0.5[a] | *0.5[b]  floating: [f]
             ws2: empty
            """)
    }

    @Test func thereIsAlwaysOneEmptyWorkspaceAboveAndBelow() {
        var ws = start(["a"])
        #expect(ws.strips.map(\.isEmpty) == [true, false, true])
        #expect(ws.active == 1)
        ws.switchBy(1)
        #expect(ws.active == 2)
        ws.switchBy(1)
        #expect(ws.active == 2)
        ws.switchTo(0)
        #expect(ws.active == 0)
        #expect(ws.strips.map(\.isEmpty) == [true, false, true])
    }

    @Test func movingAWindowIntoTheTopWorkspaceAddsANewEmptyOneAbove() {
        var ws = start(["a", "b"])
        ws.moveFocused(by: -1, width: 0.5, columnID: "x")
        #expect(ws.strips.map(\.allWindows) == [[], ["b"], ["a"], []])
        #expect(ws.active == 1)
    }

    @Test func leavingAnEmptyMiddleWorkspaceRemovesIt() {
        var ws = start(["a"])
        ws.switchBy(1)
        ws.current = filled(["b"])
        ws.normalize()
        #expect(ws.strips.count == 4)
        ws.remove("b")
        #expect(ws.strips.count == 4)
        ws.switchBy(-1)
        #expect(ws.strips.map(\.allWindows) == [[], ["a"], []])
        #expect(ws.active == 1)
    }

    @Test func movingAWindowKeepsItsColumnWidth() {
        var ws = start(["a", "b"])
        ws.current.columns[ws.current.focusedColumn!].width = 0.7
        ws.moveFocused(by: 1, width: 0.5, columnID: "x")
        #expect(ws.current.columns.map(\.width) == [0.7])
    }

    @Test func movingAWindowDownCarriesFocusAlong() {
        var ws = start(["a", "b"])
        ws.moveFocused(by: 1, width: 0.5, columnID: "x")
        #expect(ws.strips.map(\.allWindows) == [[], ["a"], ["b"], []])
        #expect(ws.active == 2)
        ws.moveFocused(by: -1, width: 0.5, columnID: "y")
        #expect(ws.active == 1)
        #expect(ws.strips.count == 3)
        #expect(Set(ws.current.allWindows) == ["a", "b"])
    }
}

@MainActor
@Suite struct WorkspaceEngineTests {
    @Test func switchingParksTheOtherWorkspaceAndFocusingSwitchesBack() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        f.focusedWindow = "b"; e.windowAdded("b")
        e.moveToWorkspace(by: 1)
        #expect(e.workspaces.active == 2)
        #expect(e.workspaces.strips.count == 4)
        #expect(f.frames["b"]?.x == 0)
        #expect(f.frames["a"]?.x == 999)
        e.switchWorkspace(by: -1)
        #expect(f.frames["b"]?.x == 999)
        #expect(f.frames["a"]?.x == 0)
        e.windowFocused("b")
        #expect(e.workspaces.active == 2)
        #expect(f.frames["a"]?.x == 999)
    }

    @Test func floatFocusCyclesTheFloatsAndReturnsToTheStrip() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        e.windowAdded("s", floating: true)
        e.windowAdded("t", floating: true)
        e.toggleFloatFocus(); #expect(f.focusedWindow == "s")
        e.toggleFloatFocus(); #expect(f.focusedWindow == "t")
        e.toggleFloatFocus(); #expect(f.focusedWindow == "a")
    }

    @Test func aWindowItsAppHidComesBackToItsColumn() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        f.focusedWindow = "b"; e.windowAdded("b")
        f.focusedWindow = "c"; e.windowAdded("c")
        let slot = e.slot(of: "b")
        #expect(slot == StripEngine.Slot(workspace: e.workspaces.active, column: 1, width: 0.5))
        e.windowRemoved("b")
        f.focusedWindow = "a"; e.windowFocused("a")
        e.restore("b", to: slot!)
        #expect(e.strip.columns.map(\.windows) == [["a"], ["b"], ["c"]])
        #expect(e.strip.focusedWindow == "a")
    }

    @Test func aHiddenFloatComesBackFloating() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        e.windowAdded("s", floating: true)
        let slot = e.slot(of: "s")!
        #expect(slot.column == nil)
        e.windowRemoved("s")
        e.restore("s", to: slot)
        #expect(e.strip.floating == ["s"])
    }

    @Test func floatFocusDoesNothingWithoutFloats() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        e.toggleFloatFocus()
        #expect(f.focusedWindow == "a")
    }

    @Test func aFloatingWindowComesBackWhereItWasWithItsOwnSize() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        f.frames["s"] = Rect(x: 120, y: 80, width: 300, height: 200)
        e.windowAdded("s", floating: true)
        e.switchWorkspace(by: 1)
        #expect(f.frames["s"]?.x == 999)
        #expect(f.frames["s"]?.width == 300)
        e.switchWorkspace(by: -1)
        #expect(f.frames["s"] == Rect(x: 120, y: 80, width: 300, height: 200))
        #expect(f.frames["a"]?.x == 0)
    }

    @Test(arguments: [false, true], [false, true])
    func mostlyOffScreenFloatsAreRescuedOnArrivalAndRestore(restoring: Bool, hidden: Bool) {
        let f = FakeWindows()
        let display = Rect(x: 0, y: 39, width: 1710, height: 1073)
        let e = StripEngine(windows: f, viewport: display)
        f.frames["float"] = Rect(x: 1709, y: 1060, width: 230, height: 408)
        if restoring {
            var ws = Workspaces()
            ws.current.insert("tile", width: 0.5, columnID: "tile", focus: true)
            ws.normalize()
            ws.add("float", toWorkspace: hidden ? 2 : 1, width: 0.5, columnID: "float", floating: true)
            e.restore(ws)
        } else {
            e.windowAdded("tile")
            e.windowAdded("float", floating: true, workspace: hidden ? 2 : 1)
        }
        if hidden { e.switchWorkspace(by: 1) }
        #expect(f.frames["float"] == Rect(x: 740, y: 371.5, width: 230, height: 408))
        #expect(Rect(x: 2000, y: 2000, width: 2000, height: 1200).rescued(on: display)
                == Rect(x: -145, y: -24.5, width: 2000, height: 1200))
    }

    @Test(arguments: [false, true])
    func mostlyVisibleFloatsKeepTheirHomeAcrossParking(restoring: Bool) {
        let f = FakeWindows()
        let display = Rect(x: 0, y: 39, width: 1710, height: 1073)
        let home = Rect(x: 1560, y: 150, width: 230, height: 408)
        let e = StripEngine(windows: f, viewport: display)
        f.frames["float"] = home
        if restoring {
            var ws = Workspaces()
            ws.current.addFloating("float")
            ws.normalize()
            e.restore(ws)
        } else { e.windowAdded("float", floating: true) }
        #expect(f.frames["float"] == home)
        e.switchWorkspace(by: 1)
        let parked = f.frames["float"]
        e.apply()
        e.switchWorkspace(by: -1)
        #expect(f.frames["float"] == home)
        // The app can still report its parked position while an unpark write is pending.
        f.frames["float"] = parked
        e.switchWorkspace(by: 1)
        e.switchWorkspace(by: -1)
        #expect(f.frames["float"] == home)
    }

    @Test func movingTheOnlyWindowDownLeavesOneEmptyWorkspaceAbove() {
        let f = FakeWindows()
        let e = StripEngine(windows: f, viewport: screen, settings: halfWidth)
        f.focusedWindow = "a"; e.windowAdded("a")
        e.moveToWorkspace(by: 1)
        #expect(e.workspaces.strips.map(\.isEmpty) == [true, false, true])
        #expect(e.workspaces.active == 1)
    }
}

@Suite struct MinimapTests {
    @Test func rowsCoverNonEmptyWorkspacesAndMarkTheView() {
        var ws = Workspaces()
        var s = Strip()
        s.insert("a", width: 0.5, columnID: "1", focus: true)
        s.insert("b", width: 0.5, columnID: "2", focus: true)
        s.insert("c", width: 0.5, columnID: "3", focus: true)
        s.scroll = 500
        ws.current = s
        ws.normalize()
        let rows = minimapRows(ws, m)
        #expect(rows.count == 1)
        #expect(rows[0].windows.map(\.id) == ["a", "b", "c"])
        #expect(rows[0].windows.first { $0.focused }?.id == "c")
        #expect(rows[0].viewport == Rect(x: 500, y: 0, width: 1000, height: 600))
        #expect(rows[0].width == 1500)
        ws.switchBy(1)
        #expect(minimapRows(ws, m).map(\.isActive) == [false, true])
        ws.switchTo(0)
        #expect(minimapRows(ws, m).map(\.isActive) == [true, false])
    }
}

@MainActor
final class FakePresenter: StripPresenter {
    var accept = true
    var writeDelay = 0.034
    var begun: [(moves: [String: (from: Rect, to: Rect)], still: [String: Rect])] = []
    var focused: [String?] = []
    var lifted: [String?] = []
    var zoomed: [Bool] = []
    var landedIDs: [String] = []
    var issued: Set<String>?
    var carriedVelocities: [Point] = []
    var begunVelocities: [Point?] = []
    func carry(velocity: Point) { carriedVelocities.append(velocity) }
    func begin(moves: [String: (from: Rect, to: Rect)], still: [String: Rect], focused: String?, lifted: String?, zoomed: Bool) -> Int? {
        begunVelocities.append(carriedVelocities.last)
        begun.append((moves, still))
        self.focused.append(focused)
        self.lifted.append(lifted)
        self.zoomed.append(zoomed)
        return accept ? begun.count : nil
    }
    func landed(_ id: String, token: Int) { landedIDs.append(id) }
    var previews: [[String: Rect]] = []
    var endedPreviews = 0
    var previewRings: [(rect: Rect, opacity: Double)?] = []
    func preview(frames: [String: Rect], focused: String?, ring: (rect: Rect, opacity: Double)?) -> Bool {
        previews.append(frames)
        previewRings.append(ring)
        return accept
    }
    func endPreview() { endedPreviews += 1 }
    func writesIssued(_ ids: Set<String>, token: Int) { issued = ids }
    var wroteIDs: [String] = []
    func wrote(_ id: String) { wroteIDs.append(id) }
}

@MainActor
final class CountingWindows: WindowSystem {
    var writes: [String: [Rect]] = [:]
    var focusedWindow: String?
    func setFrame(_ id: String, _ rect: Rect, completion: @escaping @MainActor (Rect?) -> Void) {
        writes[id, default: []].append(rect)
        completion(rect)
    }
    func focus(_ id: String) { focusedWindow = id }
}

@MainActor
@Suite struct PresenterTests {
    @Test func focusingAFloatOnAnotherWorkspaceKeepsItsPictureAboveTiles() {
        let w = FakeWindows()
        let e = StripEngine(windows: w, viewport: screen, settings: halfWidth)
        let p = FakePresenter()
        e.presenter = p
        w.focusedWindow = "a"; e.windowAdded("a")
        w.frames["float"] = Rect(x: 120, y: 80, width: 300, height: 200)
        e.windowAdded("float", floating: true)
        e.switchWorkspace(by: 1)
        w.focusedWindow = "b"; e.windowAdded("b")
        p.focused = []

        // Overview reports the selection before the window system changes focus.
        e.windowFocused("float")

        #expect(w.focusedWindow == "b")
        #expect(e.strip.focusedWindow == "a")
        #expect(p.focused == ["float"])
    }

    func make() -> (StripEngine, CountingWindows, FakePresenter, TestClock) {
        let w = CountingWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: w, viewport: screen, settings: s)
        let p = FakePresenter()
        let clock = TestClock()
        e.presenter = p
        e.clock = clock
        for id in ["a", "b", "c"] { w.focusedWindow = id; e.windowAdded(id) }
        clock.advance(by: 1)
        w.writes = [:]
        return (e, w, p, clock)
    }

    @Test func focusFromOffStripAndTilingAFloatZoomIn() {
        let (e, w, p, clock) = make()
        w.focusedWindow = "float"; e.windowAdded("float", floating: true)
        e.windowFocused("a", zoom: true)
        #expect(p.zoomed.last == true)
        #expect(p.lifted.last == .some(nil))
        clock.advance(by: 1)
        e.windowFocused("c")
        #expect(p.zoomed.last == false)
        clock.advance(by: 1)
        let count = p.begun.count
        e.windowFocused("c", zoom: true)
        #expect(p.begun.count == count)
        e.windowFocused("a")
        #expect(p.zoomed.last == false)
        clock.advance(by: 1)
        w.focusedWindow = "float"
        e.toggleFloat()
        #expect(p.zoomed.last == true)
        #expect(p.lifted.last == .some(nil))
        #expect(p.begun.last?.moves["float"] != nil)
    }

    @Test func aMovedWindowIsLifted() {
        let (e, _, p, clock) = make()
        e.move(.left)
        #expect(p.lifted.last == "c")
        clock.advance(by: 1)
        e.focus(.left)
        #expect(p.lifted.last == .some(nil))
    }

    @Test func aWindowMovedInItsStackOrToAnotherWorkspaceIsLifted() {
        let (e, _, p, clock) = make()
        e.stack(.left)
        clock.advance(by: 1)
        e.move(.up)
        #expect(p.lifted.last == "c")
        #expect(p.begun.last!.moves["c"] != nil)
        clock.advance(by: 1)
        e.moveToWorkspace(by: 1)
        #expect(p.lifted.last == "c")
    }

    @Test func aFullWidthWindowMovedIsLiftedInPlace() {
        let (e, _, p, clock) = make()
        e.fullWidth()
        clock.advance(by: 1)
        let frame = e.frame(of: "c")!
        e.move(.left)
        #expect(p.lifted.last == "c")
        #expect(p.begun.last!.moves["c"].map { $0.from == frame && $0.to == frame } == true)
    }

    @Test func theWindowsALiftedOnePassesTravelAlongTheStrip() {
        let (e, _, p, clock) = make()
        e.fullWidth()
        clock.advance(by: 1)
        e.move(.left)
        // b was just left of the screen and ends just right of it, crossing under c.
        let b = p.begun.last!.moves["b"]!
        #expect(b.from.x == -500)
        #expect(b.to.x == 1000)
    }

    @Test func aWorkspaceAWindowIsCarriedToComesInAsItWasThenMakesRoom() {
        let (e, _, p, clock) = make()
        e.moveToWorkspace(by: 1)
        e.fullWidth()
        e.switchWorkspace(by: -1)
        clock.advance(by: 1)
        e.moveToWorkspace(by: 1)
        #expect(p.lifted.last == "b")
        // c filled the screen; it comes up from below there, then moves aside for b.
        let c = p.begun.last!.moves["c"]!
        #expect(c.from == Rect(x: 0, y: 600, width: 1000, height: 600))
        #expect(c.to.x == -500)
    }

    @Test func aMoveThatChangesNothingLiftsNothing() {
        let (e, _, p, _) = make()
        let count = p.begun.count
        e.move(.right)
        e.move(.up)
        #expect(p.begun.count == count)
    }

    @Test func windowsWrittenWithoutMotionAreReportedSoTheirPicturesAreRetaken() {
        let (e, _, p, clock) = make()
        #expect(Set(p.wroteIDs) == ["a", "b", "c"])
        p.wroteIDs = []
        e.focusColumn(0)
        clock.advance(by: 1)
        #expect(p.wroteIDs.isEmpty)
        #expect(!p.landedIDs.isEmpty)
        e.retile()
        #expect(Set(p.wroteIDs) == ["a", "b", "c"])
    }

    @Test func aRestoredWindowOnAHiddenWorkspaceIsParkedAtItsColumnSize() {
        let w = CountingWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: w, viewport: screen, settings: s)
        var ws = Workspaces()
        ws.current.insert("a", width: 0.5, columnID: "ca", focus: true)
        ws.normalize()
        let shown = ws.active
        ws.switchBy(1)
        ws.current.insert("b", width: 0.4, columnID: "cb", focus: true)
        ws.normalize()
        ws.switchTo(shown)
        e.restore(ws)
        #expect(w.writes["b"]?.last?.width == screen.width * 0.4)
        #expect(w.writes["b"]?.last?.height == screen.height)
    }

    @Test func picturesGoUpFirstThenEachRealWindowIsWrittenOnce() {
        let (e, w, p, clock) = make()
        e.focusColumn(0)
        #expect(w.writes["a"] == nil)
        #expect(p.begun.last?.moves["a"]?.from.x == -498)
        #expect(p.begun.last?.moves["a"]?.to == Rect(x: 0, y: 0, width: 500, height: 600))
        clock.advance(by: 0.034)
        #expect(w.writes["a"] == [Rect(x: 0, y: 0, width: 500, height: 600)])
        #expect(p.issued == Set(["a", "b", "c"]))
        #expect(Set(p.landedIDs) == ["a", "b", "c"])
    }

    @Test func aColumnHiddenPastTheFarEdgeSlidesPastTheNearOne() {
        // The left display: the right edge is blocked, so columns past it hide past the left edge.
        let (e, w, p, clock) = make()
        e.neighbours = [Rect(x: 1000, y: 0, width: 1000, height: 600)]
        e.focusColumn(0)
        #expect(p.begun.last?.moves["c"]?.from.x == 500)
        #expect(p.begun.last?.moves["c"]?.to.x == 998)
        clock.advance(by: 0.034)
        #expect(w.writes["c"]?.last?.x == -498)
        e.focusColumn(2)
        #expect(p.begun.last?.moves["c"]?.from.x == 998)
        #expect(p.begun.last?.moves["c"]?.to.x == 500)
    }

    @Test func aColumnBarelyReachingTheBlockedEdgeSlidesPastIt() {
        // c would show 50 points beside the right display, so it hides past the left edge.
        let (e, w, p, clock) = make()
        e.neighbours = [Rect(x: 1000, y: 0, width: 1000, height: 600)]
        e.settings.nudge = 0.05
        e.focusColumn(1)
        e.narrower()
        e.focusColumn(0)
        #expect(p.begun.last?.moves["c"]?.to.x == 998)
        clock.advance(by: 0.034)
        #expect(w.writes["c"]?.last?.x == -498)
    }

    @Test func aColumnHiddenPastTheFarLeftEdgeSlidesPastTheNearOne() {
        // The right display: the left edge is blocked, so columns past it hide past the right edge.
        let (e, w, p, clock) = make()
        e.neighbours = [Rect(x: -1000, y: 0, width: 1000, height: 600)]
        clock.advance(by: 1)
        #expect(w.writes["a"]?.last?.x == 998)
        e.focusColumn(0)
        #expect(p.begun.last?.moves["a"]?.from.x == -498)
        #expect(p.begun.last?.moves["a"]?.to.x == 0)
    }

    @Test func retileWritesEveryWindowAgainAtOnce() {
        let (e, w, p, _) = make()
        let begun = p.begun.count
        e.retile()
        #expect(Set(w.writes.keys) == ["a", "b", "c"])
        #expect(w.writes["a"] == [e.frame(of: "a")!])
        #expect(p.begun.count == begun)
    }

    @Test func theFocusedWindowAfterTheMoveIsPassedOn() {
        let (e, _, p, _) = make()
        e.focusColumn(0)
        #expect(p.focused.last == "a")
    }

    @Test func unmovedWindowsAreDrawnStill() {
        let (e, _, p, _) = make()
        e.wider()
        let last = p.begun.last!
        #expect(last.moves["c"] != nil)
        #expect(last.still.keys.contains("a") || last.moves["a"] != nil)
    }

    @Test func withoutPicturesWindowsMoveAtOnce() {
        let (e, w, p, _) = make()
        p.accept = false
        e.focusColumn(0)
        #expect(w.writes["a"] == [Rect(x: 0, y: 0, width: 500, height: 600)])
    }

    @Test func workspaceSwitchSlidesPicturesAndParksRealWindows() {
        let (e, w, p, clock) = make()
        e.moveToWorkspace(by: 1)
        clock.advance(by: 1)
        w.writes = [:]
        e.switchWorkspace(by: -1)
        let m = p.begun.last!.moves
        // Going up: the leaving workspace slides down out of view, the arriving one comes from above.
        #expect((m["c"]?.to.y ?? 0) > 0)
        #expect((m["a"]?.from.y ?? 0) < 0)
        clock.advance(by: 0.034)
        #expect(w.writes["c"]?.last?.x == 999)
    }
}

@MainActor
@Suite struct FrameLookupTests {
    @Test func frameOfReportsOnlyWindowsOnTheActiveStrip() {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        f.focusedWindow = "b"; e.windowAdded("b")
        #expect(e.frame(of: "b") == Rect(x: 500, y: 0, width: 500, height: 600))
        e.moveToWorkspace(by: 1)
        #expect(e.frame(of: "a") == nil)
        #expect(e.frame(of: "b") == Rect(x: 0, y: 0, width: 500, height: 600))
    }
}

@MainActor
@Suite struct ViewMemoryTests {
    /// x, a, b, c at half width on a 1000-point screen, with a and b on screen and b focused.
    func make() -> (StripEngine, FakeWindows) {
        let f = FakeWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        for id in ["x", "a", "b", "c"] { f.focusedWindow = id; e.windowAdded(id) }
        e.focus(.left); e.focus(.left); e.focus(.right)
        #expect(e.strip.scroll == 500)
        #expect(e.strip.focusedWindow == "b")
        return (e, f)
    }

    @Test func cyclingBackToTheOriginalWidthReturnsToTheSameView() {
        let (e, _) = make()
        e.cycleWidth() // 2/3
        #expect(e.strip.scroll > 500)
        e.cycleWidth() // 1/3, narrower than before
        #expect(e.strip.scroll == 500)
    }

    @Test func nudgingWiderThenNarrowerReturnsToTheSameView() {
        let (e, _) = make()
        e.wider()
        e.narrower()
        #expect(e.strip.scroll == 500)
    }

    @Test func movingFocusAwayForgetsTheView() {
        let (e, _) = make()
        e.fullWidth()
        e.focus(.left)
        e.focus(.right)
        #expect(e.strip.viewBeforeGrow == nil)
    }
}

@Suite struct SwipeRecognizerTests {
    @Test func aPinchDoesNotBeginASwipe() {
        var r = SwipeRecognizer()
        r.fingers = 4
        func four(_ spread: Double, x: Double = 0.5) -> [(id: Int, x: Double, y: Double)] {
            [(0, x - spread, 0.5), (1, x + spread, 0.5), (2, x, 0.5 - spread), (3, x, 0.5 + spread)]
        }
        #expect(r.feed(four(0.3), at: 0).isEmpty)
        #expect(r.feed(four(0.2, x: 0.54), at: 0.01).isEmpty)
        #expect(r.feed(four(0.1, x: 0.56), at: 0.02).isEmpty)
        #expect(r.feed([], at: 0.03).isEmpty)
        #expect(r.feed(four(0.1), at: 0.04).isEmpty)
        #expect(r.feed(four(0.1, x: 0.55), at: 0.05).first == .began(.horizontal))
    }

    func three(_ x: Double, _ y: Double = 0.5) -> [(id: Int, x: Double, y: Double)] {
        [(0, x - 0.1, y), (1, x, y), (2, x + 0.1, y)]
    }

    @Test func aThumbPinchDoesNotBeginASwipe() {
        var r = SwipeRecognizer()
        r.fingers = 4
        /// Three fingers along the top shifted by `x`, and the thumb below them.
        func hand(x: Double = 0, thumb: (x: Double, y: Double) = (0.45, 0.3)) -> [(id: Int, x: Double, y: Double)] {
            [(0, 0.4 + x, 0.7), (1, 0.5 + x, 0.72), (2, 0.6 + x, 0.7), (3, thumb.x, thumb.y)]
        }
        #expect(r.feed(hand(), at: 0).isEmpty)
        // The thumb sweeps up and across while the fingers barely drift: the average moves 0.041
        // and the spread changes less than that, yet the fingers do not move with the thumb.
        #expect(r.feed(hand(x: 0.01, thumb: (0.55, 0.4)), at: 0.05).isEmpty)
        #expect(r.feed([], at: 0.1).isEmpty)
        // The whole hand moving sideways is a swipe.
        #expect(r.feed(hand(), at: 0.15).isEmpty)
        #expect(r.feed(hand(x: 0.05, thumb: (0.5, 0.3)), at: 0.2).first == .began(.horizontal))
    }

    @Test func aSwipeStartsAfterTheThresholdAndLocksSideways() {
        var r = SwipeRecognizer()
        #expect(r.feed(three(0.5), at: 0).isEmpty)
        #expect(r.feed(three(0.51), at: 0.01).isEmpty)
        let e = r.feed(three(0.54), at: 0.02)
        #expect(e.first == .began(.horizontal))
        #expect(e.count == 2)
        #expect(r.feed(three(0.56), at: 0.03) == [.moved(dx: 0.020000000000000018, dy: 0)])
    }

    @Test func liftingEndsWithAVelocityAlongTheAxis() {
        var r = SwipeRecognizer()
        _ = r.feed(three(0.5), at: 0)
        _ = r.feed(three(0.45), at: 0.02)
        _ = r.feed(three(0.40), at: 0.04)
        let e = r.feed([], at: 0.05)
        guard case .ended(let v)? = e.first else { Issue.record("expected end"); return }
        #expect(v < -2 && v > -3)
    }

    @Test func twoFingersNeverStartAThreeFingerSwipe() {
        var r = SwipeRecognizer()
        for i in 0..<10 { #expect(r.feed([(0, 0.3 + Double(i) * 0.05, 0.5), (1, 0.4, 0.5)], at: Double(i) * 0.01).isEmpty) }
    }

    @Test func diagonalTravelWaitsForAClearAxis() {
        var r = SwipeRecognizer()
        _ = r.feed(three(0.5, 0.5), at: 0)
        #expect(r.feed(three(0.53, 0.53), at: 0.01).isEmpty)
        #expect(r.feed(three(0.53, 0.60), at: 0.02).first == .began(.vertical))
    }
}

@MainActor
@Suite struct SwipeEngineTests {
    func make() -> (StripEngine, CountingWindows, FakePresenter) {
        let w = CountingWindows()
        var s = StripSettings(); s.defaultWidth = 0.5; s.gap = 0
        let e = StripEngine(windows: w, viewport: screen, settings: s)
        let p = FakePresenter()
        e.presenter = p
        for id in ["a", "b", "c", "d"] { w.focusedWindow = id; e.windowAdded(id) }
        e.focusColumn(0)
        #expect(e.strip.scroll == 0)
        return (e, w, p)
    }

    @Test func snapPointsAreColumnEdgesInsideTheStrip() {
        let (e, _, _) = make()
        #expect(snapPoints(e.strip, e.metrics) == [0, 500, 1000])
    }

    @Test func theStripFollowsTheFingersThenSnapsToTheNearestColumn() {
        let (e, _, p) = make()
        e.beginSwipe()
        e.swipe(by: -0.2) // fingers left: strip moves left by 0.2 x 1.5 screens = 300 points
        #expect(abs((p.previews.last?["a"]?.x ?? 0) + 300) < 0.001)
        e.endSwipe(velocity: 0)
        #expect(e.strip.scroll == 500)
    }

    @Test func aFastFlickCarriesFurther() {
        let (e, _, _) = make()
        e.beginSwipe()
        e.swipe(by: -0.1)
        e.endSwipe(velocity: -4) // 150 points dragged, projected 1800 further
        #expect(e.strip.scroll == 1000)
    }

    @Test func aShortFlickMovesOneColumn() {
        let (e, _, _) = make()
        e.beginSwipe()
        e.swipe(by: -0.05)
        e.endSwipe(velocity: -0.6) // 75 points dragged, projected 270 further, nearest 500
        #expect(e.strip.scroll == 500)
    }

    @Test func aFlickNeverSnapsBack() {
        let (e, _, _) = make()
        e.beginSwipe()
        e.swipe(by: -0.34)
        e.endSwipe(velocity: -0.5) // 510 points dragged, projected to 735: nearest is 500, behind the fingers
        #expect(e.strip.scroll == 1000)
    }

    @Test func focusFollowsWhenTheFocusedColumnLeavesTheScreen() {
        let (e, w, _) = make()
        e.beginSwipe()
        e.swipe(by: -0.7)
        e.endSwipe(velocity: 0)
        #expect(e.strip.scroll == 1000)
        #expect(e.strip.focusedWindow == "c")
        #expect(w.focusedWindow == "c")
    }

    @Test func swipingToTheEndFocusesTheNarrowLastColumn() {
        let w = CountingWindows()
        var s = StripSettings(); s.defaultWidth = 0.9; s.gap = 0
        let e = StripEngine(windows: w, viewport: screen, settings: s)
        e.presenter = FakePresenter()
        w.focusedWindow = "a"; e.windowAdded("a")
        e.settings.defaultWidth = 0.3
        w.focusedWindow = "b"; e.windowAdded("b")
        e.focusColumn(0)
        e.beginSwipe()
        e.swipe(by: -0.5)
        e.endSwipe(velocity: 0)
        #expect(e.strip.scroll == 200) // b right-aligned, a cut off at the left
        #expect(e.strip.focusedWindow == "b")
        #expect(w.focusedWindow == "b")
    }

    @Test func withCenterFocusASwipeCentresAColumnAndFocusesIt() {
        let (e, w, _) = make()
        e.settings.scrollMode = .center
        #expect(snapPoints(e.strip, e.metrics, mode: .center) == [0, 250, 750, 1000])
        e.beginSwipe()
        e.swipe(by: -0.4) // 600 points
        e.endSwipe(velocity: 0)
        #expect(e.strip.scroll == 750)
        #expect(e.strip.focusedWindow == "c")
        #expect(w.focusedWindow == "c")
    }

    @Test func pullingPastTheEndRubberBandsAndReturns() {
        let (e, _, p) = make()
        e.beginSwipe()
        e.swipe(by: 0.2) // fingers right at the start of the strip
        #expect(abs((p.previews.last?["a"]?.x ?? 0) - 90) < 0.001)
        e.endSwipe(velocity: 0)
        #expect(e.strip.scroll == 0)
        #expect(p.endedPreviews == 1)
    }

    @Test(arguments: [1, -1])
    func verticalSwipeLandingUsesLiftOffVelocity(direction: Int) {
        for (travel, velocity, switches) in [(0.04, 0.5, true), (0.04, 0.49, false), (0.2, -0.5, false)] {
            let (e, _, p) = make()
            let original = e.workspaces.active
            let speed = Double(direction) * velocity
            e.beginVerticalSwipe()
            e.swipeVertical(by: Double(direction) * travel)
            e.endVerticalSwipe(velocity: speed)
            #expect(e.workspaces.active == original + (switches ? direction : 0))
            let carried = Point(x: 0, y: -speed * e.swipeScale * screen.height)
            #expect(p.carriedVelocities == [carried])
            #expect(p.begunVelocities.last == carried)
        }
    }

    @Test(arguments: [1, -1])
    func verticalSwipeResistsTravelPastOneWorkspace(direction: Int) {
        let (e, _, p) = make()
        e.beginVerticalSwipe()
        e.swipeVertical(by: Double(direction) / e.swipeScale)
        #expect(abs((p.previews.last?["a"]?.y ?? 0) + Double(direction) * screen.height) < 0.001)
        e.swipeVertical(by: Double(direction) * 0.4 / e.swipeScale)
        let offset = -Double(direction) * 1.12 * screen.height
        #expect(abs((p.previews.last?["a"]?.y ?? 0) - offset) < 0.001)
        e.endVerticalSwipe(velocity: 0)
        #expect(e.workspaces.active == 1 + direction)
    }

    @Test(arguments: [1, -1])
    func verticalFlickAtAnEndSpringsBackWithResistedVelocity(direction: Int) {
        let (e, _, p) = make()
        e.switchWorkspace(by: direction)
        let original = e.workspaces.active
        e.beginVerticalSwipe()
        e.swipeVertical(by: Double(direction) * 0.04)
        let speed = Double(direction) * 0.6
        e.endVerticalSwipe(velocity: speed)
        #expect(e.workspaces.active == original)
        #expect(p.carriedVelocities == [Point(x: 0, y: -speed * e.swipeScale * screen.height * 0.3)])
    }

    @Test func verticalSwipeFadesTheRingAtItsLandingSpotAcrossAnEmptyWorkspace() {
        let (e, _, p) = make()
        let rect = stripFrames(e.strip, e.metrics, clamp: false)["a"]
        e.beginVerticalSwipe()
        e.swipeVertical(by: 0.2)
        #expect(p.previewRings.last??.rect == rect)
        #expect(abs((p.previewRings.last??.opacity ?? -1) - 0.7) < 0.001)
        e.swipeVertical(by: 1)
        #expect(p.previewRings.last??.opacity == 0)
        e.endVerticalSwipe(velocity: 0)
        #expect(e.strip.focusedWindow == nil)
        e.beginVerticalSwipe()
        e.swipeVertical(by: -0.2)
        #expect(p.previewRings.last??.rect == rect)
        #expect(abs((p.previewRings.last??.opacity ?? -1) - 0.3) < 0.001)
        e.swipeVertical(by: -1)
        #expect(p.previewRings.last??.opacity == 1)
        e.swipeVertical(by: 1.2)
        #expect(abs(p.previewRings.last??.opacity ?? -1) < 0.001)
    }

    @Test(arguments: [0.04, 0.08, 0.1, -0.04, -0.1])
    func verticalSwipesPreviewBothWorkspacesAndRespectTheThreshold(travel: Double) {
        let (e, w, p) = make()
        e.switchWorkspace(by: travel > 0 ? 1 : -1)
        w.focusedWindow = "next"; e.windowAdded("next")
        e.switchWorkspace(by: travel > 0 ? -1 : 1)
        let original = e.workspaces.active
        let direction = travel > 0 ? 1 : -1
        e.beginVerticalSwipe()
        e.swipeVertical(by: travel)
        let offset = -travel * e.swipeScale * screen.height
        #expect(p.previews.last?["a"]?.y == offset)
        #expect(p.previews.last?["next"]?.y == Double(direction) * screen.height + offset)
        e.endVerticalSwipe(velocity: 0)
        #expect(e.workspaces.active == original + (abs(travel) > 0.08 ? direction : 0))
        #expect(e.strip.focusedWindow == (abs(travel) > 0.08 ? "next" : "a"))
        #expect(p.endedPreviews == 1)
        #expect(p.begun.last?.moves["a"]?.from.y == offset)

        // The empty end workspace has no neighbour beyond it.
        e.switchWorkspace(by: direction)
        if abs(travel) <= 0.08 { e.switchWorkspace(by: direction) }
        let end = e.workspaces.active
        e.beginVerticalSwipe()
        e.swipeVertical(by: Double(direction) * 0.2)
        #expect(p.previews.last?.isEmpty == true)
        e.endVerticalSwipe(velocity: 0)
        #expect(e.workspaces.active == end)
    }
}

@MainActor
@Suite struct DefaultWidthTests {
    @Test func newWindowsTakeAThirdOfTheScreen() {
        let f = FakeWindows()
        var s = StripSettings(); s.gap = 0
        let e = StripEngine(windows: f, viewport: screen, settings: s)
        f.focusedWindow = "a"; e.windowAdded("a")
        #expect(abs((f.frames["a"]?.width ?? 0) - 333) < 0.01)
    }
}

@Suite struct OpenOnWorkspaceTests {
    private func start(_ windows: [String]) -> Workspaces {
        var ws = Workspaces()
        for w in windows { ws.current.insert(w, width: 0.5, columnID: "c-\(w)", focus: true) }
        ws.normalize()
        return ws
    }

    @Test func aWindowLandsOnTheNumberedWorkspaceWithoutSwitching() {
        var ws = start(["a"])
        ws.add("b", toWorkspace: 2, width: 0.5, columnID: "c-b", floating: false)
        #expect(ws.active == 1)
        #expect(ws.workspace(of: "a") == 1)
        #expect(ws.workspace(of: "b") == 2)
        #expect(ws.strips.map(\.isEmpty) == [true, false, false, true])
    }

    @Test func aNumberPastTheLastWorkspaceOpensANewOneBelow() {
        var ws = start(["a"])
        ws.add("b", toWorkspace: 9, width: 0.5, columnID: "c-b", floating: false)
        #expect(ws.workspace(of: "b") == 2)
    }

    @Test func theFirstWorkspaceOfAnEmptyDisplayIsTheOnlyOne() {
        var ws = Workspaces()
        ws.add("a", toWorkspace: 1, width: 0.5, columnID: "c-a", floating: true)
        #expect(ws.workspace(of: "a") == 1)
        #expect(ws.strips[1].floating == ["a"])
    }

    @Test func addingDoesNotMoveTheFocusOfAWorkspaceThatHasWindows() {
        var ws = start(["a"])
        ws.switchTo(2)
        ws.add("b", toWorkspace: 1, width: 0.5, columnID: "c-b", floating: false)
        #expect(ws.strips[1].focusedWindow == "a")
    }
}
