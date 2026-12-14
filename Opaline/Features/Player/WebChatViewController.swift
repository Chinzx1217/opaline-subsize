import UIKit
import WebKit

/// YouTube's own chat page, in a web view: the one way left to write in a
/// live chat, since YouTube takes no chat message from the TV sign-in the
/// app has.
///
/// It is a browser and nothing more. Whoever uses it signs in to Google on
/// Google's page, by hand, and writes in YouTube's own box. The app reads
/// nothing out of the page: no cookie, no token, no text. The sign-in
/// stays in the web view's own store and the native chat knows nothing of
/// it.
///
/// The page is built only when this sheet opens and goes with it: it is a
/// heavy one for an old iPad, and costs nothing while it is closed.
final class WebChatViewController: UIViewController {
    private let videoId: String
    private var webView: WKWebView?
    private let spinner = UIActivityIndicatorView(style: .gray)
    private var crashes = 0

    init(videoId: String) {
        self.videoId = videoId
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not implemented")
    }

    /// In a sheet with a title bar, as the transcript is shown.
    static func sheet(videoId: String) -> UIViewController {
        let page = WebChatViewController(videoId: videoId)
        let sheet = UINavigationController(rootViewController: page)
        sheet.modalPresentationStyle = .formSheet
        return sheet
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "player.liveChat.web.title".localized
        view.backgroundColor = .white
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(closeTapped)
        )
        // After signing in Google may lead anywhere; this leads back.
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "player.liveChat.web.chat".localized,
            style: .plain,
            target: self,
            action: #selector(openChat)
        )
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        webView = web
        pin(web)
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        openChat()
    }

    private func pin(_ web: WKWebView) {
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        let area = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: area.topAnchor),
            web.bottomAnchor.constraint(equalTo: area.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: area.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: area.trailingAnchor)
        ])
    }

    @objc
    private func openChat() {
        let address = "https://www.youtube.com/live_chat?is_popout=1&v=" + videoId
        guard let url = URL(string: address) else {
            return
        }
        webView?.load(URLRequest(url: url))
    }

    @objc
    private func closeTapped() {
        dismiss(animated: true)
    }
}

extension WebChatViewController: WKNavigationDelegate {
    /// Web pages only: a link that would open another app goes nowhere.
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        let scheme = navigationAction.request.url?.scheme?.lowercased() ?? ""
        let isWeb = ["http", "https", "about", "blob", "data"].contains(scheme)
        decisionHandler(isWeb ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation?) {
        spinner.startAnimating()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        spinner.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation?, withError error: Error) {
        spinner.stopAnimating()
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation?,
        withError error: Error
    ) {
        spinner.stopAnimating()
    }

    /// The system closed the page, as it does when memory runs short. It
    /// is loaded again twice; after that the sheet says what happened.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        crashes += 1
        guard crashes > 2 else {
            openChat()
            return
        }
        spinner.stopAnimating()
        let alert = UIAlertController(
            title: nil,
            message: "player.liveChat.web.crashed".localized,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "common.ok".localized, style: .default))
        present(alert, animated: true)
    }
}

extension WebChatViewController: WKUIDelegate {
    /// A link that asks for a new window opens in this one.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}
