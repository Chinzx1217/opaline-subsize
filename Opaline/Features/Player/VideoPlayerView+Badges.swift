import AVFoundation
import UIKit

// MARK: - Bottom bar: time / total · chapter ……… quality, fullscreen

extension VideoPlayerView {
    /// Left: "time / total", then the chapter being played (opens the
    /// chapter list). Right: the quality in use (opens the quality menu),
    /// next to the fullscreen button.
    func setupBadges() {
        let slash = UILabel()
        slash.text = "/"
        slash.font = durationLabel.font
        slash.textColor = durationLabel.textColor
        slash.translatesAutoresizingMaskIntoConstraints = false
        controlsView.addSubview(slash)
        extras.slashLabel = slash
        styleBadge(chapterButton, action: #selector(chapterTapped))
        styleBadge(qualityButton, action: #selector(qualityTapped))
        chapterButton.titleLabel?.lineBreakMode = .byTruncatingTail
        chapterButton.setContentCompressionResistancePriority(
            .defaultLow, for: .horizontal
        )
        let row = currentTimeLabel.centerYAnchor
        NSLayoutConstraint.activate([
            slash.centerYAnchor.constraint(equalTo: row),
            slash.leadingAnchor.constraint(
                equalTo: currentTimeLabel.trailingAnchor, constant: 4
            ),
            qualityButton.centerYAnchor.constraint(equalTo: fullscreenButton.centerYAnchor),
            qualityButton.trailingAnchor.constraint(
                equalTo: fullscreenButton.leadingAnchor, constant: -8
            ),
            chapterButton.centerYAnchor.constraint(equalTo: row),
            chapterButton.leadingAnchor.constraint(
                equalTo: durationLabel.trailingAnchor, constant: 2
            ),
            chapterButton.trailingAnchor.constraint(
                lessThanOrEqualTo: qualityButton.leadingAnchor, constant: -8
            )
        ])
    }

    /// The quality as a pill the size of a finger, in the weight of the
    /// buttons around it; it grows with the size chosen for the controls.
    func styleQualityButton() {
        let scale = extras.controlScale
        // A fixed height with the text centred in it, on the fullscreen
        // button's own centre line: nothing is left to the font's metrics.
        let inset = UIEdgeInsets(top: 0, left: 11 * scale, bottom: 0, right: 11 * scale)
        let height = (30 * scale).rounded()
        qualityButton.titleLabel?.font = UIFont.systemFont(ofSize: 13 * scale, weight: .bold)
        qualityButton.backgroundColor = UIColor.white.withAlphaComponent(0.2)
        qualityButton.layer.cornerRadius = 7 * scale
        qualityButton.contentEdgeInsets = inset
        qualityButton.contentVerticalAlignment = .center
        qualityButton.invalidateIntrinsicContentSize()
        if let minimum = extras.qualityMinWidth {
            minimum.constant = 56 * scale
            extras.qualityHeight?.constant = height
            return
        }
        let minimum = qualityButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 56)
        let fixed = qualityButton.heightAnchor.constraint(equalToConstant: height)
        NSLayoutConstraint.activate([minimum, fixed])
        extras.qualityMinWidth = minimum
        extras.qualityHeight = fixed
    }

    private func styleBadge(_ button: UIButton, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 6, bottom: 10, right: 6)
        button.isHidden = true
        button.addTarget(self, action: action, for: .touchUpInside)
        controlsView.addSubview(button)
    }

    func setChapters(_ chapters: [VideoChapter]) {
        extras.chapterMarks = chapters
        extras.ticksDuration = -1
        chapterButton.isHidden = chapters.isEmpty
        guard chapters.isEmpty else {
            return
        }
        subviews
            .filter { $0 is ChapterPanelView }
            .forEach { $0.removeFromSuperview() }
    }

    /// Keeps the button on the chapter being played, and redraws the bar's
    /// chapter gaps once the length of the video is known.
    func updateChapterTitle(at time: Double) {
        if extras.ticksDuration != duration {
            extras.ticksDuration = duration
            seekBar.gapsView.points = chapterPoints()
        }
        let marks = extras.chapterMarks
        guard let chapter = marks.last(where: { $0.start <= time + 0.2 }) ?? marks.first else {
            return
        }
        setBadgeTitle("·  " + chapter.title + " ›", on: chapterButton)
    }

    func setQualityTitle(_ title: String?) {
        qualityButton.isHidden = title == nil
        if let title {
            setBadgeTitle(title, on: qualityButton)
        }
    }

    private func setBadgeTitle(_ title: String, on button: UIButton) {
        guard button.title(for: .normal) != title else {
            return
        }
        UIView.performWithoutAnimation {
            button.setTitle(title, for: .normal)
            button.layoutIfNeeded()
        }
    }

    /// Where each chapter after the first starts, as a fraction of the bar.
    private func chapterPoints() -> [Double] {
        guard duration > 0 else {
            return []
        }
        return extras.chapterMarks.dropFirst().map { $0.start / duration }
    }

    @objc
    private func chapterTapped() {
        onChapterTapped?()
        scheduleAutoHide()
    }

    @objc
    private func qualityTapped() {
        onQualityTapped?()
        scheduleAutoHide()
    }
}
