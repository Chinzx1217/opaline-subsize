import UIKit

/// Double-tap zones, as in the official app: a quarter of the width on each
/// side seeks, and the half between them toggles playback. Splitting the
/// player 50/50 left the middle to one of the two seek directions, so a
/// double tap had nowhere to mean anything else (#107).
extension VideoPlayerView {
    enum SeekZone {
        case rewind, playPause, forward
    }

    private static let rewindTag = 7_301
    private static let forwardTag = 7_302
    private static let rippleWidthRatio: CGFloat = 0.42
    private static let seekZoneWidthRatio: CGFloat = 0.25

    func seekZone(atX xPosition: CGFloat) -> SeekZone {
        let edge = bounds.width * Self.seekZoneWidthRatio
        if xPosition < edge {
            return .rewind
        }
        if xPosition > bounds.width - edge {
            return .forward
        }
        return .playPause
    }

    /// The lit side with its ripple, arrows and seconds. One view a side
    /// is kept and reused, so a burst of taps adds up without a blink.
    func showSeekRipple(isForward: Bool, text: String) {
        let tag = isForward ? Self.forwardTag : Self.rewindTag
        let otherTag = isForward ? Self.rewindTag : Self.forwardTag
        (viewWithTag(otherTag) as? SeekRippleView)?.dismiss()
        let ripple = viewWithTag(tag) as? SeekRippleView ?? makeSeekRipple(isForward, tag: tag)
        let width = bounds.width * Self.rippleWidthRatio
        ripple.frame = CGRect(
            x: isForward ? bounds.width - width : 0,
            y: 0,
            width: width,
            height: bounds.height
        )
        ripple.layoutIfNeeded()
        ripple.show(text: text, from: convert(extras.tapPoint, to: ripple))
    }

    private func makeSeekRipple(_ isForward: Bool, tag: Int) -> SeekRippleView {
        let ripple = SeekRippleView(isForward: isForward)
        ripple.tag = tag
        insertSubview(ripple, belowSubview: controlsView)
        return ripple
    }
}
