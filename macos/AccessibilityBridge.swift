import AppKit
import ApplicationServices
import Carbon

enum AccessibilityBridge {
    private static let messagingTimeout: Float = 0.25

    private static let sensitiveHints = [
        "password", "passcode", "one-time code", "otp",
        "verification code", "secret key", "api key", "private key"
    ]

    static func attribute(_ el: AXUIElement, _ name: CFString) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, name, &value) == .success else { return nil }
        return value
    }

    static func canSet(_ el: AXUIElement, _ name: CFString) -> Bool {
        var flag = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(el, name, &flag) == .success && flag.boolValue
    }

    static func focusedElement(for pid: pid_t? = nil) -> AXUIElement? {
        let targetPid = pid ?? NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let targetPid {
            let appEl = AXUIElementCreateApplication(targetPid)
            _ = AXUIElementSetMessagingTimeout(appEl, messagingTimeout)
            if let value = attribute(appEl, kAXFocusedUIElementAttribute as CFString),
               CFGetTypeID(value) == AXUIElementGetTypeID() {
                let el = unsafeBitCast(value, to: AXUIElement.self)
                _ = AXUIElementSetMessagingTimeout(el, messagingTimeout)
                return el
            }
        }

        let sysEl = AXUIElementCreateSystemWide()
        _ = AXUIElementSetMessagingTimeout(sysEl, messagingTimeout)
        guard let value = attribute(sysEl, kAXFocusedUIElementAttribute as CFString),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let el = unsafeBitCast(value, to: AXUIElement.self)
        if let targetPid {
            var actual: pid_t = 0
            guard AXUIElementGetPid(el, &actual) == .success, actual == targetPid else { return nil }
        }
        _ = AXUIElementSetMessagingTimeout(el, messagingTimeout)
        return el
    }

    static func isEditable(_ el: AXUIElement) -> Bool {
        guard !IsSecureEventInputEnabled(),
              let role = attribute(el, kAXRoleAttribute as CFString) as? String,
              ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) else { return false }

        if let subrole = attribute(el, kAXSubroleAttribute as CFString) as? String {
            let lower = subrole.lowercased()
            if lower.contains("secure") || lower.contains("password") { return false }
        }
        if let roleDesc = attribute(el, kAXRoleDescriptionAttribute as CFString) as? String {
            let lower = roleDesc.lowercased()
            if lower.contains("secure") || lower.contains("password") { return false }
        }
        for attrName in [kAXPlaceholderValueAttribute as CFString, kAXTitleAttribute as CFString, kAXDescriptionAttribute as CFString] {
            if let text = (attribute(el, attrName) as? String)?.lowercased(),
               sensitiveHints.contains(where: { text.contains($0) }) {
                return false
            }
        }
        guard (attribute(el, kAXEnabledAttribute as CFString) as? Bool) != false else { return false }
        return canSet(el, kAXSelectedTextAttribute as CFString) || canSet(el, kAXSelectedTextRangeAttribute as CFString)
    }

    static func isBrowserAddressBar(_ el: AXUIElement) -> Bool {
        if let classes = attribute(el, "AXDOMClassList" as CFString) as? [String],
           classes.contains(where: { $0.lowercased().contains("omnibox") }) {
            return true
        }
        if let ident = (attribute(el, kAXIdentifierAttribute as CFString) as? String)?.uppercased(),
           ident.contains("ADDRESS") || ident.contains("OMNIBOX") {
            return true
        }
        return false
    }

    static func isInsideWebArea(_ el: AXUIElement) -> Bool {
        var current: AXUIElement = el
        for _ in 0..<64 {
            if let role = attribute(current, kAXRoleAttribute as CFString) as? String {
                if role == "AXWebArea" { return true }
                if role == "AXToolbar" || role == "AXWindow" || role == "AXApplication" { return false }
            }
            guard let parent = attribute(current, kAXParentAttribute as CFString),
                  CFGetTypeID(parent) == AXUIElementGetTypeID() else { return false }
            current = unsafeBitCast(parent, to: AXUIElement.self)
        }
        return false
    }

    static func automaticTarget(pid: pid_t, allowedNativeBundles: Set<String>, browserBundles: Set<String>) -> AXUIElement? {
        guard AXIsProcessTrusted(), !IsSecureEventInputEnabled(),
              let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier == pid,
              let bundle = front.bundleIdentifier,
              allowedNativeBundles.contains(bundle) || browserBundles.contains(bundle),
              let el = focusedElement(for: pid),
              isEditable(el),
              canSet(el, kAXSelectedTextRangeAttribute as CFString) else { return nil }

        var actual: pid_t = 0
        guard AXUIElementGetPid(el, &actual) == .success, actual == pid else { return nil }

        if browserBundles.contains(bundle) {
            guard !isBrowserAddressBar(el) else { return nil }
            let role = attribute(el, kAXRoleAttribute as CFString) as? String
            if role == "AXTextArea" {
                return el
            }
            if role == "AXTextField", isInsideWebArea(el) {
                return el
            }
            return nil
        }

        return el
    }

    static func range(_ el: AXUIElement) -> CFRange? {
        guard let v = attribute(el, kAXSelectedTextRangeAttribute as CFString),
              CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        let ax = unsafeBitCast(v, to: AXValue.self)
        var r = CFRange()
        return AXValueGetValue(ax, .cfRange, &r) ? r : nil
    }

    static func setRange(_ el: AXUIElement, _ r: CFRange) -> Bool {
        var q = r
        guard let v = AXValueCreate(.cfRange, &q) else { return false }
        return AXUIElementSetAttributeValue(el, kAXSelectedTextRangeAttribute as CFString, v) == .success
    }

    static func parameterized(_ el: AXUIElement, _ name: CFString, _ arg: CFTypeRef) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(el, name, arg, &value) == .success else { return nil }
        return value
    }

    static func paragraphTail(_ el: AXUIElement, caret: Int, maxLen: Int = AutoCorrection.maxTail) -> (tail: String, atStart: Bool)? {
        // Chromium/WebKit multi-paragraph contenteditable omits '\n' between <p> blocks in
        // AXStringForRange; query the current paragraph via AXTextMarker when available.
        if let selTM = attribute(el, "AXSelectedTextMarkerRange" as CFString),
           CFGetTypeID(selTM) == AXTextMarkerRangeGetTypeID() {
            let selRange = unsafeBitCast(selTM, to: AXTextMarkerRange.self)
            let caretM = AXTextMarkerRangeCopyStartMarker(selRange)
            if let prevM = parameterized(el, "AXPreviousTextMarkerForTextMarker" as CFString, caretM),
               let pRangeRef = parameterized(el, "AXParagraphTextMarkerRangeForTextMarker" as CFString, prevM),
               CFGetTypeID(pRangeRef) == AXTextMarkerRangeGetTypeID() {
                let pRange = unsafeBitCast(pRangeRef, to: AXTextMarkerRange.self)
                let pStart = AXTextMarkerRangeCopyStartMarker(pRange)
                let upToCaret = AXTextMarkerRangeCreate(kCFAllocatorDefault, pStart, caretM)
                if let paraPrefix = parameterized(el, "AXStringForTextMarkerRange" as CFString, upToCaret) as? String,
                   !paraPrefix.isEmpty {
                    if paraPrefix.utf16.count <= maxLen {
                        return (paraPrefix, true)
                    }
                    let ns = paraPrefix as NSString
                    let suffix = ns.substring(from: ns.length - maxLen)
                    return (suffix, false)
                }
            }
        }
        let start = max(0, caret - maxLen)
        guard let suffix = textInRange(el, CFRange(location: start, length: caret - start), maxLen: maxLen) else {
            return nil
        }
        return (suffix, start == 0)
    }

    static func textInRange(_ el: AXUIElement, _ r: CFRange, maxLen: Int = AutoCorrection.maxTail) -> String? {
        guard r.location >= 0, r.length > 0, r.length <= maxLen else { return nil }
        var q = r
        if let value = AXValueCreate(.cfRange, &q) {
            var output: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(el, kAXStringForRangeParameterizedAttribute as CFString, value, &output) == .success,
               let text = output as? String, text.utf16.count == r.length {
                return text
            }
        }
        guard let n = attribute(el, kAXNumberOfCharactersAttribute as CFString) as? NSNumber,
              n.intValue >= 0, n.intValue <= 16384,
              let value = attribute(el, kAXValueAttribute as CFString) as? String else { return nil }
        let ns = value as NSString
        guard ns.length <= 16384, r.location <= ns.length, r.length <= ns.length - r.location else { return nil }
        return ns.substring(with: NSRange(location: r.location, length: r.length))
    }

    static func selectedText(_ el: AXUIElement) -> String? {
        if let text = attribute(el, kAXSelectedTextAttribute as CFString) as? String, !text.isEmpty {
            return text
        }
        guard let r = range(el), r.location >= 0, r.length > 0, r.length <= 4096 else { return nil }
        return textInRange(el, r, maxLen: 4096)
    }

    static func normalizeSpaces(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{00A0}", with: " ")
    }
}
