import Foundation
import WindowCore
import Testing
@testable import StripEngine
import StripModel

private typealias Chord = MetaKeyBindings.Chord
private func key(_ name: String, shift: Bool = false, alt: Bool = false, control: Bool = false) -> Chord {
    Chord(keyCode: KeyNames.codes[name]!, shift: shift, option: alt, control: control)
}

@Suite struct TypedChordTests {
    @Test func acceptsAliasesAndSpaces() throws {
        #expect(try StripConfig.chord(typed: " Shift + ALT + H ", meta: .rightCommand) == key("h", shift: true, alt: true))
        #expect(try StripConfig.chord(typed: "opt+h", meta: .rightCommand) == key("h", alt: true))
        #expect(try StripConfig.chord(typed: "Cmd + X", meta: .controlOption) == key("x", alt: true))
        #expect(try StripConfig.chord(typed: "esc", meta: .rightCommand) == key("esc"))
        #expect(StripConfig.parse("bind move-left = shift + opt + h").config.bindings["move-left"] == key("h", shift: true, alt: true))
    }

    @Test func reportsParserMessages() {
        let cases: [(String, MetaModifier, String)] = [
            ("", .rightCommand, "missing key in ''"),
            ("banana", .rightCommand, "unknown key 'banana'"),
            ("alt+option+h", .rightCommand, "option is given twice"),
            ("cmd+h", .rightCommand, "command is not available with meta = right-command; use option"),
            ("opt+h", .controlOption, "option is already part of control-option; use command for the extra modifier")
        ]
        for (text, meta, message) in cases {
            do {
                _ = try StripConfig.chord(typed: text, meta: meta)
                Issue.record("Accepted invalid binding '\(text)'")
            } catch {
                #expect(error.localizedDescription == message)
            }
        }
    }

    @Test func descriptionRoundTrips() throws {
        for meta in [MetaModifier.rightCommand, .controlOption] {
            let chord = key("left", shift: true, alt: true, control: meta == .rightCommand)
            let text = StripConfig.describe(chord, meta: meta)
            #expect(try StripConfig.chord(typed: text, meta: meta) == chord)
        }
    }
}

@Suite struct ControlModifierTests {
    @Test func controlIsAnExtraModifierWithRightCommand() {
        let r = StripConfig.parse("bind move-left = control+n\nbind move-right = ctrl+shift+i")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["move-left"] == key("n", control: true))
        #expect(r.config.bindings["move-right"] == key("i", shift: true, control: true))
        #expect(StripConfig.describe(key("n", control: true), meta: .rightCommand) == "control+n")
    }

    @Test func backslashAndBacktickAreKeys() {
        let r = StripConfig.parse("meta = control-option\nbind width-half = shift+command+\\\nbind center = grave")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["width-half"] == key("backslash", shift: true, alt: true))
        #expect(r.config.bindings["center"] == key("`"))
    }

    @Test func controlSurvivesTheShortcutRoundTrip() {
        let chord = key("n", control: true)
        let s = Shortcut(keyCode: chord.keyCode, modifiers: 0x1800 | MetaKeyBindings.extraControl)
        let b = MetaKeyBindings([("move-left", s.keyCode, s.modifiers)])
        #expect(b.action(keyCode: chord.keyCode, shift: false, option: false, control: true) == "move-left")
        #expect(b.action(keyCode: chord.keyCode, shift: false, option: false) == nil)
    }

    @Test func controlIsRefusedWithControlOption() {
        let r = StripConfig.parse("meta = control-option\nbind move-left = control+n")
        #expect(r.issues.count == 1)
        #expect(r.config.bindings["move-left"] == key("h", shift: true))
    }
}

@Suite struct ConfigParsingTests {
    @Test func focusBorderColorParsesHex() {
        #expect(StripConfig().focusBorderColor == RGBA(r: 22 / 255.0, g: 1, b: 250 / 255.0))
        #expect(StripConfig.parse("focus-border-color = ff0000").config.focusBorderColor == RGBA(r: 1, g: 0, b: 0))
        #expect(StripConfig.parse("focus-border-color = 00ff0080").config.focusBorderColor == RGBA(r: 0, g: 1, b: 0, a: 128 / 255.0))
        let bad = StripConfig.parse("focus-border-color = cyan")
        #expect(bad.issues.map(\.message) == ["focus-border-color must be hex rrggbb or rrggbbaa, not 'cyan'"])
        #expect(bad.config.focusBorderColor == StripConfig().focusBorderColor)
        #expect(StripConfig.defaultLines.contains("focus-border-color = 16fffa # hex rrggbb or rrggbbaa, no #"))
    }

