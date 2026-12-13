import UIKit

/// What a tap on a comment's action row asks for.
enum CommentUserAction {
    case like, dislike, reply
}

/// Votes sent from this device, by comment id, so a reused row shows the
/// thumb it was given. The list is read signed out, so YouTube never says.
enum CommentVoteStore {
    static var votes: [String: CommentVote] = [:]
}

/// Text size of the comments list: larger while the panel fills the screen.
enum CommentTextScale {
    static var current: CGFloat = 1
}

/// Like (with its count), dislike and reply under a comment. In the page's
/// one-row preview it is only the like count, as before.
final class CommentActionRow: UIView {
    var onAction: ((CommentUserAction) -> Void)?

    private let stack = UIStackView()
    private let likeButton = UIButton(type: .custom)
    private let dislikeButton = UIButton(type: .custom)
    private let replyButton = UIButton(type: .custom)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    private static func icon(_ name: String) -> UIImage? {
        guard let image = UIImage(named: name) else {
            return nil
        }
        let size = CGSize(width: 15, height: 15)
        return UIGraphicsImageRenderer(size: size)
            .image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            .withRenderingMode(.alwaysTemplate)
    }

    /// Hidden entirely when there is nothing to show (a preview of a
    /// comment with no likes); the caller swaps its bottom edge then.
    func configure(likeCount: String?, vote: CommentVote?, showsActions: Bool) {
        let theme = ThemeManager.shared
        let font = UIFont.systemFont(ofSize: 12 * CommentTextScale.current)
        let liked = vote == .like
        let disliked = vote == .dislike
        likeButton.setTitle(likeCount.map { " " + $0 }, for: .normal)
        likeButton.tintColor = liked ? theme.accent : theme.secondaryText
        dislikeButton.tintColor = disliked ? theme.accent : theme.secondaryText
        for button in [likeButton, dislikeButton, replyButton] {
            button.titleLabel?.font = font
            button.setTitleColor(button.tintColor, for: .normal)
        }
        replyButton.setTitleColor(theme.secondaryText, for: .normal)
        likeButton.isUserInteractionEnabled = showsActions
        dislikeButton.isHidden = !showsActions
        replyButton.isHidden = !showsActions
    }

    private func setup() {
        likeButton.setImage(Self.icon("icon_thumb_up"), for: .normal)
        dislikeButton.setImage(Self.icon("icon_thumb_down"), for: .normal)
        replyButton.setTitle("player.comments.reply".localized, for: .normal)
        likeButton.addTarget(self, action: #selector(likeTapped), for: .touchUpInside)
        dislikeButton.addTarget(self, action: #selector(dislikeTapped), for: .touchUpInside)
        replyButton.addTarget(self, action: #selector(replyTapped), for: .touchUpInside)
        for button in [likeButton, dislikeButton, replyButton] {
            button.contentEdgeInsets = UIEdgeInsets(top: 4, left: 0, bottom: 4, right: 4)
            button.addTapFeedback()
            stack.addArrangedSubview(button)
        }
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor)
        ])
    }

    @objc
    private func likeTapped() {
        onAction?(.like)
    }

    @objc
    private func dislikeTapped() {
        onAction?(.dislike)
    }

    @objc
    private func replyTapped() {
        onAction?(.reply)
    }
}
