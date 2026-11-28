import SwiftUI
import Testing
@testable import AIUXElements
#if canImport(AppKit)
import AppKit
#endif

@Suite struct AIEInputTests {
    @Test func hardwareReturnSubmits() {
        #expect(AIEReturnKey.action(isHardwareKeyboard: true) == .submit)
    }

    @Test func modifiedHardwareReturnInsertsNewline() {
        #expect(AIEReturnKey.action(isHardwareKeyboard: true, shift: true) == .newline)
        #expect(AIEReturnKey.action(isHardwareKeyboard: true, option: true) == .newline)
    }

    @Test func softwareReturnInsertsNewline() {
        #expect(AIEReturnKey.action(isHardwareKeyboard: false) == .newline)
        #expect(AIEReturnKey.action(isHardwareKeyboard: false, shift: true) == .newline)
    }

    @Test(arguments: [true, false], [true, false])
    func compositionNeverSubmits(hardware: Bool, shift: Bool) {
        let action = AIEReturnKey.action(isHardwareKeyboard: hardware, shift: shift, hasMarkedText: true)
        #expect(action == .inputMethod)
    }

    @Test func textAreaGrowsFromOneLineToTheLimit() {
        func height(_ content: CGFloat, maxLines: Int = 6) -> CGFloat {
            AIEInputMetrics.height(content: content, lineHeight: 20, maxLines: maxLines, inset: 12)
        }
        #expect(height(0) == 44)
        #expect(height(84) == 84)
        #expect(height(500) == 144)
        #expect(height(500, maxLines: 0) == 44)
    }

    @Test func layoutWidthIsAlwaysUsable() {
        #expect(AIEInputMetrics.width(proposed: 300, current: 0) == 300)
        #expect(AIEInputMetrics.width(proposed: 0, current: 300) == 25)
        #expect(AIEInputMetrics.width(proposed: nil, current: 280) == 280)
        #expect(AIEInputMetrics.width(proposed: .infinity, current: 0) == AIESize.column)
    }

    @Test func menuItemDefaultsToAnEnabledPlainAction() {
        let item = AIEMenuItem(id: "a", label: "Attach")
        #expect(item.selected == nil)
        #expect(!item.disabled)
        #expect(item.description == nil && item.icon == nil)
        #expect(AIEMenuGroup(items: [item]).label == nil)
    }
}

#if canImport(AppKit)
// Nested so that `--filter AIEInputTests` runs these too.
extension AIEInputTests {
    @MainActor @Suite struct AppKit {
        private final class Count { var value = 0 }

        private func textView(_ count: Count) -> AIENSTextView {
            let view = AIENSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 100))
            view.onSubmit = { count.value += 1 }
            view.string = "Hello"
            view.setSelectedRange(NSRange(location: 5, length: 0))
            return view
        }

        private func pressReturn(
            _ view: NSTextView,
            modifiers: NSEvent.ModifierFlags = [],
            keyCode: UInt16 = 36,
            isRepeat: Bool = false
        ) throws {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                windowNumber: 0, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
                isARepeat: isRepeat, keyCode: keyCode
            ))
            view.keyDown(with: event)
        }

        @Test func returnAndKeypadEnterSubmitWithoutEditing() throws {
            let count = Count()
            let view = textView(count)
            try pressReturn(view)
            try pressReturn(view, keyCode: 76)
            #expect(count.value == 2)
            #expect(view.string == "Hello")
        }

        @Test func heldReturnSubmitsOnce() throws {
            let count = Count()
            let view = textView(count)
            try pressReturn(view)
            try pressReturn(view, isRepeat: true)
            #expect(count.value == 1)
        }

        @Test func shiftReturnInsertsNewline() throws {
            let count = Count()
            let view = textView(count)
            try pressReturn(view, modifiers: .shift)
            #expect(count.value == 0)
            #expect(view.string == "Hello\n")
        }

        @Test func returnDuringCompositionDoesNotSubmit() throws {
            let count = Count()
            let view = textView(count)
            view.setMarkedText(
                "か", selectedRange: NSRange(location: 1, length: 0),
                replacementRange: NSRange(location: 5, length: 0)
            )
            #expect(view.hasMarkedText())
            try pressReturn(view)
            #expect(count.value == 0)
        }

        @Test func disabledTextViewDoesNotSubmit() throws {
            let count = Count()
            let view = textView(count)
            view.isEditable = false
            try pressReturn(view)
            #expect(count.value == 0)
        }

        @Test func inputGroupGrowsThenStopsAtMaxLines() {
            func height(lines: Int) -> CGFloat {
                let text = Array(repeating: "Line", count: lines).joined(separator: "\n")
                let group = AIEInputGroup(text: .constant(text), onSubmit: {})
                return NSHostingView(rootView: group.frame(width: 320)).fittingSize.height
            }
            #expect(height(lines: 3) > height(lines: 1))
            #expect(height(lines: 6) > height(lines: 5))
            #expect(height(lines: 20) == height(lines: 6))
        }

        @Test func emptyAddonsTakeNoSpace() {
            func height(_ view: some View) -> CGFloat {
                NSHostingView(rootView: view.frame(width: 320)).fittingSize.height
            }
            let attachments: [String] = []
            let bare = AIEInputGroup(text: .constant(""), onSubmit: {})
            let empty = AIEInputGroup(text: .constant(""), onSubmit: {}, blockStart: {
                ForEach(attachments, id: \.self) { Text($0) }
            })
            let filled = AIEInputGroup(text: .constant(""), onSubmit: {}, blockEnd: { Text("Send") })
            #expect(height(empty) == height(bare))
            #expect(height(filled) > height(bare))
        }

        @Test func menuIconBecomesAnImage() {
            let renderer = ImageRenderer(content: Image(aieMenuIcon: .check).foregroundStyle(.black))
            #expect(renderer.cgImage?.width == Int(AIESize.icon))
        }
    }
}
#endif