    @Test func pinchFingersDefaultsToFiveAndParses() {
        #expect(StripConfig().pinchFingers == 5)
        let four = StripConfig.parse("pinch-fingers = 4")
        #expect(four.issues.isEmpty)
        #expect(four.config.pinchFingers == 4)
        #expect(StripConfig.parse("pinch-fingers = 5").config.pinchFingers == 5)
        let bad = StripConfig.parse("pinch-fingers = 3")
        #expect(bad.issues.map(\.message) == ["pinch-fingers must be 4 or 5, not '3'"])
        #expect(bad.config.pinchFingers == 5)
        #expect(StripConfig.defaultLines.contains("pinch-fingers = 5 # 4 or 5, thumb included"))
    }

    @Test func pinchOverviewDefaultsOnAndParses() {
        #expect(StripConfig().pinchOverview)
        let off = StripConfig.parse("pinch-overview = off")
        #expect(off.issues.isEmpty)
        #expect(!off.config.pinchOverview)
        #expect(StripConfig.parse("pinch-overview = on").config.pinchOverview)
        #expect(StripConfig.parse("pinch-overview = maybe").issues.count == 1)
        #expect(StripConfig.defaultLines.contains { $0.hasPrefix("pinch-overview = on #") })
    }

    @Test func validLinesOverrideOnlyWhatTheyName() {
        let r = StripConfig.parse("""
        gap = 12
        default-width = 0.6
        width-presets = 0.25, 0.5 ,0.75
        focus-border = off
        bind focus-left = n
        """)
        #expect(r.issues.isEmpty)
        #expect(r.config.gap == 12)
        #expect(r.config.defaultWidth == 0.6)
        #expect(r.config.widthPresets == [0.25, 0.5, 0.75])
        #expect(r.config.focusBorder == false)
        #expect(r.config.bindings["focus-left"] == key("n"))
        #expect(r.config.bindings["focus-right"] == key("l"))
    }

    @Test func oldRestoreLayoutSettingsAreValidatedAndIgnored() {
        for value in ["on", "off"] {
            let parsed = StripConfig.parse("restore-layout = \(value)")
            #expect(parsed.issues.isEmpty)
            #expect(parsed.config == StripConfig())
        }
        let bad = StripConfig.parse("restore-layout = sometimes")
        #expect(bad.issues.map(\.message) == ["restore-layout must be on or off, not 'sometimes'"])
        #expect(bad.config == StripConfig())
        #expect(!StripConfig.defaultLines.contains { $0.hasPrefix("restore-layout") })
        #expect(!StripConfig.template.contains("restore-layout"))
        #expect(!(StripConfig.addingMissingDefaults(to: "gap = 12") ?? "").contains("restore-layout"))
    }

    @Test func oldPeekCoverSettingsAreValidatedAndIgnored() {
        #expect(StripConfig().applied(to: StripSettings()).peekCovers)
        for value in ["on", "off"] {
            let parsed = StripConfig.parse("peek-cover = \(value)")
            #expect(parsed.issues.isEmpty)
            #expect(parsed.config == StripConfig())
            #expect(parsed.config.applied(to: StripSettings()).peekCovers)
        }
        let bad = StripConfig.parse("peek-cover = maybe")
        #expect(bad.issues.map(\.message) == ["peek-cover must be on or off, not 'maybe'"])
        #expect(bad.config == StripConfig())
        #expect(!StripConfig.defaultLines.contains { $0.hasPrefix("peek-cover") })
        #expect(!StripConfig.template.contains("peek-cover"))
        #expect(!(StripConfig.addingMissingDefaults(to: "gap = 12") ?? "").contains("peek-cover"))
    }

