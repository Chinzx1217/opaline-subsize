import UIKit

/// The words and colours of one chat message, as YouTube's own chat shows
/// them: the author in grey, a member in green, a moderator in blue, the
/// channel's owner on yellow; a Super Chat with its amount in bold.
enum LiveChatText {
    private static let memberColor = UIColor(red: 0.17, green: 0.65, blue: 0.25, alpha: 1)
    private static let moderatorColor = UIColor(red: 0.37, green: 0.52, blue: 0.95, alpha: 1)
    private static let ownerColor = UIColor(red: 1, green: 0.84, blue: 0, alpha: 1)
    /// A Super Chat that names no colour gets YouTube's lowest tier.
    private static let defaultCardColor = 0xFF1E88E5

    static func line(for message: LiveChatMessage, look: LiveChatLook) -> NSAttributedString {
        message.isCard
            ? cardText(for: message, fontSize: look.fontSize)
            : plainText(for: message, look: look)
    }

    static func cardColor(of message: LiveChatMessage) -> UIColor {
        color(argb: message.bodyColor ?? defaultCardColor)
    }

    /// Dark on the light tiers of a card, white on the others.
    static func cardInk(of message: LiveChatMessage) -> UIColor {
        isLight(argb: message.bodyColor ?? defaultCardColor)
            ? UIColor(white: 0.07, alpha: 1)
            : UIColor.white
    }

    /// "Name  message", wrapping under the name as one paragraph.
    private static func plainText(
        for message: LiveChatMessage,
        look: LiveChatLook
    ) -> NSAttributedString {
        let fontSize = look.fontSize
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = (fontSize * 0.12).rounded()
        var name = message.author
        if message.isVerified {
            name += " ✓"
        }
        var nameAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize - 1, weight: .medium),
            .foregroundColor: nameColor(for: message.role, look: look),
            .paragraphStyle: paragraph
        ]
        if message.role == .owner {
            // The owner's name on a yellow chip, as YouTube marks it.
            nameAttributes[.backgroundColor] = ownerColor
            name = " " + name + " "
        }
        let text = NSMutableAttributedString(string: name, attributes: nameAttributes)
        text.append(NSAttributedString(string: "  " + message.text, attributes: [
            .font: UIFont.systemFont(ofSize: fontSize),
            .foregroundColor: look.textColor,
            .paragraphStyle: paragraph
        ]))
        return text
    }

    /// The name and the amount on the first line, the message under them;
    /// dark text on the light tiers, white on the others.
    private static func cardText(
        for message: LiveChatMessage,
        fontSize: CGFloat
    ) -> NSAttributedString {
        let ink = cardInk(of: message)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = (fontSize * 0.12).rounded()
        let text = NSMutableAttributedString(string: message.author, attributes: [
            .font: UIFont.systemFont(ofSize: fontSize - 1, weight: .semibold),
            .foregroundColor: ink.withAlphaComponent(0.8),
            .paragraphStyle: paragraph
        ])
        if let amount = message.amount {
            text.append(NSAttributedString(string: "  " + amount, attributes: [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: ink,
                .paragraphStyle: paragraph
            ]))
        }
        if !message.text.isEmpty {
            text.append(NSAttributedString(string: "\n" + message.text, attributes: [
                .font: UIFont.systemFont(ofSize: fontSize),
                .foregroundColor: ink,
                .paragraphStyle: paragraph
            ]))
        }
        return text
    }

    private static func nameColor(
        for role: LiveChatMessage.Role,
        look: LiveChatLook
    ) -> UIColor {
        switch role {
        case .viewer:
            return look.nameColor
        case .member:
            return memberColor
        case .moderator:
            return moderatorColor
        case .owner:
            return UIColor(white: 0.07, alpha: 1)
        }
    }

    /// One colour channel of 0xAARRGGBB, as 0…1.
    private static func channel(_ argb: Int, shift: Int) -> CGFloat {
        CGFloat((argb >> shift) & 0xFF) / 255
    }

    private static func color(argb: Int) -> UIColor {
        UIColor(
            red: channel(argb, shift: 16),
            green: channel(argb, shift: 8),
            blue: channel(argb, shift: 0),
            alpha: 1
        )
    }

    private static func isLight(argb: Int) -> Bool {
        let red = channel(argb, shift: 16) * 0.299
        let green = channel(argb, shift: 8) * 0.587
        let blue = channel(argb, shift: 0) * 0.114
        return red + green + blue > 0.6
    }
}
