import UIKit

/// The chat as 弹幕: its messages fly from right to left across the upper
/// part of a fullscreen picture, each in a lane of its own.
///
/// Made for a slow iPad: a message is drawn once into a picture and that
/// picture is moved by Core Animation — no layout, and no code at all,
/// runs while it flies. A message takes a lane whose last one has fully
/// come in, or it is not shown: nothing ever lies on top of anything.
/// Every message moves at the same speed, so none catches another up.
///
/// It takes no touches: the player under it works as if it were not there.
final class DanmakuView: UIView {
    /// Points a second, the same for every message.
    private static let speed: CGFloat = 110
    private static let maxOnScreen = 24
    private static let maxLanes = 8
    /// Messages wait this long at most for a lane; a burst is thinned out
    /// rather than queued up.
    private static let maxWaiting = 12
    private static let maxWait: TimeInterval = 4
    private static let perPulse = 2
    /// The room between two messages in a lane.
    private static let gap: CGFloat = 40
    /// No pulse for this long: the video stands still, and so does this.
    private static let idleLimit: TimeInterval = 0.9

    /// Flying: fullscreen, the chat on, this mode chosen.
    var isActive = false {
        didSet {
            guard isActive != oldValue else {
                return
            }
            isHidden = !isActive
            clear()
        }
    }

    private var waiting: [(message: LiveChatMessage, since: Date)] = []
    /// When each lane's last message is clear of the right edge, in this
    /// layer's own time (which stops with the video).
    private var laneFreeAt: [CFTimeInterval] = []
    private var isFrozen = false
    private var freezeWork: DispatchWorkItem?
    private var signature = ""
    private var fontSize: CGFloat = 20
    private var topInset: CGFloat = 86

    private var localTime: CFTimeInterval {
        layer.convertTime(CACurrentMediaTime(), from: nil)
    }

    private var laneHeight: CGFloat {
        (fontSize * 1.6).rounded()
    }

    init() {
        super.init(frame: .zero)
        isHidden = true
        isUserInteractionEnabled = false
        clipsToBounds = true
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    /// Over the picture and under the controls; called on the player's
    /// ticks, so it follows a rebuilt player and a changed setting.
    func place(in playerView: VideoPlayerView) {
        if superview !== playerView {
            removeFromSuperview()
            playerView.insertSubview(self, belowSubview: playerView.controlsView)
        }
        if frame != playerView.bounds {
            frame = playerView.bounds
        }
        let current = LiveChatOptions.signature
        if signature != current {
            signature = current
            fontSize = (LiveChatOptions.fontSize * 1.15).rounded()
            clear()
        }
        // Under the title and the clock, as the list is.
        let scale = playerView.extras.controlScale
        topInset = playerView.safeAreaInsets.top + (28 + 58 * scale).rounded()
    }

    /// New messages of the chat. They are only taken while the video
    /// plays; what cannot fly soon is dropped.
    func add(_ messages: [LiveChatMessage]) {
        guard isActive, !isFrozen, !messages.isEmpty else {
            return
        }
        let now = Date()
        for message in messages {
            waiting.append((message: message, since: now))
        }
        let extra = waiting.count - Self.maxWaiting
        if extra > 0 {
            waiting.removeFirst(extra)
        }
    }

    /// Runs a few times a second while the video plays. Without it — a
    /// pause, a stall — everything stands still where it is.
    func pulse() {
        guard isActive else {
            return
        }
        setFrozen(false)
        freezeWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.setFrozen(true)
        }
        freezeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.idleLimit, execute: work)
        launchWaiting()
    }

    /// A seek, the way out of fullscreen, another video: nothing stays.
    func clear() {
        freezeWork?.cancel()
        freezeWork = nil
        waiting = []
        laneFreeAt = []
        layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        setFrozen(false)
    }

    private func launchWaiting() {
        let limit = Date().addingTimeInterval(-Self.maxWait)
        waiting.removeAll { $0.since < limit }
        guard !waiting.isEmpty, bounds.width > 0 else {
            return
        }
        let room = bounds.height * 0.5 - topInset
        let lanes = min(Self.maxLanes, max(1, Int(room / laneHeight)))
        if laneFreeAt.count != lanes {
            laneFreeAt = Array(repeating: 0, count: lanes)
        }
        let now = localTime
        var launched = 0
        while launched < Self.perPulse, !waiting.isEmpty,
              (layer.sublayers?.count ?? 0) < Self.maxOnScreen,
              let lane = laneFreeAt.firstIndex(where: { $0 <= now }) {
            launch(waiting.removeFirst().message, lane: lane, now: now)
            launched += 1
        }
    }

    private func launch(_ message: LiveChatMessage, lane: Int, now: CFTimeInterval) {
        let maxWidth = bounds.width * 0.8
        guard let image = DanmakuText.image(for: message, fontSize: fontSize, maxWidth: maxWidth),
              let picture = image.cgImage
        else {
            return
        }
        let size = image.size
        let item = CALayer()
        item.contents = picture
        item.contentsScale = image.scale
        item.bounds = CGRect(origin: .zero, size: size)
        // Where it ends up, out of sight: an animation that is taken away
        // (the app in the background) leaves nothing standing on screen.
        let end = -size.width / 2
        item.position = CGPoint(x: end, y: topInset + (CGFloat(lane) + 0.5) * laneHeight)
        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = bounds.width + size.width / 2
        move.toValue = end
        move.duration = CFTimeInterval((bounds.width + size.width) / Self.speed)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak item] in
            item?.removeFromSuperlayer()
        }
        layer.addSublayer(item)
        item.add(move, forKey: "fly")
        CATransaction.commit()
        laneFreeAt[lane] = now + CFTimeInterval((size.width + Self.gap) / Self.speed)
    }

    /// Stops and restarts this layer's clock, and with it every message.
    private func setFrozen(_ frozen: Bool) {
        guard frozen != isFrozen else {
            return
        }
        isFrozen = frozen
        if frozen {
            let stoppedAt = localTime
            layer.speed = 0
            layer.timeOffset = stoppedAt
            waiting = []
        } else {
            let stoppedAt = layer.timeOffset
            layer.speed = 1
            layer.timeOffset = 0
            layer.beginTime = 0
            layer.beginTime = localTime - stoppedAt
        }
    }
}
