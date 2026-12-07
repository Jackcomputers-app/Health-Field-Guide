import UIKit

extension UIViewController {
    /// Shows a simple alert with an OK button. Always runs on the main thread.
    @MainActor
    func presentAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

extension String {
    /// The API's section text is HTML ("<p>...</p><ul><li>...</li></ul>").
    /// This turns it into styled text a UILabel can show.
    @MainActor
    func htmlAttributedString(textStyle: UIFont.TextStyle = .body) -> NSAttributedString {
        let font = UIFont.preferredFont(forTextStyle: textStyle)
        let styledHTML = "<style>body { font-family: -apple-system; font-size: \(font.pointSize)px; }</style>" + self

        guard let data = styledHTML.data(using: .utf8),
              let attributed = try? NSMutableAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.html,
                          .characterEncoding: String.Encoding.utf8.rawValue],
                documentAttributes: nil) else {
            return NSAttributedString(string: strippingHTMLTags)
        }

        // Use the system label color so the text is readable in Dark Mode.
        attributed.addAttribute(.foregroundColor,
                                value: UIColor.label,
                                range: NSRange(location: 0, length: attributed.length))

        // Remove trailing blank lines the HTML importer adds.
        while attributed.string.hasSuffix("\n") {
            attributed.deleteCharacters(in: NSRange(location: attributed.length - 1, length: 1))
        }
        return attributed
    }

    var strippingHTMLTags: String {
        replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
