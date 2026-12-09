import CoreText
import MediaAccessibility
import UIKit

/// What a subtitle line is drawn with.
struct SubtitleAppearance {
    let font: UIFont
    let textColor: UIColor
    let backgroundColor: UIColor
    let edge: SubtitleStyle.Edge
}

/// Subtitle look: the system caption style (Settings → Accessibility →
/// Subtitles & Captioning) by default, or the app's own choices from
/// Settings → Playback.
enum SubtitleStyle {
    enum Edge: Int, CaseIterable {
        case none = 0
        case outline = 1
        case shadow = 2
    }

    static let baseFontSize: CGFloat = 16
    static let sizeChoices: [Double] = [1, 1.5, 2, 2.5, 3]
    static let opacityChoices: [Double] = [0, 0.3, 0.6, 0.8, 1]
    static let colorKeys = [
        "white", "yellow", "green", "cyan", "blue", "magenta", "red", "black"
    ]

    static let fontKeys = ["default", "serif", "mono"]

    private static let colors: [UIColor] = [
        .white, .yellow, .green, .cyan, .blue, .magenta, .red, .black
    ]
    private static let defaults = UserDefaults.standard

    static var followsSystem: Bool {
        get { defaults.object(forKey: "subtitleFollowSystem") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "subtitleFollowSystem") }
    }

    static var isBold: Bool {
        get { defaults.object(forKey: "subtitleBold") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "subtitleBold") }
    }

    static var fontIndex: Int {
        get {
            let stored = defaults.integer(forKey: "subtitleFont")
            return min(max(stored, 0), fontKeys.count - 1)
        }
        set { defaults.set(newValue, forKey: "subtitleFont") }
    }

    private static var ownFont: UIFont {
        let size = baseFontSize * CGFloat(sizeScale)
        let names = isBold
            ? ["", "Georgia-Bold", "Menlo-Bold"]
            : ["", "Georgia", "Menlo-Regular"]
        if fontIndex > 0, let font = UIFont(name: names[fontIndex], size: size) {
            return font
        }
        return UIFont.systemFont(ofSize: size, weight: isBold ? .semibold : .regular)
    }

    static var sizeScale: Double {
        get {
            let stored = defaults.double(forKey: "subtitleSizeScale")
            return stored > 0 ? stored : 1
        }
        set { defaults.set(newValue, forKey: "subtitleSizeScale") }
    }

    static var colorIndex: Int {
        get {
            let stored = defaults.integer(forKey: "subtitleTextColor")
            return min(max(stored, 0), colors.count - 1)
        }
        set { defaults.set(newValue, forKey: "subtitleTextColor") }
    }

    static var backgroundOpacity: Double {
        get { defaults.object(forKey: "subtitleBackgroundOpacity") as? Double ?? 0.6 }
        set { defaults.set(newValue, forKey: "subtitleBackgroundOpacity") }
    }

    static var edge: Edge {
        get { Edge(rawValue: defaults.integer(forKey: "subtitleEdge")) ?? .none }
        set { defaults.set(newValue.rawValue, forKey: "subtitleEdge") }
    }

    static var current: SubtitleAppearance {
        followsSystem ? systemAppearance : ownAppearance
    }

    private static var ownAppearance: SubtitleAppearance {
        SubtitleAppearance(
            font: ownFont,
            textColor: colors[colorIndex],
            backgroundColor: UIColor.black.withAlphaComponent(
                CGFloat(backgroundOpacity)
            ),
            edge: edge
        )
    }

    private static var systemAppearance: SubtitleAppearance {
        let domain = MACaptionAppearanceDomain.user
        let relative = MACaptionAppearanceGetRelativeCharacterSize(domain, nil)
        let size = baseFontSize * min(max(relative, 0.5), 4)
        let descriptor = MACaptionAppearanceCopyFontDescriptorForStyle(
            domain, nil, .default
        )
        .takeRetainedValue()
        let font = CTFontCreateWithFontDescriptor(descriptor, size, nil) as UIFont
        let text = MACaptionAppearanceCopyForegroundColor(domain, nil)
            .takeRetainedValue()
        let back = MACaptionAppearanceCopyBackgroundColor(domain, nil)
            .takeRetainedValue()
        return SubtitleAppearance(
            font: font,
            textColor: UIColor(cgColor: text).withAlphaComponent(
                MACaptionAppearanceGetForegroundOpacity(domain, nil)
            ),
            backgroundColor: UIColor(cgColor: back).withAlphaComponent(
                MACaptionAppearanceGetBackgroundOpacity(domain, nil)
            ),
            edge: systemEdge
        )
    }

    private static var systemEdge: Edge {
        switch MACaptionAppearanceGetTextEdgeStyle(.user, nil) {
        case .uniform:
            return .outline
        case .raised, .depressed, .dropShadow:
            return .shadow
        default:
            return .none
        }
    }

    static func percentTitle(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    static func fontTitle(_ index: Int) -> String {
        ("subtitles.font." + fontKeys[index]).localized
    }

    static func colorTitle(_ index: Int) -> String {
        ("subtitles.color." + colorKeys[index]).localized
    }

    static func edgeTitle(_ edge: Edge) -> String {
        switch edge {
        case .none:
            return "subtitles.edge.none".localized
        case .outline:
            return "subtitles.edge.outline".localized
        case .shadow:
            return "subtitles.edge.shadow".localized
        }
    }
}
