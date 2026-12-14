import UIKit

/// The box a comment or a reply is written in, docked under the comments
/// list as in YouTube's own app: the user's picture, a field that grows
/// with the text, and the send button. It rises with the keyboard wherever
/// the panel is shown — under the player, in the sidebar, or beside a
/// fullscreen video.
final class CommentComposerBar: UIView {
    static let minHeight: CGFloat = 36
    private static let maxHeight: CGFloat = 118
    static let edge: CGFloat = 8

    /// The text and, for a reply, the comment it answers. The owner calls
    /// `finishSending` when YouTube has answered.
    var onSend: ((String, Comment?) -> Void)?
    /// Asked before the keyboard comes up; false keeps it down.
    var canBegin: (() -> Bool)?
    /// A chat is written in line after line: the keyboard stays up.
    var keepsKeyboard = false

    let divider = UIView()
    let column = UIStackView()
    let replyRow = UIView()
    let replyLabel = UILabel()
    let replyClose = UIButton(type: .system)
    let avatarView = UIImageView()
    let field = UIView()
    let textView = UITextView()
    let placeholder = UILabel()
    let sendButton = UIButton(type: .system)
    private var replyTarget: Comment?
    private var isSending = false
    private var keyboardOverlap: CGFloat = 0
    var fieldHeight: NSLayoutConstraint?
    var columnBottom: NSLayoutConstraint?

    private var trimmedText: String {
        textView.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init() {
        super.init(frame: .zero)
        setupField()
        setupReplyRow()
        setupLayout()
        applyTheme(ThemeManager.shared)
        refresh()
        observe()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        updateBottom(duration: 0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        fitField()
    }

    // MARK: - What the comments list asks for

    /// A new comment on the video.
    func beginComment() {
        setReplyTarget(nil)
        textView.becomeFirstResponder()
    }

    /// A reply; one to a reply starts by naming who it answers, as
    /// YouTube does.
    func beginReply(to comment: Comment) {
        setReplyTarget(comment)
        if comment.id.contains("."), trimmedText.isEmpty {
            let name = comment.authorName
            textView.text = (name.hasPrefix("@") ? name : "@" + name) + " "
            refresh()
        }
        textView.becomeFirstResponder()
    }

    /// Posted: the box empties. Not posted: the text stays to try again.
    func finishSending(posted: Bool) {
        isSending = false
        if posted {
            textView.text = ""
            setReplyTarget(nil)
        }
        refresh()
    }

    /// Another video: nothing half-written carries over.
    func reset() {
        isSending = false
        textView.text = ""
        setReplyTarget(nil)
        textView.resignFirstResponder()
        refresh()
    }

    /// A box that cannot be written in says why where its hint would be
    /// (the chat of a replay, a chat for members only); with no reason it
    /// shows `hint` and takes text.
    func setLocked(reason: String?, hint: String) {
        let isLocked = reason != nil
        placeholder.text = reason ?? hint
        textView.isEditable = !isLocked
        avatarView.alpha = isLocked ? 0.4 : 1
        if isLocked {
            textView.text = ""
            textView.resignFirstResponder()
        }
        refresh()
    }

    func applyTheme(_ theme: ThemeManager) {
        backgroundColor = theme.surface
        divider.backgroundColor = theme.separator
        field.backgroundColor = theme.primaryText.withAlphaComponent(0.08)
        textView.textColor = theme.primaryText
        textView.tintColor = theme.accent
        textView.keyboardAppearance = theme.isDark ? .dark : .default
        placeholder.textColor = theme.secondaryText
        replyLabel.textColor = theme.secondaryText
        replyClose.tintColor = theme.secondaryText
        sendButton.tintColor = theme.accent
        refreshAvatar()
    }

    private func observe() {
        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(keyboardChanged(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(keyboardChanged(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(refreshAvatar),
            name: UserProfileStore.didUpdateNotification,
            object: nil
        )
    }

    // MARK: - State

    private func setReplyTarget(_ comment: Comment?) {
        replyTarget = comment
        replyRow.isHidden = comment == nil
        replyLabel.text = comment.map { "player.comments.replyTo".localized(with: $0.authorName) }
    }

    /// Placeholder, send button and height all follow the text.
    private func refresh() {
        placeholder.isHidden = !textView.text.isEmpty
        sendButton.isEnabled = !isSending && !trimmedText.isEmpty
        fitField()
    }

    /// One line to start with, growing to a few; beyond that it scrolls.
    private func fitField() {
        let width = textView.bounds.width
        guard width > 0, let fieldHeight else {
            return
        }
        let limit = CGSize(width: width, height: .greatestFiniteMagnitude)
        let wanted = ceil(textView.sizeThatFits(limit).height)
        let height = min(max(wanted, Self.minHeight), Self.maxHeight)
        let scrolls = wanted > Self.maxHeight
        if textView.isScrollEnabled != scrolls {
            textView.isScrollEnabled = scrolls
        }
        if fieldHeight.constant != height {
            fieldHeight.constant = height
        }
    }

    /// The bar reaches the bottom of its panel; what is in it stays above
    /// the keyboard, or above the home indicator while there is none.
    private func updateBottom(duration: Double) {
        let lift = max(keyboardOverlap, safeAreaInsets.bottom)
        let constant = -(Self.edge + lift)
        guard let columnBottom, columnBottom.constant != constant else {
            return
        }
        columnBottom.constant = constant
        guard duration > 0, window != nil else {
            return
        }
        UIView.animate(withDuration: duration) {
            self.superview?.layoutIfNeeded()
        }
    }

    /// How much of this bar's panel the keyboard covers, measured from the
    /// bar's own bottom edge: right in any of the places the panel lives.
    private func overlap(ofKeyboardAt frame: CGRect) -> CGFloat {
        guard let window, frame.height > 0 else {
            return 0
        }
        let local = convert(frame, from: window.screen.coordinateSpace)
        return min(max(0, bounds.maxY - local.minY), window.bounds.height)
    }

    @objc
    private func refreshAvatar() {
        let name = UserProfileStore.shared.displayName ?? "player.comments.you".localized
        avatarView.image = UserProfileStore.shared.avatarImage ?? MonogramAvatar.image(for: name)
    }

    @objc
    private func keyboardChanged(_ note: Notification) {
        let info = note.userInfo
        let frame = info?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero
        let isHiding = note.name == UIResponder.keyboardWillHideNotification
        keyboardOverlap = isHiding ? 0 : overlap(ofKeyboardAt: frame)
        let duration = info?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double
        updateBottom(duration: duration ?? 0.25)
    }

    @objc
    func cancelReply() {
        setReplyTarget(nil)
    }

    @objc
    func sendTapped() {
        let text = trimmedText
        guard !text.isEmpty, !isSending else {
            return
        }
        isSending = true
        refresh()
        if !keepsKeyboard {
            textView.resignFirstResponder()
        }
        onSend?(text, replyTarget)
    }
}

extension CommentComposerBar: UITextViewDelegate {
    func textViewShouldBeginEditing(_ textView: UITextView) -> Bool {
        canBegin?() ?? true
    }

    func textViewDidChange(_ textView: UITextView) {
        refresh()
    }
}