    @Test @MainActor func appliedConfigEnablesCoversForNewDisplayEngines() {
        #expect(!StripSettings().peekCovers)
        var configured: [Bool] = []
        let displays = StripDisplays(windows: FakeWindows(), configure: { engine, _ in
            configured.append(engine.settings.peekCovers)
        }, discard: { _ in })
        displays.settings = StripConfig.parse("peek-cover = off").config.applied(to: displays.settings)
        let frame = Rect(x: 0, y: 0, width: 1200, height: 800)
        let first = TiledDisplay(id: "A", frame: frame, visible: frame)
        displays.update([first])
        #expect(configured == [true])
        let next = Rect(x: 1200, y: 0, width: 1200, height: 800)
        displays.update([first, TiledDisplay(id: "B", frame: next, visible: next)])
        #expect(configured == [true, true])
        #expect(displays.engines.values.allSatisfy { $0.settings.peekCovers })
    }

    @Test func centerFocusDefaultsOffAndParses() {
        #expect(StripConfig().applied(to: StripSettings()).scrollMode == .fit)
        #expect(StripConfig.parse("center-focus = on").config.applied(to: StripSettings()).scrollMode == .center)
        #expect(StripConfig.parse("center-focus = maybe").issues.count == 1)
    }

    @Test func overviewOnCommandTabDefaultsOffAndParses() {
        #expect(!StripConfig().overviewOnCommandTab)
        #expect(StripConfig.parse("overview-as-mission-control = on").config.overviewOnCommandTab)
        #expect(StripConfig.parse("overview-as-mission-control = maybe").issues.count == 1)
    }

    @Test func overviewSwitchOnReleaseDefaultsOnAndParses() {
        #expect(StripConfig().overviewSwitchOnRelease)
        #expect(StripConfig.parse("overview-switch-on-release = on").config.overviewSwitchOnRelease)
        #expect(!StripConfig.parse("overview-switch-on-release = off").config.overviewSwitchOnRelease)
        #expect(StripConfig.parse("overview-switch-on-release = maybe").issues.count == 1)
    }

    @Test func overviewMovesPointerDefaultsOffAndParses() {
        #expect(!StripConfig().overviewMovesPointer)
        #expect(StripConfig.parse("overview-moves-pointer = on").config.overviewMovesPointer)
        #expect(!StripConfig.parse("overview-moves-pointer = off").config.overviewMovesPointer)
        #expect(StripConfig.parse("overview-moves-pointer = maybe").issues.count == 1)
    }

    @Test func overviewOnControlUpDefaultsOffAndParses() {
        #expect(!StripConfig().overviewOnControlUp)
        #expect(StripConfig.parse("overview-on-control-up = on").config.overviewOnControlUp)
        #expect(!StripConfig.parse("overview-on-control-up = off").config.overviewOnControlUp)
        #expect(StripConfig.parse("overview-on-control-up = maybe").issues.count == 1)
    }

    @Test func overviewOnControlDownDefaultsOffAndParses() {
        #expect(!StripConfig().overviewOnControlDown)
        #expect(StripConfig.parse("overview-on-control-down = on").config.overviewOnControlDown)
        #expect(!StripConfig.parse("overview-on-control-down = off").config.overviewOnControlDown)
        #expect(StripConfig.parse("overview-on-control-down = maybe").issues.count == 1)
    }

    @Test func overviewFloatingDefaultsToVerticalAndParses() {
        #expect(StripConfig().overviewFloating == .vertical)
        #expect(StripConfig.parse("overview-floating = horizontal").config.overviewFloating == .horizontal)
        #expect(StripConfig.parse("overview-floating = off").config.overviewFloating == .off)
        #expect(StripConfig.parse("overview-floating = top").issues.count == 1)
    }

    @Test func oldWidthLearningSettingsStillLoad() {
        #expect(StripConfig.parse("learn-minimum-widths = off\nlearn-maximum-widths = on").issues.isEmpty)
    }

    @Test func commentsAndBlankLinesAreIgnored() {
        let r = StripConfig.parse("# a comment\n\n   \n  gap = 3   # trailing\r\n\t# indented\n")
        #expect(r.issues.isEmpty)
        #expect(r.config.gap == 3)
    }

