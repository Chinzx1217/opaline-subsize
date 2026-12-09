import AVFoundation
import UIKit

/// A screen corner the card with buttons can rest in.
struct MiniPlayerCorner {
    let isLeft: Bool
    let isTop: Bool
}

// MARK: - The two extra looks: card with buttons, one-row bar

extension MiniPlayerBar {
    private static func playIcon(isPlaying: Bool, color: UIColor) -> UIImage {
        let size = CGSize(width: 22, height: 22)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            color.setFill()
            guard isPlaying else {
                let path = UIBezierPath()
                path.move(to: CGPoint(x: 6, y: 3))
                path.addLine(to: CGPoint(x: 19, y: 11))
                path.addLine(to: CGPoint(x: 6, y: 19))
                path.close()
                path.fill()
                return
            }
            UIBezierPath(rect: CGRect(x: 5, y: 4, width: 4, height: 14)).fill()
            UIBezierPath(rect: CGRect(x: 13, y: 4, width: 4, height: 14)).fill()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// Card: a third of the width, bottom-right. Bar: the full width.
    func hostConstraints(in host: UIView) -> [NSLayoutConstraint] {
        guard style == .bar else {
            return [
                trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -12),
                widthAnchor.constraint(equalTo: host.widthAnchor, multiplier: 1.0 / 3.0)
            ]
        }
        return [
            leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 8),
            trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -8),
            heightAnchor.constraint(equalToConstant: 60)
        ]
    }

    func activateBarConstraints() {
        NSLayoutConstraint.activate([
            videoContainer.topAnchor.constraint(equalTo: topAnchor),
            videoContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            videoContainer.bottomAnchor.constraint(equalTo: bottomAnchor),
            videoContainer.widthAnchor.constraint(
                equalTo: videoContainer.heightAnchor, multiplier: 16.0 / 9.0
            ),
            infoBar.topAnchor.constraint(equalTo: topAnchor),
            infoBar.leadingAnchor.constraint(equalTo: videoContainer.trailingAnchor),
            infoBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            infoBar.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func installControls() {
        Self.current = self
        guard style != .card else {
            return
        }
        playButton.translatesAutoresizingMaskIntoConstraints = false
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        if style == .bar {
            installBarControls()
        } else {
            installFloatingControls()
        }
        refreshPlayIcon()
    }

    private func installBarControls() {
        titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        titleLabel.numberOfLines = 2
        infoBar.addSubview(playButton)
        NSLayoutConstraint.activate([
            playButton.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor),
            playButton.topAnchor.constraint(equalTo: infoBar.topAnchor),
            playButton.bottomAnchor.constraint(equalTo: infoBar.bottomAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 44)
        ])
    }

    /// The row under the picture holds the buttons in place of the title:
    /// back 10 s, play / pause, forward 10 s, and the close button.
    private func installFloatingControls() {
        titleLabel.isHidden = true
        let row = UIStackView(arrangedSubviews: [backButton, playButton, forwardButton])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.distribution = .fillEqually
        for button in [backButton, forwardButton] {
            button.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .bold)
        }
        backButton.setTitle("−10", for: .normal)
        forwardButton.setTitle("+10", for: .normal)
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        forwardButton.addTarget(self, action: #selector(forwardTapped), for: .touchUpInside)
        infoBar.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: infoBar.leadingAnchor, constant: 4),
            row.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor),
            row.topAnchor.constraint(equalTo: infoBar.topAnchor),
            row.bottomAnchor.constraint(equalTo: infoBar.bottomAnchor)
        ])
        let drag = UIPanGestureRecognizer(target: self, action: #selector(handleDrag(_:)))
        addGestureRecognizer(drag)
    }

    /// Follows the player from outside too: autoplay, the lock screen.
    func observeRate() {
        rateObservation = player?.observe(\.rate) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.refreshPlayIcon()
            }
        }
    }

    func refreshPlayIcon() {
        guard style != .card else {
            return
        }
        let isPlaying = (player?.rate ?? 0) != 0
        let color = ThemeManager.shared.primaryText
        playButton.setImage(Self.playIcon(isPlaying: isPlaying, color: color), for: .normal)
        backButton.setTitleColor(color, for: .normal)
        forwardButton.setTitleColor(color, for: .normal)
    }

    /// Minimising always starts from the bottom-right corner again.
    func resetToHome() -> CGAffineTransform {
        restingTransform = .identity
        return restingTransform
    }

    @objc
    private func playTapped() {
        guard let player else {
            return
        }
        if player.rate == 0 {
            player.play()
        } else {
            onUserPause?()
            player.pause()
        }
        refreshPlayIcon()
    }

    @objc
    private func backTapped() {
        skip(by: -10)
    }

    @objc
    private func forwardTapped() {
        skip(by: 10)
    }

    private func skip(by seconds: Double) {
        guard let player else {
            return
        }
        let step = CMTime(seconds: seconds, preferredTimescale: 600)
        let target = CMTimeAdd(player.currentTime(), step)
        player.seek(
            to: target < .zero ? .zero : target,
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    @objc
    private func handleDrag(_ pan: UIPanGestureRecognizer) {
        guard let host = superview else {
            return
        }
        let move = pan.translation(in: host)
        switch pan.state {
        case .changed:
            transform = CGAffineTransform(
                translationX: restingTransform.tx + move.x,
                y: restingTransform.ty + move.y
            )
        case .ended, .cancelled, .failed:
            settleDrag(in: host, velocity: pan.velocity(in: host))
        default:
            break
        }
    }

    /// Where the card would come to rest if it kept gliding: thrown off
    /// the left, right or bottom edge it closes the player, anywhere else
    /// it springs into the nearest corner.
    private func settleDrag(in host: UIView, velocity: CGPoint) {
        let landing = CGPoint(
            x: frame.midX + velocity.x * 0.18,
            y: frame.midY + velocity.y * 0.18
        )
        let area = host.bounds
        guard !closesIfThrown(velocity: velocity) else {
            return
        }
        let corner = MiniPlayerCorner(
            isLeft: landing.x < area.midX, isTop: landing.y < area.midY
        )
        restingTransform = offset(to: corner, in: host)
        let distance = max(abs(restingTransform.tx - transform.tx), 1)
        UIView.animate(
            withDuration: 0.5,
            delay: 0,
            usingSpringWithDamping: 0.72,
            initialSpringVelocity: min(abs(velocity.x) / distance, 12),
            options: [.allowUserInteraction, .beginFromCurrentState],
            animations: {
                self.transform = self.restingTransform
            },
            completion: nil
        )
    }

    /// The card's constraints put it bottom-right; the other corners are
    /// that place moved left and/or up.
    private func offset(to corner: MiniPlayerCorner, in host: UIView) -> CGAffineTransform {
        let homeMinX = center.x - bounds.width / 2
        let homeMinY = center.y - bounds.height / 2
        let top = host.safeAreaInsets.top + 12
        return CGAffineTransform(
            translationX: corner.isLeft ? 12 - homeMinX : 0,
            y: corner.isTop ? top - homeMinY : 0
        )
    }

    /// Only a push outwards from the edge the card already rests on
    /// closes it: off the bottom from a bottom corner, off the left from a
    /// left corner, off the right from a right one. A drag that merely
    /// travels from one corner to another never does, however fast.
    private func closesIfThrown(velocity: CGPoint) -> Bool {
        let moved = CGPoint(
            x: transform.tx - restingTransform.tx,
            y: transform.ty - restingTransform.ty
        )
        let glide = CGPoint(x: moved.x + velocity.x * 0.18, y: moved.y + velocity.y * 0.18)
        let isLeft = restingTransform.tx < 0
        let isTop = restingTransform.ty < 0
        let limit = CGSize(width: bounds.width * 0.5, height: bounds.height * 0.5)
        var push = CGPoint.zero
        if !isTop, moved.y > 24, glide.y > limit.height, abs(moved.y) > abs(moved.x) {
            push.y = 500
        } else if isLeft, moved.x < -24, glide.x < -limit.width {
            push.x = -500
        } else if !isLeft, moved.x > 24, glide.x > limit.width {
            push.x = 500
        } else {
            return false
        }
        flyOut(by: push)
        return true
    }

    private func flyOut(by push: CGPoint) {
        UIView.animate(
            withDuration: 0.22,
            animations: {
                self.transform = self.transform.translatedBy(x: push.x, y: push.y)
                self.alpha = 0
            },
            completion: { _ in
                self.onClose?()
            }
        )
    }
}
