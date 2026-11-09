import Foundation

/// A single-purpose scan over JSON text: does any object repeat a member name?
///
/// `JSONSerialization` collapses a repeated member — the last one wins — so a fixture could carry
/// `{"phone": false, "phone": true}` and the schema walk would only ever see one of the two. Choosing
/// one silently is the kind of reinterpretation the frozen plan forbids, so the raw text is scanned
/// before any value is used and a repeat is a stop, not a preference.
///
/// The scan assumes the text already parsed as JSON: it runs *after* `JSONSerialization` accepted it, so
/// it only has to follow the grammar rather than reject malformed input. It reports a structural path
/// (`units[0].window[1]`) of the object that repeats, never the repeated name and never a value, so a
/// stop line can name the location without echoing anything the input wrote.
enum Phase1JSONScan {
    /// One open container during the walk.
    private struct Frame {
        let isObject: Bool
        /// The structural path of this container, e.g. `units[0].window`.
        let path: String
        var seen: Set<String>
        var nextIndex: Int
        var expectsKey: Bool
    }

    /// The structural path of the first object that repeats a member name, or `nil` when none does.
    /// The root object reports an empty path, which the caller prints without a `field` token.
    static func repeatedMemberPath(_ data: Data) -> String? {
        let bytes = [UInt8](data)
        var stack: [Frame] = []
        var pendingKey = ""
        var index = 0

        func childPath() -> String {
            guard let parent = stack.last else { return "" }
            guard parent.isObject else { return "\(parent.path)[\(parent.nextIndex)]" }
            // A key is input, so an unrenderable one becomes the fixed marker rather than being echoed.
            let token = Phase1FixtureRun.Stop.isRenderableField(pendingKey)
                ? pendingKey
                : Phase1FixtureRun.Stop.unrecognizedField
            return parent.path.isEmpty ? token : "\(parent.path).\(token)"
        }

        while index < bytes.count {
            let byte = bytes[index]
            switch byte {
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                let isObject = byte == UInt8(ascii: "{")
                stack.append(
                    Frame(
                        isObject: isObject, path: childPath(), seen: [], nextIndex: 0,
                        expectsKey: isObject))
                index += 1
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                if !stack.isEmpty { stack.removeLast() }
                index += 1
            case UInt8(ascii: "\""):
                let (text, next) = readString(bytes, from: index)
                index = next
                if var top = stack.last, top.isObject, top.expectsKey {
                    if top.seen.contains(text) { return top.path }
                    top.seen.insert(text)
                    top.expectsKey = false
                    stack[stack.count - 1] = top
                    pendingKey = text
                }
            case UInt8(ascii: ","):
                if var top = stack.last, !top.isObject {
                    top.nextIndex += 1
                    stack[stack.count - 1] = top
                } else if var top = stack.last {
                    top.expectsKey = true
                    stack[stack.count - 1] = top
                }
                index += 1
            case UInt8(ascii: ":"), UInt8(ascii: " "), UInt8(ascii: "\t"), UInt8(ascii: "\n"),
                UInt8(ascii: "\r"):
                index += 1
            default:
                // A number or a literal: skip to the next structural byte.
                while index < bytes.count, !isStructural(bytes[index]) {
                    index += 1
                }
            }
        }
        return nil
    }

    private static func isStructural(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "]"), UInt8(ascii: "\""),
            UInt8(ascii: "{"), UInt8(ascii: "["), UInt8(ascii: " "), UInt8(ascii: "\t"),
            UInt8(ascii: "\n"), UInt8(ascii: "\r"):
            return true
        default:
            return false
        }
    }

    /// Reads one JSON string starting at the opening quote and returns its decoded value plus the index
    /// after the closing quote. Escapes are decoded so two spellings of the same member name compare
    /// equal — which is exactly what the dictionary behind `JSONSerialization` already did.
    private static func readString(_ bytes: [UInt8], from start: Int) -> (String, Int) {
        var out: [UInt8] = []
        var index = start + 1
        while index < bytes.count {
            let byte = bytes[index]
            if byte == UInt8(ascii: "\"") {
                return (String(decoding: out, as: UTF8.self), index + 1)
            }
            guard byte == UInt8(ascii: "\\") else {
                out.append(byte)
                index += 1
                continue
            }
            index += 1
            guard index < bytes.count else { break }
            switch bytes[index] {
            case UInt8(ascii: "\""):
                out.append(UInt8(ascii: "\""))
                index += 1
            case UInt8(ascii: "\\"):
                out.append(UInt8(ascii: "\\"))
                index += 1
            case UInt8(ascii: "/"):
                out.append(UInt8(ascii: "/"))
                index += 1
            case UInt8(ascii: "b"):
                out.append(0x08)
                index += 1
            case UInt8(ascii: "f"):
                out.append(0x0C)
                index += 1
            case UInt8(ascii: "n"):
                out.append(0x0A)
                index += 1
            case UInt8(ascii: "r"):
                out.append(0x0D)
                index += 1
            case UInt8(ascii: "t"):
                out.append(0x09)
                index += 1
            case UInt8(ascii: "u"):
                index += 1
                var high: UInt32 = 0
                (high, index) = hexQuad(bytes, from: index)
                guard high >= 0xD800, high <= 0xDBFF, index + 1 < bytes.count,
                    bytes[index] == UInt8(ascii: "\\"), bytes[index + 1] == UInt8(ascii: "u")
                else {
                    append(&out, high)
                    continue
                }
                var low: UInt32 = 0
                (low, index) = hexQuad(bytes, from: index + 2)
                guard low >= 0xDC00, low <= 0xDFFF else {
                    append(&out, high)
                    append(&out, low)
                    continue
                }
                append(&out, 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00))
            default:
                index += 1
            }
        }
        return (String(decoding: out, as: UTF8.self), bytes.count)
    }

    /// Four hex digits of a `\uXXXX` escape, decoded as one code unit.
    private static func hexQuad(_ bytes: [UInt8], from start: Int) -> (UInt32, Int) {
        var value: UInt32 = 0
        var index = start
        var digits = 0
        while index < bytes.count, digits < 4 {
            let byte = bytes[index]
            let digit: UInt32
            switch byte {
            case UInt8(ascii: "0")...UInt8(ascii: "9"):
                digit = UInt32(byte - UInt8(ascii: "0"))
            case UInt8(ascii: "a")...UInt8(ascii: "f"):
                digit = UInt32(byte - UInt8(ascii: "a")) + 10
            case UInt8(ascii: "A")...UInt8(ascii: "F"):
                digit = UInt32(byte - UInt8(ascii: "A")) + 10
            default:
                return (value, index)
            }
            value = value << 4 | digit
            index += 1
            digits += 1
        }
        return (value, index)
    }

    private static func append(_ out: inout [UInt8], _ value: UInt32) {
        guard let scalar = Unicode.Scalar(value) else { return }
        var view = String.UnicodeScalarView()
        view.append(scalar)
        out.append(contentsOf: Array(String(view).utf8))
    }
}