    @Test func anUnknownActionIsReportedAndSkipped() {
        let r = StripConfig.parse("gap = 4\nbind focus-sideways = n\nunbind nothing")
        #expect(r.issues.map(\.line) == [2, 3])
        #expect(r.issues[0].message.contains("unknown action 'focus-sideways'"))
        #expect(r.config.gap == 4)
        #expect(r.config.bindings == StripActions.defaultBindings)
    }

    @Test func anUnknownKeyOrSettingIsReported() {
        let r = StripConfig.parse("bind focus-left = banana\nbind focus-up = shift+\nspeed = 3\nbind focus-down")
        #expect(r.issues.count == 4)
        #expect(r.issues[0].message.contains("unknown key 'banana'"))
        #expect(r.issues[2].message.contains("unknown setting 'speed'"))
        #expect(r.config.bindings["focus-left"] == key("h"))
    }

    @Test func badValuesKeepTheDefault() {
        let r = StripConfig.parse("gap = wide\ndefault-width = 3\nwidth-presets = 0.5, x\nfocus-border = maybe\nmeta = hyper")
        #expect(r.issues.map(\.line) == [1, 2, 3, 4, 5])
        #expect(r.config == StripConfig())
    }

    @Test func unbindRemovesADefault() {
        let r = StripConfig.parse("unbind focus-left-arrow")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["focus-left-arrow"] == nil)
        #expect(r.config.bindings["focus-left"] == key("h"))
    }

    @Test func aClashKeepsTheLaterLineAndIsReported() {
        let r = StripConfig.parse("bind focus-left = x\nbind focus-right = x")
        #expect(r.issues.count == 1)
        #expect(r.issues[0].line == 2)
        #expect(r.config.bindings["focus-right"] == key("x"))
        #expect(r.config.bindings["focus-left"] == nil)
    }

    @Test func takingADefaultKeyUnbindsItsOwnerQuietly() {
        let r = StripConfig.parse("bind float = h")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["float"] == key("h"))
        #expect(r.config.bindings["focus-left"] == nil)
    }

    @Test func aSwapIsNotAClash() {
        let r = StripConfig.parse("bind focus-left = l\nbind focus-right = h")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["focus-left"] == key("l"))
        #expect(r.config.bindings["focus-right"] == key("h"))
    }

    @Test func modifiersFollowTheMetaKey() {
        let right = StripConfig.parse("bind float = shift+option+f")
        #expect(right.issues.isEmpty)
        #expect(right.config.bindings["float"] == key("f", shift: true, alt: true))
        let bad = StripConfig.parse("bind float = command+f\nbind center = fn+c\nbind wider = shift+shift+equal")
        #expect(bad.issues.map(\.line) == [1, 2, 3])
        #expect(bad.config.bindings["float"] == key("t"))

        let ctrlOpt = StripConfig.parse("meta = control-option\nbind float = shift+command+f\nbind center = option+c")
        #expect(ctrlOpt.config.meta == .controlOption)
        #expect(ctrlOpt.config.bindings["float"] == key("f", shift: true, alt: true))
        #expect(ctrlOpt.issues.map(\.line) == [3])
    }

    @Test func theMetaLineAppliesEvenWhenItComesLast() {
        let r = StripConfig.parse("bind float = command+f\nmeta = control-option")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["float"] == key("f", alt: true))
    }

    @Test func punctuationHasSymbolAndNamedForms() {
        let r = StripConfig.parse("bind wider = =\nbind narrower = minus\nbind stack-left = [\nbind stack-right = rightbracket")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["wider"] == key("equal"))
        #expect(r.config.bindings["narrower"] == key("-"))
        #expect(r.config.bindings["stack-left"] == key("leftbracket"))
    }

    @Test func layoutValuesCarryIntoStripSettings() {
        var c = StripConfig(); c.gap = 20; c.defaultWidth = 0.4
        var base = StripSettings(); base.nudge = 0.25
        let s = c.applied(to: base)
        #expect(s.gap == 20 && s.defaultWidth == 0.4 && s.nudge == 0.25)
    }
}

