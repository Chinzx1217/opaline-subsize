import UIKit

/// The chapter breaks of the seek bar: a thin dark gap where each chapter
/// starts. It sits above the played part of the bar, so the bar reads as
/// separate pieces before and after the playhead alike.
final class ChapterGapsView: UIView {
    /// Where the gaps go, as fractions of the bar's width.
    var points: [Double] = [] {
        didSet {
            builtWidth = -1
            setNeedsLayout()
        }
    }

    private var builtWidth: CGFloat = -1

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.width != builtWidth else {
            return
        }
        builtWidth = bounds.width
        subviews.forEach { $0.removeFromSuperview() }
        for point in points where point > 0 && point < 1 {
            let gap = UIView(
                frame: CGRect(
                    x: bounds.width * CGFloat(point) - 1,
                    y: 0,
                    width: 2,
                    height: bounds.height
                )
            )
            gap.backgroundColor = UIColor(white: 0, alpha: 0.9)
            addSubview(gap)
        }
    }
}
