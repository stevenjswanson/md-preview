import QuickLookThumbnailing
import AppKit

class ThumbnailProvider: QLThumbnailProvider {

    override func provideThumbnail(for request: QLFileThumbnailRequest,
                                   _ handler: @escaping (QLThumbnailReply?, Error?) -> Void) {
        let fileURL = request.fileURL
        let maxSize = request.maximumSize
        let scale = request.scale

        // Read content on background thread; drawing happens on main
        DispatchQueue.global(qos: .userInitiated).async {
            let raw: String
            if let s = try? String(contentsOf: fileURL, encoding: .utf8) {
                raw = s
            } else if let s = try? String(contentsOf: fileURL, encoding: .isoLatin1) {
                raw = s
            } else {
                handler(nil, nil)
                return
            }

            let info = ThumbnailProvider.extractInfo(from: raw)
            let size = CGSize(width: maxSize.width, height: maxSize.height)

            let reply = QLThumbnailReply(contextSize: size) {
                ThumbnailProvider.draw(info: info, size: size, scale: scale)
                return true
            }
            handler(reply, nil)
        }
    }

    // MARK: - Content extraction

    struct DocInfo {
        var title: String
        var body: String      // plain-text snippet
    }

    static func extractInfo(from raw: String) -> DocInfo {
        // Strip front matter
        var text = raw
        text = text.replacingOccurrences(of: "^---\\n[\\s\\S]*?\\n---\\n?",
                                         with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "^\\+\\+\\+\\n[\\s\\S]*?\\n\\+\\+\\+\\n?",
                                         with: "", options: .regularExpression)

        let lines = text.components(separatedBy: "\n")
            .filter { !$0.isEmpty }

        // Find first ATX heading for title
        var title = ""
        var bodyLines: [String] = []
        var foundTitle = false

        for line in lines {
            if !foundTitle, let m = line.range(of: "^#{1,6}\\s+(.+)", options: .regularExpression) {
                title = String(line[m])
                    .replacingOccurrences(of: "^#{1,6}\\s+", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
                foundTitle = true
            } else {
                let stripped = stripMarkup(line)
                if !stripped.isEmpty { bodyLines.append(stripped) }
                if bodyLines.count >= 6 { break }
            }
        }

        if title.isEmpty, let first = lines.first {
            title = stripMarkup(first)
            bodyLines = bodyLines.filter { $0 != title }
        }

        return DocInfo(
            title: title,
            body: bodyLines.joined(separator: " ")
        )
    }

    /// Remove common markdown markup for plain-text rendering
    static func stripMarkup(_ s: String) -> String {
        var t = s
        // Remove ATX headings
        t = t.replacingOccurrences(of: "^#{1,6}\\s+", with: "", options: .regularExpression)
        // Remove bold/italic markers
        t = t.replacingOccurrences(of: "[*_~]{1,3}", with: "", options: .regularExpression)
        // Remove inline code backticks
        t = t.replacingOccurrences(of: "`", with: "")
        // Remove links/images, keep label
        t = t.replacingOccurrences(of: "!?\\[([^\\]]+)\\]\\([^)]*\\)", with: "$1", options: .regularExpression)
        // Remove blockquote markers
        t = t.replacingOccurrences(of: "^>+\\s*", with: "", options: .regularExpression)
        // Remove list markers
        t = t.replacingOccurrences(of: "^\\s*[-*+]\\s+", with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: "^\\s*\\d+[.)]\\s+", with: "", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Drawing

    static func draw(info: DocInfo, size: CGSize, scale: CGFloat) {
        // Read system dark mode preference directly — safe from any thread/context,
        // avoids the deprecated NSAppearance.current (macOS 12+)
        let isDark = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
        let bg: NSColor = isDark ? NSColor(white: 0.10, alpha: 1) : .white
        let titleColor: NSColor = isDark ? NSColor(white: 0.92, alpha: 1) : NSColor(white: 0.10, alpha: 1)
        let bodyColor: NSColor = isDark ? NSColor(white: 0.65, alpha: 1) : NSColor(white: 0.35, alpha: 1)
        let accentColor = NSColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 1)

        let pad: CGFloat = size.width * 0.08

        // Background
        bg.setFill()
        NSBezierPath(roundedRect: CGRect(origin: .zero, size: size), xRadius: 4, yRadius: 4).fill()

        // Top accent stripe
        accentColor.withAlphaComponent(0.85).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: size.height - 4, width: size.width, height: 4)).fill()

        // MD badge (bottom right)
        let badgeSize: CGFloat = size.width * 0.18
        let badgeRect = CGRect(x: size.width - badgeSize - pad * 0.5,
                               y: pad * 0.5,
                               width: badgeSize,
                               height: badgeSize * 0.5)
        let badgePath = NSBezierPath(roundedRect: badgeRect, xRadius: 2, yRadius: 2)
        accentColor.withAlphaComponent(0.15).setFill()
        badgePath.fill()
        accentColor.setStroke()
        badgePath.lineWidth = 0.5
        badgePath.stroke()

        let badgeFont = NSFont.monospacedSystemFont(ofSize: badgeSize * 0.32, weight: .semibold)
        let badgeAttrs: [NSAttributedString.Key: Any] = [
            .font: badgeFont,
            .foregroundColor: accentColor
        ]
        let badgeStr = NSAttributedString(string: "MD", attributes: badgeAttrs)
        let badgeStrSize = badgeStr.size()
        badgeStr.draw(at: CGPoint(
            x: badgeRect.midX - badgeStrSize.width / 2,
            y: badgeRect.midY - badgeStrSize.height / 2
        ))

        // Title
        var yOffset = size.height - pad * 1.2

        if !info.title.isEmpty {
            let titleFontSize = max(size.width * 0.07, 9)
            let titleFont = NSFont.systemFont(ofSize: titleFontSize, weight: .semibold)
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: titleFont,
                .foregroundColor: titleColor
            ]
            let titleStr = NSAttributedString(string: info.title, attributes: titleAttrs)
            let titleRect = CGRect(x: pad, y: yOffset - titleFontSize * 1.4,
                                   width: size.width - pad * 2, height: titleFontSize * 1.6)
            titleStr.draw(with: titleRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            yOffset -= titleFontSize * 2.2
        }

        // Divider
        accentColor.withAlphaComponent(0.3).setStroke()
        let divider = NSBezierPath()
        divider.move(to: CGPoint(x: pad, y: yOffset))
        divider.line(to: CGPoint(x: size.width - pad, y: yOffset))
        divider.lineWidth = 0.5
        divider.stroke()
        yOffset -= pad * 0.6

        // Body text
        if !info.body.isEmpty {
            let bodyFontSize = max(size.width * 0.05, 7)
            let bodyFont = NSFont.systemFont(ofSize: bodyFontSize, weight: .regular)
            let bodyPara = NSMutableParagraphStyle()
            bodyPara.lineSpacing = bodyFontSize * 0.25
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: bodyFont,
                .foregroundColor: bodyColor,
                .paragraphStyle: bodyPara
            ]
            let bodyStr = NSAttributedString(string: info.body, attributes: bodyAttrs)
            let bodyRect = CGRect(x: pad, y: pad * 1.5,
                                  width: size.width - pad * 2,
                                  height: yOffset - pad * 2)
            bodyStr.draw(with: bodyRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
    }
}
