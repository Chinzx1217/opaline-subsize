import AVFoundation
import UIKit

// MARK: - Chapter and quality buttons on the bottom bar

extension VideoPlayerView {
    /// Between the two time labels: the chapter being played (opens the
    /// chapter list) on the left, the quality in use (opens the quality
    /// menu) on the right.
    func setupBadges() {
        styleBadge(chapterButton, action: #selector(chapterTapped))
        styleBadge(qualityButton, action: #selector(qualityTapped))
        chapterButton.titleLabel?.lineBreakMode = .byTruncatingTail
        chapterButton.setContentCompressionResistancePriority(
            .defaultLow, for: .horizontal
        )
        NSLayoutConstraint.activate([
            qualityButton.centerYAnchor.constraint(
                equalTo: durationLabel.centerYAnchor
            ),
            qualityButton.trailingAnchor.constraint(
                equalTo: durationLabel.leadingAnchor, constant: -6
            ),
            chapterButton.centerYAnchor.constraint(
                equalTo: currentTimeLabel.centerYAnchor
            ),
            chapterButton.leadingAnchor.constraint(
                equalTo: currentTimeLabel.trailingAnchor, constant: 6
            ),
            chapterButton.trailingAnchor.constraint(
                lessThanOrEqualTo: qualityButton.leadingAnchor, constant: -6
            )
        ])
    }

    private func styleBadge(_ button: UIButton, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        button.contentEdgeInsets = UIEdgeInsets(top: 8, left: 6, bottom: 8, right: 6)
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
    /// chapter gaps whenever the stream under it changed.
    func updateChapterTitle(at time: Double) {
        if extras.ticksDuration != duration || extras.ticksItem !== player?.currentItem {
            extras.ticksDuration = duration
            extras.ticksItem = player?.currentItem
            refreshSponsorSeekBar()
        }
        let marks = extras.chapterMarks
        guard let chapter = marks.last(where: { $0.start <= time + 0.2 }) ?? marks.first else {
            return
        }
        setBadgeTitle(chapter.title + " ›", on: chapterButton)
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

    /// A thin dark gap on the bar where each chapter starts.
    func chapterTicks() -> [SeekBarSegment] {
        guard duration > 0 else {
            return []
        }
        let color = UIColor.black.withAlphaComponent(0.75)
        return extras.chapterMarks.dropFirst().map {
            let point = $0.start / duration
            return SeekBarSegment(start: point, end: point, color: color)
        }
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
