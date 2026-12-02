import Foundation

struct KeyboardConverter {
    enum Direction: String { case arabic, english }
    struct Result { let text: String; let direction: Direction }
    let forward: [String: String]
    let reverse: [String: String]
    init(data: Data) throws {
        forward = try JSONDecoder().decode([String: String].self, from: data)
        var r = [String: String]()
        for (k, v) in forward.sorted(by: { $0.key < $1.key }) where !v.unicodeScalars.allSatisfy({ $0.isASCII }) { r[v] = k }
        for (key, val) in [("ﻻ", "b"), ("ﻷ", "G"), ("ﻹ", "T"), ("ﻵ", "B"), ("ﻼ", "b"), ("ﻸ", "G"), ("ﻺ", "T"), ("ﻶ", "B")] { r[key] = val }
        for n in 0..<10 { r[String(UnicodeScalar(0x0660+n)!)] = String(n) }
        reverse = r
    }
    func convert(_ text: String) -> Result? {
        guard !text.isEmpty, text.utf16.count <= 4096, !text.unicodeScalars.contains(where: { $0.value < 32 && $0.value != 9 && $0.value != 10 && $0.value != 13 }) else { return nil }
        let scalars = Array(text.unicodeScalars)
        let latin = scalars.contains { (65...90).contains($0.value) || (97...122).contains($0.value) }
        let arabic = scalars.contains { (0x0600...0x06FF).contains($0.value) || (0xFE70...0xFEFC).contains($0.value) }
        guard latin != arabic else { return nil }
        let table = arabic ? reverse : forward
        var output = ""
        var i = 0
        while i < scalars.count {
            if arabic, i+1 < scalars.count {
                let two = String(scalars[i]) + String(scalars[i+1])
                if let found = table[two] { output += found; i += 2; continue }
            }
            let one = String(scalars[i]); output += table[one] ?? one; i += 1
        }
        guard output != text else { return nil }
        return Result(text: output, direction: arabic ? .english : .arabic)
    }
}
