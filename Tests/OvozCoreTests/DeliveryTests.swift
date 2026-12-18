import Testing
@testable import OvozCore

private typealias Delivery = LiveDelivery<Int>

@Test func typesWhileTheFieldKeepsTheFocus() {
    var d = Delivery(focus: .text(1))
    #expect(d.update(to: "Salom", focus: .text(1)) == .type(TextEdit(from: "", to: "Salom")))
    #expect(d.finish(with: "Salom dunyo", focus: .text(1)) == .type(TextEdit(from: "Salom", to: "Salom dunyo ")))
}

@Test(arguments: [Focus<Int>.notText, .unknown, .noAnswer])
func sendsNoKeysWithoutATextField(start: Focus<Int>) {
    var d = Delivery(focus: start)
    #expect(d.update(to: "Salom", focus: .text(1)) == .preview)
    var other = d
    #expect(d.finish(with: "Salom", focus: .notText) == .copy)
    #expect(other.finish(with: "Salom", focus: .text(1)) == .paste)
}

@Test(arguments: [Focus<Int>.notText, .unknown, .text(2)])
func stopsTypingForGoodWhenTheFocusMoves(moved: Focus<Int>) {
    var d = Delivery(focus: .text(1))
    _ = d.update(to: "Salom", focus: .text(1))
    #expect(d.update(to: "Salom dunyo", focus: moved) == .preview)
    #expect(d.update(to: "Salom dunyo", focus: .text(1)) == .preview)
    #expect(d.finish(with: "Salom dunyo", focus: .text(1)) == .copy)
}

@Test func focusLostAtTheVeryEndCopies() {
    var d = Delivery(focus: .text(1))
    _ = d.update(to: "Salom", focus: .text(1))
    #expect(d.finish(with: "Salom dunyo", focus: .notText) == .copy)
}

@Test func slowAnswerSkipsOneUpdateOnly() {
    var d = Delivery(focus: .text(1))
    #expect(d.update(to: "Salom", focus: .noAnswer) == .nothing)
    #expect(d.update(to: "Salom", focus: .text(1)) == .type(TextEdit(from: "", to: "Salom")))
}

@Test func detachCopiesAndStopDrops() {
    var detached = Delivery(focus: .text(1))
    detached.detach()
    #expect(detached.finish(with: "Salom", focus: .text(1)) == .copy)
    var stopped = Delivery(focus: .text(1))
    stopped.stop()
    #expect(stopped.update(to: "Salom", focus: .text(1)) == .nothing)
    #expect(stopped.finish(with: "Salom", focus: .text(1)) == .nothing)
}

@Test func rolesAreSorted() {
    #expect(FocusRole.isText("AXTextArea") == true)
    #expect(FocusRole.isText("AXButton") == false)
    #expect(FocusRole.isText("AXWebArea") == nil)
}
