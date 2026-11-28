import Foundation

struct AIEAnsiStyle: Equatable {
    var color: AIEAnsiColor?
    var bold = false
}

/// Parses SGR colours and bold, drops every other escape sequence and control
/// character, and lets a lone carriage return overwrite the current line.
func aieParseAnsi(_ text: String) -> [[AIEToken]] {
    var style = AIEAnsiStyle()
    return aieParseAnsi(Array(text.utf8)[...], style: &style)
}

/// Parses from `style` and leaves the style reached in it. No sequence spans a
/// newline, so parsing can resume after any one with only the style.
func aieParseAnsi(_ bytes: ArraySlice<UInt8>, style: inout AIEAnsiStyle) -> [[AIEToken]] {
    var lines: [[AIEToken]] = []
    var line: [AIEToken] = []
    var pending: [UInt8] = []
    var carriageReturn = false
    var i = bytes.startIndex
    let count = bytes.endIndex

    func flush(_ style: AIEAnsiStyle) {
        guard !pending.isEmpty else { return }
        let text = String(decoding: pending, as: UTF8.self)
        pending.removeAll(keepingCapacity: true)
        if let last = line.indices.last, line[last].ansi == style.color, line[last].bold == style.bold {
            line[last].text += text
        } else {
            line.append(AIEToken(text, ansi: style.color, bold: style.bold))
        }
    }

    while i < count {
        let byte = bytes[i]
        switch byte {
        case 10:
            flush(style)
            lines.append(line)
            line = []
            carriageReturn = false
            i += 1
        case 13:
            flush(style)
            carriageReturn = true
            i += 1
        case 27:
            let next: UInt8 = i + 1 < count ? bytes[i + 1] : 0
            if next == UInt8(ascii: "[") {
                var j = i + 2
                while j < count, bytes[j] >= 0x20, bytes[j] <= 0x3F { j += 1 }
                if j < count, bytes[j] >= 0x40, bytes[j] <= 0x7E {
                    if bytes[j] == UInt8(ascii: "m") {
                        flush(style)
                        aieApplySGR(bytes[(i + 2)..<j], to: &style)
                    }
                    j += 1
                }
                i = j
            } else if next == UInt8(ascii: "]") {
                var j = i + 2
                while j < count, bytes[j] != 7, bytes[j] != 27, bytes[j] != 10 { j += 1 }
                if j < count, bytes[j] == 7 {
                    j += 1
                } else if j + 1 < count, bytes[j] == 27, bytes[j + 1] == UInt8(ascii: "\\") {
                    j += 2
                }
                i = j
            } else if next >= 0x20, next < 0x7F {
                // Two-byte escapes, plus charset selection such as ESC ( B.
                var j = i + 1
                while j < count, bytes[j] >= 0x20, bytes[j] <= 0x2F { j += 1 }
                i = j < count && bytes[j] >= 0x30 && bytes[j] < 0x7F ? j + 1 : j
            } else {
                i += 1
            }
        case 0..<9, 11, 12, 14..<27, 28..<32:
            i += 1
        default:
            if carriageReturn {
                line = []
                carriageReturn = false
            }
            pending.append(byte)
            i += 1
        }
    }
    flush(style)
    lines.append(line)
    return lines
}

private func aieAnsiColor(_ index: Int) -> AIEAnsiColor? {
    let colors: [AIEAnsiColor] = [.black, .red, .green, .yellow, .blue, .magenta, .cyan, .white]
    switch index {
    case 0..<8: return colors[index]
    case 8: return .gray
    case 9..<16: return colors[index - 8]
    default: return nil
    }
}

/// Applies the SGR sequences in `bytes` without building any lines.
func aieScanAnsiStyle(_ bytes: ArraySlice<UInt8>, style: inout AIEAnsiStyle) {
    var i = bytes.startIndex
    while let escape = bytes[i...].firstIndex(of: 27) {
        i = escape + 1
        guard i < bytes.endIndex, bytes[i] == UInt8(ascii: "[") else { continue }
        var j = i + 1
        while j < bytes.endIndex, bytes[j] >= 0x20, bytes[j] <= 0x3F { j += 1 }
        if j < bytes.endIndex, bytes[j] == UInt8(ascii: "m") {
            aieApplySGR(bytes[(i + 1)..<j], to: &style)
        }
        i = j
    }
}

private func aieApplySGR(_ parameters: ArraySlice<UInt8>, to style: inout AIEAnsiStyle) {
    var codes: [Int] = []
    var value = 0
    for byte in parameters {
        if byte >= 48, byte <= 57 {
            value = min(value * 10 + Int(byte - 48), 100_000)
        } else if byte == UInt8(ascii: ";") {
            codes.append(value)
            value = 0
        } else {
            return // private or unsupported sequence
        }
    }
    codes.append(value)

    var i = 0
    while i < codes.count {
        let code = codes[i]
        switch code {
        case 0: style = AIEAnsiStyle()
        case 1: style.bold = true
        case 22: style.bold = false
        case 30...37: style.color = aieAnsiColor(code - 30)
        case 39: style.color = nil
        case 90...97: style.color = aieAnsiColor(code - 90 + 8)
        case 38, 48:
            // Extended colour: only the first 16 of the 256 palette are kept.
            let mode = i + 1 < codes.count ? codes[i + 1] : -1
            if code == 38 {
                style.color = mode == 5 && i + 2 < codes.count ? aieAnsiColor(codes[i + 2]) : nil
            }
            if mode == 5 { i += 2 } else if mode == 2 { i += 4 }
        default: break
        }
        i += 1
    }
}