@Suite struct ConfigDefaultsTests {
    @Test func everyDefaultKeyIsUnique() {
        let chords = StripActions.all.map(\.chord)
        #expect(Set(chords).count == chords.count)
        #expect(!chords.contains { $0.keyCode < 0 })
    }

    @Test func defaultsAreVimStyleWithArrowsToo() {
        let b = StripConfig().bindings
        #expect(b["focus-left"] == key("h") && b["focus-down"] == key("j"))
        #expect(b["focus-up"] == key("k") && b["focus-right"] == key("l"))
        #expect(b["focus-left-arrow"] == key("left") && b["focus-up-arrow"] == key("up"))
        #expect(b["move-left"] == key("h", shift: true) && b["move-right-arrow"] == key("right", shift: true))
    }

    @Test func theTemplateParsesBackToExactlyTheDefaults() {
        let all = StripConfig.parse(StripConfig.defaultLines.joined(separator: "\n"))
        #expect(all.issues.isEmpty)
        #expect(all.config == StripConfig())
        #expect(StripConfig.parse(StripConfig.template) == StripConfig.Parsed(config: StripConfig(), issues: []))
    }

    @Test func settingsWithChoicesBeyondOnOffSayThemInTheirDefaultLine() {
        let settings = StripConfig.defaultLines.filter { !$0.hasPrefix("bind ") }
        for line in settings where !line.hasSuffix("= on") && !line.hasSuffix("= off") {
            #expect(line.contains(" # "), "\(line)")
        }
        #expect(settings.contains { $0.hasPrefix("overview-floating = vertical # vertical, horizontal or off") })
    }

    @Test func theTemplateListsEveryDefaultLine() {
        for line in StripConfig.defaultLines { #expect(StripConfig.template.contains("# \(line)\n")) }
    }

    @Test func missingDefaultsAreAddedCommentedAndOnlyOnce() {
        #expect(StripConfig.addingMissingDefaults(to: StripConfig.template) == nil)
        let old = StripConfig.template.replacingOccurrences(of: "# bind width-cycle-back = e\n", with: "")
            .replacingOccurrences(of: "# gap = 8\n", with: "gap   = 12 # wider\n")
            .replacingOccurrences(of: "# bind center = c\n", with: "unbind  center\n")
        let updated = StripConfig.addingMissingDefaults(to: old)
        #expect(updated == old + "\n# Added by tinywm: defaults this file did not list yet.\n# bind width-cycle-back = e\n")
        #expect(updated.map(StripConfig.addingMissingDefaults) == .some(nil))
        #expect(StripConfig.parse(updated ?? "").config == StripConfig.parse(old).config)
    }
}

/// A copy of the maintainer's own config, kept to prove it stays valid.
@Suite struct PersonalConfigTests {
    static let fixture = """
    # tinywm personal config: the keys I used before the vim-style defaults.
    # Focus left/right on N/I, workspaces on H/L, displays on O/U. Arrows stay as shipped.
    bind focus-left = n
    bind focus-right = i
    bind move-left = shift+n
    bind move-right = shift+i
    bind workspace-down = h
    bind workspace-up = l
    bind workspace-move-down = shift+h
    bind workspace-move-up = shift+l
    bind display-next = o
    bind display-previous = u
    bind display-move-next = shift+o
    bind display-move-previous = shift+u
    bind display-up = j
    bind display-down = k
    bind display-move-up = shift+j
    bind display-move-down = shift+k
    focus-crosses-displays = on
    """

