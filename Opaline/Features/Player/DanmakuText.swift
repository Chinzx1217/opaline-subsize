import UIKit

/// One flying message, drawn once into a picture: the words alone, white
/// with a dark outline — or in a bubble when that is the chat's style, and
/// on its own colour for a Super Chat. The size is the chat's text size.
enum DanmakuText {
    static func image(
        for message: LiveChatMessage,
        fontSize: CGFloat,
        maxWidth: CGFloat
    ) -> UIImage? {
        var words = message.text.replacingOccurrences(of: "\n", with: " ")
        if let amount = message.amount {
            words = words.isEmpty ? amount : amount + "  " + words
        }
        guard !words.isEmpty, maxWidth > 40 else {
            return nil
        }
        let isBoxed = message.isCard || LiveChatStyle.current == .bubbles
        let line = NSAttributedString(
            string: words,
            attributes: attributes(for: message, fontSize: fontSize, isBoxed: isBoxed)
        )
        let pad = isBoxed ? CGSize(width: 12, height: 5) : CGSize(width: 3, height: 3)
        let wanted = line.size()
        let size = CGSize(
            width: min(ceil(wanted.width), maxWidth) + pad.width * 2,
            height: ceil(wanted.height) + pad.height * 2
        )
        return UIGraphicsImageRenderer(size: size).image { _ in
            if isBoxed {
                boxColor(for: message).setFill()
                let box = CGRect(origin: .zero, size: size)
                UIBezierPath(roundedRect: box, cornerRadius: size.height / 2).fill()
            }
            line.draw(in: CGRect(origin: .zero, size: size).insetBy(dx: pad.width, dy: pad.height))
        }
    }

    private static func attributes(
        for message: LiveChatMessage,
        fontSize: CGFloat,
        isBoxed: Bool
    ) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        var attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize, weight: .semibold),
            .foregroundColor: UIColor.white,
            .paragraphStyle: paragraph
        ]
        if message.isCard {
            attributes[.foregroundColor] = LiveChatText.cardInk(of: message)
        } else if !isBoxed {
            // A negative width draws the outline around filled letters.
            attributes[.strokeColor] = UIColor(white: 0, alpha: 0.85)
            attributes[.strokeWidth] = -3
        }
        return attributes
    }

    private static func boxColor(for message: LiveChatMessage) -> UIColor {
        guard !message.isCard else {
            return LiveChatText.cardColor(of: message)
        }
        let opacity = CGFloat(LiveChatOptions.opacity)
        return UIColor(white: 0, alpha: max(0.35, opacity) * 0.85)
    }
}
