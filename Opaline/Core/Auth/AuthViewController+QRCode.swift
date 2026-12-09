import CoreImage
import UIKit

// MARK: - QR code beside the sign-in code

extension AuthViewController {
    private static func qrImage(for text: String) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else {
            return nil
        }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else {
            return nil
        }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let rendered = CIContext().createCGImage(scaled, from: scaled.extent) else {
            return nil
        }
        return UIImage(cgImage: rendered)
    }

    /// The code with a QR code beside it (below it on a phone). Scanned
    /// with another device, it opens the sign-in page with the code
    /// already filled in.
    func makeCodeRow() -> UIView {
        qrView.backgroundColor = .white
        qrView.contentMode = .scaleAspectFit
        qrView.layer.cornerRadius = 8
        qrView.layer.masksToBounds = true
        let hint = UILabel()
        hint.text = "auth.qrHint".localized
        hint.textColor = .lightGray
        hint.font = UIFont.systemFont(ofSize: 12)
        hint.textAlignment = .center
        hint.numberOfLines = 0
        let column = UIStackView(arrangedSubviews: [qrView, hint])
        column.axis = .vertical
        column.alignment = .center
        column.spacing = 8
        column.isHidden = true
        let row = UIStackView(arrangedSubviews: [codeLabel, column])
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        row.axis = isPad ? .horizontal : .vertical
        row.alignment = .center
        row.spacing = isPad ? 32 : 16
        NSLayoutConstraint.activate([
            qrView.widthAnchor.constraint(equalToConstant: 140),
            qrView.heightAnchor.constraint(equalToConstant: 140),
            hint.widthAnchor.constraint(equalToConstant: 170)
        ])
        return row
    }

    /// Shown only while there is a code to scan.
    func updateQRCode() {
        var image: UIImage?
        if let url = verificationURL,
           let code = codeLabel.text, !code.isEmpty,
           var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            var items = components.queryItems ?? []
            items.append(URLQueryItem(name: "user_code", value: code))
            components.queryItems = items
            image = components.url.flatMap { Self.qrImage(for: $0.absoluteString) }
        }
        qrView.image = image
        qrView.superview?.isHidden = image == nil
    }
}