    @Test func parsesToTheEarlierSetup() {
        let r = StripConfig.parse(Self.fixture)
        #expect(r.issues.isEmpty)
        let b = r.config.bindings
        let expected: [String: Chord] = [
            "focus-left": key("n"), "focus-right": key("i"),
            "focus-left-arrow": key("left"), "focus-right-arrow": key("right"),
            "focus-down-arrow": key("down"), "focus-up-arrow": key("up"),
            "move-left": key("n", shift: true), "move-right": key("i", shift: true),
            "move-left-arrow": key("left", shift: true), "move-right-arrow": key("right", shift: true),
            "move-down-arrow": key("down", shift: true), "move-up-arrow": key("up", shift: true),
            "workspace-down": key("h"), "workspace-up": key("l"),
            "workspace-move-down": key("h", shift: true), "workspace-move-up": key("l", shift: true),
            "workspace-down-arrow": key("down", alt: true), "workspace-up-arrow": key("up", alt: true),
            "workspace-move-down-arrow": key("down", shift: true, alt: true),
            "workspace-move-up-arrow": key("up", shift: true, alt: true),
            "workspace-down-page": key("pagedown"), "workspace-up-page": key("pageup"),
            "workspace-move-down-page": key("pagedown", shift: true), "workspace-move-up-page": key("pageup", shift: true),
            "width-cycle": key("r"), "width-cycle-back": key("e"), "width-full": key("f"), "width-half": key("t", shift: true), "center": key("c"),
            "wider": key("="), "narrower": key("-"),
            "stack-right": key("]"), "stack-left": key("["), "pop-out": key("]", shift: true),
            "float": key("t"), "float-focus": key("v"),
            "display-next": key("o"), "display-previous": key("u"),
            "display-move-next": key("o", shift: true), "display-move-previous": key("u", shift: true),
            "display-up": key("j"), "display-down": key("k"),
            "display-move-up": key("j", shift: true), "display-move-down": key("k", shift: true),
            "display-left": key("a"), "display-right": key("d"),
            "display-move-left": key("a", shift: true), "display-move-right": key("d", shift: true),
            "overview": key("esc"), "close-window": key("q"),
        ].merging((1...9).map { ("focus-column-\($0)", key("\($0)")) }) { a, _ in a }
        #expect(b == expected)
        #expect(r.config.meta == .rightCommand)
        #expect(r.config.focusCrossesDisplays)
    }
}

@Suite struct OverviewKeysTests {
    @Test func plainLettersTypeAndTheArrowsMove() {
        let keys = OverviewKeys(bindings: StripConfig().bindings)
        let code = { KeyNames.codes[$0]! }
        // The focus letters type into the search bar.
        for letter in ["h", "j", "k", "l"] { #expect(keys.command(keyCode: code(letter), shift: false) == nil) }
        #expect(keys.command(keyCode: code("left"), shift: false) == .left)
        #expect(keys.command(keyCode: code("tab"), shift: false) == .next)
        #expect(keys.command(keyCode: code("tab"), shift: true) == .previous)
        #expect(keys.command(keyCode: code("return"), shift: false) == .confirm)
        #expect(keys.command(keyCode: code("esc"), shift: false) == .cancel)
        #expect(keys.command(keyCode: code("h"), shift: true) == nil)
        #expect(keys.command(keyCode: code("q"), shift: false) == nil)
    }

    @Test func reboundKeysMoveTheSelectionUnlessTheyType() {
        let r = StripConfig.parse("bind focus-left = pageup\nbind focus-right = i\nunbind focus-up-arrow")
        let keys = OverviewKeys(bindings: r.config.bindings)
        #expect(keys.command(keyCode: KeyNames.codes["pageup"]!, shift: false) == .left)
        #expect(keys.command(keyCode: KeyNames.codes["i"]!, shift: false) == nil)
        // Arrows work in the overview even when unbound.
        #expect(keys.command(keyCode: KeyNames.codes["up"]!, shift: false) == .up)
    }

    @Test func metaActionsRouteToTheOverview() {
        #expect(OverviewKeys.command(forAction: "focus-left") == .left)
        #expect(OverviewKeys.command(forAction: "focus-down-arrow") == .down)
        #expect(OverviewKeys.command(forAction: "overview") == .confirm)
        #expect(OverviewKeys().command(forAction: "width-cycle") == .rename)
        let ctrlOpt = OverviewKeys(meta: .controlOption)
        #expect(ctrlOpt.isRename(keyCode: 15, flags: 0x40000 | 0x80000))
        #expect(!ctrlOpt.isRename(keyCode: 15, flags: 0x40000 | 0x80000 | 0x20000))
        #expect(!ctrlOpt.isRename(keyCode: 15, flags: 0))
        #expect(OverviewKeys(meta: .rightCommand).isRename(keyCode: 15, flags: 0x100000 | 0x10))
        #expect(OverviewKeys.command(forAction: "move-left") == nil)
        #expect(OverviewKeys.command(forAction: "close-window") == nil)
    }

    @Test func renameHasItsOwnBinding() {
        let r = StripConfig.parse("bind overview-rename = shift+n\nbind width-cycle = x")
        #expect(r.issues.isEmpty)
        #expect(r.config.bindings["width-cycle"]?.keyCode == KeyNames.codes["x"])
        let keys = OverviewKeys(bindings: r.config.bindings, rename: r.config.overviewRename)
        #expect(keys.command(forAction: "width-cycle") == nil)
        #expect(keys.isRename(keyCode: KeyNames.codes["n"]!, flags: 0x100000 | 0x10 | 0x20000))
        #expect(!keys.isRename(keyCode: KeyNames.codes["n"]!, flags: 0x100000 | 0x10))
        #expect(!keys.isRename(keyCode: 15, flags: 0x100000 | 0x10))
        // A global action on the rename chord renames in the overview.
        let shared = StripConfig.parse("bind overview-rename = q")
        #expect(OverviewKeys(bindings: shared.config.bindings, rename: shared.config.overviewRename).command(forAction: "close-window") == .rename)
        let off = StripConfig.parse("unbind overview-rename").config
        #expect(off.overviewRename == nil)
        #expect(!OverviewKeys(rename: off.overviewRename).isRename(keyCode: 15, flags: 0x100000 | 0x10))
    }

    @Test func appScopeIntersectsSearchAndSurvivesClearingIt() {
        let titles = ["a": "Editor — Alpha", "b": "Editor — Beta", "other": "Browser — Alpha"]
        let scope: Set<String> = ["a", "b"]
        #expect(OverviewKeys.matching(titles, query: "", scope: scope) == scope)
        #expect(OverviewKeys.matching(titles, query: "alpha", scope: scope) == ["a"])
        #expect(OverviewKeys.matching(titles, query: "browser", scope: scope) == [])
        #expect(OverviewKeys.matching(titles, query: "", scope: scope) == scope)
        #expect(OverviewKeys.matching(titles, query: "", scope: []) == [])
        #expect(OverviewKeys.matching(titles, query: "alpha", scope: []) == [])
        #expect(OverviewKeys.matching(titles, query: "", scope: nil) == nil)
        #expect(OverviewKeys.matching(titles, query: "alpha", scope: nil) == ["a", "other"])
    }

    @Test func searchMatchesEveryWordIgnoringCaseAndAccents() {
        #expect(OverviewKeys.matches("Safari — Apple", query: ""))
        #expect(OverviewKeys.matches("Safari — Apple", query: "saf"))
        #expect(OverviewKeys.matches("Safari — Apple", query: "apple saf"))
        #expect(OverviewKeys.matches("Notes — Café", query: "cafe"))
        #expect(!OverviewKeys.matches("Safari — Apple", query: "saf chrome"))
    }
}

@Suite struct ConfigReadTests {
    struct Unreadable: Error {}

    @Test func aMissingFileMeansTheDefaults() {
        var previous = StripConfig.parse("gap 30")
        previous.issues = []
        #expect(StripConfig.read(nil, previous: previous) == StripConfig.parse(""))
    }

    @Test func aFileThatCannotBeReadKeepsTheLastGoodConfigAndSaysSo() {
        let previous = StripConfig.parse("gap 30")
        let read = StripConfig.read(.failure(Unreadable()), previous: previous)
        #expect(read.config == previous.config)
        #expect(read.issues.count == 1)
        #expect(read.issues.first?.description.hasPrefix("The config file could not be read") == true)
    }

    @Test func aFileThatIsNotUTF8KeepsTheLastGoodConfig() {
        let previous = StripConfig.parse("gap 30")
        let read = StripConfig.read(.success(Data([0xFF, 0xFE, 0x00, 0xD8])), previous: previous)
        #expect(read.config == previous.config)
        #expect(read.issues.first?.description.contains("UTF-8") == true)
    }

    @Test func aReadableFileIsParsed() {
        #expect(StripConfig.read(.success(Data("gap 30".utf8)), previous: StripConfig.parse("")) == StripConfig.parse("gap 30"))
    }
}
