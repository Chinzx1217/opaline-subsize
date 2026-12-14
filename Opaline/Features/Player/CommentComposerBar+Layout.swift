import UIKit

// MARK: - The comment box: its icons, its parts and where they sit

extension CommentComposerBar {
    static func sendIcon() -> UIImage {
        let size = CGSize(width: 24, height: 24)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.black.setFill()
            let plane = UIBezierPath()
            plane.move(to: CGPoint(x: 3.5, y: 4))
            plane.addLine(to: CGPoint(x: 21.5, y: 12))
            plane.addLine(to: CGPoint(x: 3.5, y: 20))
            plane.addLine(to: CGPoint(x: 6.5, y: 13.2))
            plane.addLine(to: CGPoint(x: 14, y: 12))
            plane.addLine(to: CGPoint(x: 6.5, y: 10.8))
            plane.close()
            plane.fill()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    static func closeIcon() -> UIImage {
        let size = CGSize(width: 16, height: 16)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.black.setStroke()
            let cross = UIBezierPath()
            cross.move(to: CGPoint(x: 4, y: 4))
            cross.addLine(to: CGPoint(x: 12, y: 12))
            cross.move(to: CGPoint(x: 12, y: 4))
            cross.addLine(to: CGPoint(x: 4, y: 12))
            cross.lineWidth = 1.8
            cross.lineCapStyle = .round
            cross.stroke()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    func setupField() {
        let font = UIFont.systemFont(ofSize: 16)
        textView.font = font
        textView.backgroundColor = .clear
        textView.isScrollEnabled = false
        textView.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        textView.textContainer.lineFragmentPadding = 0
        textView.autocapitalizationType = .sentences
        textView.delegate = self
        placeholder.font = font
        placeholder.text = "player.comments.placeholder".localized
        placeholder.adjustsFontSizeToFitWidth = true
        placeholder.minimumScaleFactor = 0.7
        field.layer.cornerRadius = Self.minHeight / 2
        field.layer.masksToBounds = true
        avatarView.contentMode = .scaleAspectFill
        avatarView.layer.cornerRadius = Self.minHeight / 2
        avatarView.layer.masksToBounds = true
        sendButton.setImage(Self.sendIcon(), for: .normal)
        sendButton.accessibilityLabel = "player.comments.send".localized
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        sendButton.addTapFeedback()
    }

    func setupReplyRow() {
        replyLabel.font = UIFont.systemFont(ofSize: 13)
        replyClose.setImage(Self.closeIcon(), for: .normal)
        replyClose.addTarget(self, action: #selector(cancelReply), for: .touchUpInside)
        for item in [replyLabel, replyClose] {
            item.translatesAutoresizingMaskIntoConstraints = false
            replyRow.addSubview(item)
        }
        replyRow.isHidden = true
        // Just under required: hidden, the column squeezes the row to nothing.
        let rowHeight = replyRow.heightAnchor.constraint(equalToConstant: 30)
        rowHeight.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            rowHeight,
            replyLabel.leadingAnchor.constraint(equalTo: replyRow.leadingAnchor, constant: 4),
            replyLabel.centerYAnchor.constraint(equalTo: replyRow.centerYAnchor),
            replyLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: replyClose.leadingAnchor, constant: -8
            ),
            replyClose.trailingAnchor.constraint(equalTo: replyRow.trailingAnchor),
            replyClose.centerYAnchor.constraint(equalTo: replyRow.centerYAnchor),
            replyClose.widthAnchor.constraint(equalToConstant: 44),
            replyClose.heightAnchor.constraint(equalToConstant: 30)
        ])
    }

    func setupLayout() {
        let inputRow = UIStackView(arrangedSubviews: [avatarView, field, sendButton])
        inputRow.alignment = .bottom
        inputRow.spacing = 10
        column.axis = .vertical
        column.spacing = 4
        column.addArrangedSubview(replyRow)
        column.addArrangedSubview(inputRow)
        for item in [divider, column] {
            item.translatesAutoresizingMaskIntoConstraints = false
            addSubview(item)
        }
        for item in [textView, placeholder] {
            item.translatesAutoresizingMaskIntoConstraints = false
            field.addSubview(item)
        }
        let height = field.heightAnchor.constraint(equalToConstant: Self.minHeight)
        let bottom = column.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.edge)
        fieldHeight = height
        columnBottom = bottom
        NSLayoutConstraint.activate(fieldConstraints() + [height, bottom])
        NSLayoutConstraint.activate(frameConstraints())
        setupLockButton()
    }

    /// Lies over the field while the box is locked, so that a tap on it
    /// can be answered (the chat offers its web page there).
    private func setupLockButton() {
        lockButton.isHidden = true
        lockButton.translatesAutoresizingMaskIntoConstraints = false
        lockButton.addTarget(self, action: #selector(lockedTapped), for: .touchUpInside)
        field.addSubview(lockButton)
        NSLayoutConstraint.activate([
            lockButton.topAnchor.constraint(equalTo: field.topAnchor),
            lockButton.bottomAnchor.constraint(equalTo: field.bottomAnchor),
            lockButton.leadingAnchor.constraint(equalTo: field.leadingAnchor),
            lockButton.trailingAnchor.constraint(equalTo: field.trailingAnchor)
        ])
    }

    @objc
    private func lockedTapped() {
        onLockedTap?()
    }

    /// How much of this bar's panel the keyboard covers, measured from the
    /// bar's own bottom edge: right in any of the places the panel lives.
    func overlap(ofKeyboardAt frame: CGRect) -> CGFloat {
        guard let window, frame.height > 0 else {
            return 0
        }
        let local = convert(frame, from: window.screen.coordinateSpace)
        return min(max(0, bounds.maxY - local.minY), window.bounds.height)
    }

    private func fieldConstraints() -> [NSLayoutConstraint] {
        let side = Self.minHeight
        return [
            avatarView.widthAnchor.constraint(equalToConstant: side),
            avatarView.heightAnchor.constraint(equalToConstant: side),
            sendButton.widthAnchor.constraint(equalToConstant: 44),
            sendButton.heightAnchor.constraint(equalToConstant: side),
            textView.topAnchor.constraint(equalTo: field.topAnchor),
            textView.bottomAnchor.constraint(equalTo: field.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: field.leadingAnchor, constant: 14),
            textView.trailingAnchor.constraint(equalTo: field.trailingAnchor, constant: -14),
            placeholder.leadingAnchor.constraint(equalTo: textView.leadingAnchor),
            placeholder.trailingAnchor.constraint(equalTo: textView.trailingAnchor),
            placeholder.topAnchor.constraint(equalTo: field.topAnchor),
            placeholder.heightAnchor.constraint(equalToConstant: side)
        ]
    }

    private func frameConstraints() -> [NSLayoutConstraint] {
        let safeArea = safeAreaLayoutGuide
        return [
            divider.topAnchor.constraint(equalTo: topAnchor),
            divider.leadingAnchor.constraint(equalTo: leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: trailingAnchor),
            divider.heightAnchor.constraint(equalToConstant: 0.5),
            column.topAnchor.constraint(equalTo: topAnchor, constant: Self.edge),
            column.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 12),
            column.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -6)
        ]
    }
}
