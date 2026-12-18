import Testing
@testable import OvozCore

@Test func convertsUzbekLetters() {
    #expect(commonUzbekLatin("Şu yerda çang'ı, öz oğli") == "Shu yerda chang'ı, o'z og'li")
    #expect(commonUzbekLatin("ŞAHAR AQŞ maʼno") == "SHAHAR AQSh ma'no")
}

@Test func holdRecordsUntilRelease() {
    var k = HotkeyLogic()
    #expect(k.press(at: 0) == .start)
    #expect(k.release(at: 2) == .stop)
    #expect(k.press(at: 3) == .start)
}

@Test func singleTapDoesNothing() {
    var k = HotkeyLogic()
    #expect(k.press(at: 0) == .start)
    #expect(k.release(at: 0.1) == .cancel)
    // Too late for a double tap: a new single one.
    #expect(k.press(at: 1) == .start)
    #expect(k.release(at: 1.1) == .cancel)
    // A key between the taps: not a double tap.
    #expect(k.otherInput(isEscape: false) == .none)
    #expect(k.press(at: 1.3) == .start)
    #expect(k.release(at: 1.4) == .cancel)
}

@Test func doubleTapLatchesUntilNextPress() {
    var k = HotkeyLogic()
    _ = k.press(at: 0)
    _ = k.release(at: 0.1)
    #expect(k.press(at: 0.3) == .start)
    #expect(k.release(at: 0.4) == .none)
    #expect(k.otherInput(isEscape: false) == .none)
    #expect(k.press(at: 5) == .stop)
    #expect(k.release(at: 5.1) == .none)
    #expect(k.press(at: 6) == .start)
}

@Test func shortcutsAndEscapeCancel() {
    var k = HotkeyLogic()
    _ = k.press(at: 0)
    #expect(k.otherInput(isEscape: false) == .cancel)
    #expect(k.release(at: 1) == .none)
    _ = k.press(at: 2)
    _ = k.release(at: 2.1)
    _ = k.press(at: 2.3)
    _ = k.release(at: 2.4)
    #expect(k.otherInput(isEscape: true) == .cancel)
    #expect(k.otherInput(isEscape: true) == .none)
}

/// Applying the edits one after another, as the app does with Backspace, gives each text in turn.
@Test func editsTurnOneTextIntoTheNext() {
    var screen = ""
    for text in ["Men", "Men bugun", "Men bugun ishga", "Men bu kun", "", "O'zbek"] {
        let edit = TextEdit(from: screen, to: text)
        screen = String(screen.dropLast(edit.deleteCount)) + edit.insert
        #expect(screen == text)
    }
    #expect(TextEdit(from: "bugun ish", to: "bugun ishga").deleteCount == 0)
}

@Test func farCorrectionsWaitForASecondOpinion() {
    var live = LiveText()
    let first = "Men bugun ishga bormayman"
    _ = live.update(to: first)
    #expect(live.update(to: "Sen bugun ishga bormayman") == nil)
    #expect(live.update(to: first + " dedi")?.deleteCount == 0) // changed back: nothing was retyped
    #expect(live.update(to: "Sen bugun ishga") == nil)
    #expect(live.update(to: "Sen bugun ishga bor") != nil)
    #expect(live.shown == "Sen bugun ishga bor")
    _ = live.update(to: "Yakuniy matn", isFinal: true)
    #expect(live.shown == "Yakuniy matn")
}

@Test func newAlphabetKeepsItsLetters() throws {
    let old = try #require(Language.all.first { $0.id == "uz-Latn" })
    let new = try #require(Language.all.first { $0.id == "uz-Latn-new" })
    #expect(old.written("Özbekça söz") == "O'zbekcha so'z")
    #expect(new.written("Özbekça söz") == "Özbekça söz")
}
