import AVFoundation
import UIKit

// MARK: - The two extra looks: card with buttons, one-row bar

extension MiniPlayerBar {
    /// Where the dragged card was last left, so the next video's card
    /// opens in the same place.
    private static var lastOffset = CGPoint.zero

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

    private func installFloatingControls() {
        let row = UIStackView(arrangedSubviews: [backButton, playButton, forwardButton])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.distribution = .fillEqually
        row.spacing = 6
        for button in [backButton, playButton, forwardButton] {
            button.backgroundColor = UIColor.black.withAlphaComponent(0.5)
            button.layer.cornerRadius = 8
            button.setTitleColor(.white, for: .normal)
            button.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
        }
        backButton.setTitle("−10", for: .normal)
        forwardButton.setTitle("+10", for: .normal)
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        forwardButton.addTarget(self, action: #selector(forwardTapped), for: .touchUpInside)
        videoContainer.addSubview(row)
        NSLayoutConstraint.activate([
            row.centerXAnchor.constraint(equalTo: videoContainer.centerXAnchor),
            row.centerYAnchor.constraint(equalTo: videoContainer.centerYAnchor),
            row.widthAnchor.constraint(equalTo: videoContainer.widthAnchor, multiplier: 0.8),
            row.heightAnchor.constraint(equalToConstant: 40)
        ])
        let drag = UIPanGestureRecognizer(target: self, action: #selector(handleDrag(_:)))
        addGestureRecognizer(drag)
        restingTransform = CGAffineTransform(
            translationX: Self.lastOffset.x, y: Self.lastOffset.y
        )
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
        let color = style == .bar ? ThemeManager.shared.primaryText : UIColor.white
        playButton.setImage(Self.playIcon(isPlaying: isPlaying, color: color), for: .normal)
    }

    /// Where the card rests, pulled back inside the screen if a rotation
    /// left the stored place outside it.
    func clampedResting() -> CGAffineTransform {
        guard style == .floating, let host = superview else {
            return .identity
        }
        let minX = center.x - bounds.width / 2
        let minY = center.y - bounds.height / 2
        let top = host.safeAreaInsets.top + 8
        let offsetX = min(0, max(8 - minX, restingTransform.tx))
        let offsetY = min(0, max(top - minY, restingTransform.ty))
        restingTransform = CGAffineTransform(translationX: offsetX, y: offsetY)
        Self.lastOffset = CGPoint(x: offsetX, y: offsetY)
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
            settleDrag(velocity: pan.velocity(in: host))
        default:
            break
        }
    }

    /// Pushed past the right, left or bottom edge the card is thrown away
    /// (closes the player); anywhere else it stays where it was dropped.
    private func settleDrag(velocity: CGPoint) {
        let minX = center.x - bounds.width / 2 + transform.tx
        let pastRight = transform.tx > 50 || (transform.tx > 8 && velocity.x > 700)
        let pastBottom = transform.ty > 50 || (transform.ty > 8 && velocity.y > 700)
        let pastLeft = minX < -42 || (minX < 0 && velocity.x < -700)
        guard pastRight || pastBottom || pastLeft else {
            restingTransform = transform
            let resting = clampedResting()
            UIView.animate(withDuration: 0.2) {
                self.transform = resting
            }
            return
        }
        let flight = CGPoint(
            x: pastRight ? 400 : (pastLeft ? -400 : 0),
            y: pastBottom ? 400 : 0
        )
        UIView.animate(
            withDuration: 0.2,
            animations: {
                self.transform = self.transform.translatedBy(x: flight.x, y: flight.y)
                self.alpha = 0
            },
            completion: { _ in
                self.onClose?()
            }
        )
    }
}
