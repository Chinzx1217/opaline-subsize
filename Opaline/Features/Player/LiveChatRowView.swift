import UIKit

/// What every row of the chat is drawn with: the settings, read once for
/// all the rows on screen.
struct LiveChatLook {
    /// Over the picture: white text, on a dark panel or with a shadow.
    static var overlay: LiveChatLook {
        let style = LiveChatStyle.current
        let opacity = CGFloat(LiveChatOptions.opacity)
        return LiveChatLook(
            style: style,
            fontSize: LiveChatOptions.fontSize,
            bubbleColor: UIColor(white: 0, alpha: max(0.35, opacity) * 0.85),
            hasShadow: !style.hasPanel || opacity < 0.5,
            textColor: .white,
            nameColor: UIColor(white: 1, alpha: 0.7)
        )
    }

    let style: LiveChatStyle
    let fontSize: CGFloat
    /// The bubble behind a message, in the bubbles style.
    let bubbleColor: UIColor
    /// Nothing solid behind the text: it needs a shadow to stay readable.
    let hasShadow: Bool
    let textColor: UIColor
    /// An ordinary viewer's name; the other roles keep YouTube's colours.
    let nameColor: UIColor

    /// On the page, beside or under the video: the same style and size in
    /// the colours of the app's theme.
    static func docked(_ theme: ThemeManager) -> LiveChatLook {
        LiveChatLook(
            style: LiveChatStyle.current,
            fontSize: LiveChatOptions.fontSize,
            bubbleColor: theme.primaryText.withAlphaComponent(0.08),
            hasShadow: false,
            textColor: theme.primaryText,
            nameColor: theme.secondaryText
        )
    }
}

/// One message of the chat: the author's picture, then the name in grey and
/// the message, as in YouTube's own chat. A Super Chat or a membership
/// notice is a card in the colour YouTube gives it. Laid out by frames: a
/// busy chat adds several of these a second.
final class LiveChatRowView: UIView {
    private struct Frames {
        var card = CGRect.zero
        var avatar = CGRect.zero
        var label = CGRect.zero
        var height: CGFloat = 0
    }

    private let look: LiveChatLook
    private let isCard: Bool
    private let card = UIView()
    private let label = UILabel()
    private let avatar: ThumbnailImageView?
    private let lineHeight: CGFloat
    private var frames = Frames()
    private var framesWidth: CGFloat = -1

    private var avatarSide: CGFloat {
        avatar == nil ? 0 : (look.fontSize * 1.6).rounded()
    }

    init(message: LiveChatMessage, look: LiveChatLook) {
        self.look = look
        isCard = message.isCard
        avatar = look.style.showsAvatars ? ThumbnailImageView(frame: .zero) : nil
        lineHeight = ceil(UIFont.systemFont(ofSize: look.fontSize).lineHeight)
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        setupCard(for: message)
        label.numberOfLines = 0
        label.attributedText = LiveChatText.line(for: message, look: look)
        if look.hasShadow, !isCard, look.style != .bubbles {
            label.layer.shadowColor = UIColor.black.cgColor
            label.layer.shadowOffset = CGSize(width: 0, height: 1)
            label.layer.shadowRadius = 2
            label.layer.shadowOpacity = 0.95
        }
        addSubview(label)
        setupAvatar(for: message)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        card.frame = frames.card
        avatar?.frame = frames.avatar
        label.frame = frames.label
    }

    /// Measured once per width; the overlay asks on every layout pass.
    func height(for width: CGFloat) -> CGFloat {
        if framesWidth != width {
            framesWidth = width
            frames = makeFrames(width: width)
            setNeedsLayout()
        }
        return frames.height
    }

    private func setupCard(for message: LiveChatMessage) {
        let isBubble = look.style == .bubbles
        card.isHidden = !isCard && !isBubble
        card.layer.cornerRadius = isBubble ? min(16, lineHeight * 0.7) : 8
        card.backgroundColor = isCard
            ? LiveChatText.cardColor(of: message)
            : look.bubbleColor
        addSubview(card)
    }

    private func setupAvatar(for message: LiveChatMessage) {
        guard let avatar else {
            return
        }
        avatar.maxPixelSize = 96
        avatar.layer.cornerRadius = avatarSide / 2
        avatar.layer.masksToBounds = true
        avatar.setAvatar(url: message.avatarURL, name: message.author)
        addSubview(avatar)
    }

    /// Three arrangements share this: a plain line (picture, then text), a
    /// card with the picture inside it, and a bubble with the picture
    /// beside it.
    private func makeFrames(width: CGFloat) -> Frames {
        let side = avatarSide
        let lead = side > 0 ? side + (look.fontSize * 0.55).rounded() : 0
        let isBubble = look.style == .bubbles
        let hasCard = isCard || isBubble
        let pad = hasCard ? CGSize(width: 10, height: 6) : .zero
        let cardX = isBubble ? lead : 0
        let textX = cardX + pad.width + (isBubble ? 0 : lead)
        let textWidth = max(40, width - textX - pad.width)
        let limit = CGSize(width: textWidth, height: .greatestFiniteMagnitude)
        let fit = label.sizeThatFits(limit)
        // The first line of text sits on the middle of the picture.
        let nudge = isBubble ? 0 : max(0, ((side - lineHeight) / 2).rounded())
        let inner = max(ceil(fit.height) + nudge, isBubble ? 0 : side)
        let cardHeight = inner + pad.height * 2
        let cardWidth = isBubble
            ? min(width - cardX, ceil(fit.width) + pad.width * 2)
            : width - cardX
        var result = Frames()
        result.height = max(cardHeight, side)
        result.card = CGRect(x: cardX, y: 0, width: cardWidth, height: cardHeight)
        let inset = isBubble ? CGPoint.zero : CGPoint(x: pad.width, y: pad.height)
        result.avatar = CGRect(x: inset.x, y: inset.y, width: side, height: side)
        result.label = CGRect(
            x: textX, y: pad.height + nudge, width: textWidth, height: ceil(fit.height)
        )
        return result
    }
}
