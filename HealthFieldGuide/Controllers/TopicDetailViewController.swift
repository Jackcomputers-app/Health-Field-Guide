import UIKit
import SafariServices

class TopicDetailViewController: UIViewController {

    @IBOutlet weak var scrollView: UIScrollView!
    @IBOutlet weak var headerImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var categoriesLabel: UILabel!
    @IBOutlet weak var personalNotesLabel: UILabel!
    @IBOutlet weak var saveButton: UIButton!
    @IBOutlet weak var shareButton: UIButton!
    @IBOutlet weak var sectionsStackView: UIStackView!
    @IBOutlet weak var editBarButton: UIBarButtonItem!

    var topic: HealthTopic!

    private var isSaved: Bool {
        CollectionStore.shared.contains(topic)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        headerImageView.layer.cornerRadius = 14
        headerImageView.clipsToBounds = true
        titleLabel.font = UIFont.preferredFont(forTextStyle: .title1).bold()

        var shareConfig = UIButton.Configuration.tinted()
        shareConfig.title = "Share"
        shareConfig.image = UIImage(systemName: "square.and.arrow.up")
        shareConfig.imagePadding = 6
        shareButton.configuration = shareConfig

        updateUI()
        loadHeaderImage()
        buildSections()

        // Topics from the A–Z list only have a title, so download the full article.
        if topic.sectionList == nil && !topic.id.hasPrefix("sample") {
            loadFullTopic()
        }
    }

    private func loadFullTopic() {
        sectionsStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.startAnimating()
        sectionsStackView.addArrangedSubview(spinner)

        Task {
            do {
                guard var fullTopic = try await NetworkController.shared.fetchTopic(id: topic.id) else {
                    buildSections()
                    return
                }
                // Keep the user's own notes, rating, photo and highlights.
                fullTopic.userNotes = topic.userNotes
                fullTopic.isFavorite = topic.isFavorite
                fullTopic.rating = topic.rating
                fullTopic.customImageFilename = topic.customImageFilename
                fullTopic.highlights = topic.highlights
                topic = fullTopic

                if isSaved { CollectionStore.shared.update(fullTopic) }   // Upgrade the saved copy too

                updateUI()
                loadHeaderImage()
                buildSections()
            } catch {
                buildSections()
                presentAlert(title: "Couldn't Load Article", message: error.localizedDescription)
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Pick up any changes made elsewhere (e.g. deleted from My Collection).
        if let saved = CollectionStore.shared.item(withID: topic.id) {
            topic = saved
        }
        updateUI()
    }

    // MARK: - UI

    private func updateUI() {
        titleLabel.text = topic.title

        var details: [String] = []
        if let categories = topic.categories, !categories.isEmpty { details.append(categories) }
        if let date = topic.lastUpdatedDate {
            details.append("Updated \(date.formatted(date: .abbreviated, time: .omitted))")
        }
        categoriesLabel.text = details.joined(separator: "\n")

        // Save button
        var saveConfig = UIButton.Configuration.filled()
        saveConfig.imagePadding = 6
        if isSaved {
            saveConfig.title = "Saved"
            saveConfig.image = UIImage(systemName: "checkmark.circle.fill")
        } else {
            saveConfig.title = "Save to Collection"
            saveConfig.image = UIImage(systemName: "plus.circle.fill")
        }
        saveButton.configuration = saveConfig
        saveButton.isEnabled = !isSaved
        editBarButton.isEnabled = isSaved

        // The user's own notes, rating and favorite
        if isSaved {
            var lines = ["My rating: \(topic.ratingStars)"]
            if topic.isFavorite { lines.append("♥ Favorite") }
            if let notes = topic.userNotes, !notes.isEmpty { lines.append("My notes: \(notes)") }
            personalNotesLabel.text = lines.joined(separator: "\n")
            personalNotesLabel.isHidden = false
        } else {
            personalNotesLabel.isHidden = true
        }
    }

    private func loadHeaderImage() {
        // Allow the user to upload an API image.
        if let filename = topic.customImageFilename,
           let photo = CollectionStore.shared.loadImage(named: filename) {
            headerImageView.image = photo
            headerImageView.isHidden = false
            return
        }

        guard let url = topic.imageURL else {
            headerImageView.isHidden = true
            return
        }

        headerImageView.accessibilityLabel = topic.imageAlt
        headerImageView.isHidden = false
        headerImageView.alpha = 0
        Task {
            do {
                let image = try await NetworkController.shared.fetchImage(from: url)
                headerImageView.image = image
                UIView.animate(withDuration: 0.4) { self.headerImageView.alpha = 1 }
            } catch {
                UIView.animate(withDuration: 0.25) { self.headerImageView.isHidden = true }
            }
        }
    }

    private func buildSections() {
        sectionsStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (index, section) in topic.sections.enumerated() {
            if let heading = section.title, !heading.isEmpty {
                let headingLabel = UILabel()
                headingLabel.numberOfLines = 0
                headingLabel.font = UIFont.preferredFont(forTextStyle: .title3).bold()
                headingLabel.adjustsFontForContentSizeCategory = true
                headingLabel.text = heading
                sectionsStackView.addArrangedSubview(headingLabel)
            }
            if let content = section.content, !content.isEmpty {
                let bodyTextView = makeSelectableTextView(html: content, sectionIndex: index)
                sectionsStackView.addArrangedSubview(bodyTextView)
            }
        }

        if topic.sections.isEmpty {
            let label = UILabel()
            label.numberOfLines = 0
            label.textColor = .secondaryLabel
            label.text = "No article text was included. Use Share to open the full topic on health.gov."
            sectionsStackView.addArrangedSubview(label)
        }

        if !topic.relatedItems.isEmpty {
            let relatedLabel = UILabel()
            relatedLabel.numberOfLines = 0
            relatedLabel.textColor = .secondaryLabel
            let titles = topic.relatedItems.compactMap(\.title).map { "• \($0)" }
            relatedLabel.text = "Related topics\n" + titles.joined(separator: "\n")
            sectionsStackView.addArrangedSubview(relatedLabel)
        }
    }

private func makeSelectableTextView(html: String, sectionIndex: Int) -> UITextView {
    let textView = UITextView()
    textView.isEditable = false
    textView.isSelectable = true
    textView.isScrollEnabled = false
    textView.backgroundColor = .clear
    textView.textContainerInset = .zero
    textView.textContainer.lineFragmentPadding = 0
    textView.tag = sectionIndex
    textView.delegate = self
    textView.linkTextAttributes = [:]

    let text = NSMutableAttributedString(attributedString: html.htmlAttributedString())
    let plain = text.string as NSString

    // Make the article's real web links blue and underlined.
    text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, range, _ in
        guard value != nil else { return }
        text.addAttributes([
            .foregroundColor: UIColor.systemBlue,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ], range: range)
    }

    for highlight in topic.highlights where highlight.sectionIndex == sectionIndex {
        let range = plain.range(of: highlight.quote)
        guard range.location != NSNotFound else { continue }
        text.addAttributes([
            .backgroundColor: UIColor.systemYellow.withAlphaComponent(0.45),
            .link: URL(string: "highlight://\(highlight.id.uuidString)")!
        ], range: range)
    }
    textView.attributedText = text
    return textView
}

private func promptForNote(quote: String, sectionIndex: Int, existing: TopicHighlight? = nil) {
    let alert = UIAlertController(title: existing == nil ? "Add a Note" : "Edit Note",
                                  message: "\u{201C}\(quote)\u{201D}", preferredStyle: .alert)
    alert.addTextField { field in
        field.placeholder = "Your note"
        field.text = existing?.note
    }
    alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
    alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
        guard let self else { return }
        let note = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let existing, let i = self.topic.highlights.firstIndex(where: { $0.id == existing.id }) {
            self.topic.highlights[i].note = note
        } else {
            self.topic.highlights.append(TopicHighlight(sectionIndex: sectionIndex, quote: quote, note: note))
        }
        self.saveHighlightChanges()
    })
    present(alert, animated: true)
}

private func showHighlight(_ highlight: TopicHighlight) {
    let message = "\u{201C}\(highlight.quote)\u{201D}\n\n" + (highlight.note.isEmpty ? "(No note)" : highlight.note)
    let alert = UIAlertController(title: "My Note", message: message, preferredStyle: .actionSheet)
    alert.addAction(UIAlertAction(title: "Edit Note", style: .default) { [weak self] _ in
        self?.promptForNote(quote: highlight.quote, sectionIndex: highlight.sectionIndex, existing: highlight)
    })
    alert.addAction(UIAlertAction(title: "Remove Highlight", style: .destructive) { [weak self] _ in
        self?.topic.highlights.removeAll { $0.id == highlight.id }
        self?.saveHighlightChanges()
    })
    alert.addAction(UIAlertAction(title: "Done", style: .cancel))
    alert.popoverPresentationController?.sourceView = view
    present(alert, animated: true)
}

private func saveHighlightChanges() {
    if isSaved { CollectionStore.shared.update(topic) } else { CollectionStore.shared.add(topic) }
    updateUI()
    buildSections()
}

    // MARK: - Actions

    @IBAction func saveTapped(_ sender: UIButton) {
        CollectionStore.shared.add(topic)
        updateUI()

        // Small animantion
        UIView.animate(withDuration: 0.12, animations: {
            sender.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
        }, completion: { _ in
            UIView.animate(withDuration: 0.12) { sender.transform = .identity }
        })

        let alert = UIAlertController(title: "Saved to My Collection",
                                      message: "Add your own notes, rating, or photo?",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Later", style: .cancel))
        alert.addAction(UIAlertAction(title: "Add Notes", style: .default) { _ in
            self.performSegue(withIdentifier: "editTopic", sender: self)
        })
        present(alert, animated: true)
    }

    @IBAction func shareTapped(_ sender: UIButton) {
        var items: [Any] = ["\(topic.title) (from MyHealthfinder)"]
        if let url = topic.webURL { items.append(url) }
        if let notes = topic.userNotes, !notes.isEmpty { items.append("My notes: \(notes)") }

        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activityVC.popoverPresentationController?.sourceView = sender   // Needed on iPad
        present(activityVC, animated: true)
    }

    @IBAction func editTapped(_ sender: UIBarButtonItem) {
        performSegue(withIdentifier: "editTopic", sender: sender)
    }

    // MARK: - Navigation

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "editTopic",
              let navController = segue.destination as? UINavigationController,
              let editVC = navController.topViewController as? EditTopicTableViewController else { return }
        editVC.topic = topic
    }


    @IBAction func unwindToDetail(_ segue: UIStoryboardSegue) {
        guard segue.identifier == "saveUnwind",
              let editVC = segue.source as? EditTopicTableViewController,
              let updatedTopic = editVC.updatedTopic else { return }

        topic = updatedTopic
        CollectionStore.shared.update(updatedTopic)   // Persist to disk
        updateUI()
        loadHeaderImage()
    }
}

extension TopicDetailViewController: UITextViewDelegate {
    // Adds "Highlight & Note" to the text selection menu
    func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                  suggestedActions: [UIMenuElement]) -> UIMenu? {
        guard range.length > 0 else { return nil }
        let quote = (textView.text as NSString).substring(with: range)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !quote.isEmpty else { return nil }
        let sectionIndex = textView.tag
        let action = UIAction(title: "Highlight & Note", image: UIImage(systemName: "highlighter")) { [weak self] _ in
            self?.promptForNote(quote: quote, sectionIndex: sectionIndex)
        }
        return UIMenu(children: [action] + suggestedActions)
    }

    // Tapping yellow text shows the note
    func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem,
                  defaultAction: UIAction) -> UIAction? {
        guard case .link(let url) = textItem.content else { return defaultAction }

        // Yellow Highlight
        if url.scheme == "highlight" {
            guard let id = UUID(uuidString: url.host ?? ""),
                  let highlight = topic.highlights.first(where: { $0.id == id }) else { return nil }
            return UIAction { [weak self] _ in self?.showHighlight(highlight) }
        }

        // Use in app browser
        guard let webURL = Self.webURL(from: url) else { return defaultAction }
        return UIAction { [weak self] _ in self?.openInAppBrowser(webURL) }
    }


    static func webURL(from url: URL) -> URL? {
        var resolved: URL?
        if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            resolved = url
        } else if url.scheme == nil || url.scheme == "applewebdata" {
            let path = url.scheme == nil ? url.absoluteString : url.path
            resolved = URL(string: path, relativeTo: URL(string: "https://odphp.health.gov"))?.absoluteURL
        }
        guard let resolved else { return nil }

        return unwrapOutlink(resolved) ?? resolved
    }

    
    ///Link parsing.
    static func unwrapOutlink(_ url: URL) -> URL? {
        let text = url.absoluteString
        guard let markerRange = text.range(of: "/outlink/") else { return nil }

        // Skip the "topicsearch.json/" part, up to the next "/".
        let afterMarker = text[markerRange.upperBound...]
        guard let slash = afterMarker.firstIndex(of: "/") else { return nil }
        var packed = String(afterMarker[afterMarker.index(after: slash)...])

        // Cut off "?_label_=<link text>" (it's only the text that was shown on screen).
        if let labelRange = packed.range(of: "?_label_=") ?? packed.range(of: "&_label_=") {
            packed = String(packed[..<labelRange.lowerBound])
        }

        // "?_hash_=section" means "#section" (a jump to part of the page).
        var hashFragment: String?
        if let hashRange = packed.range(of: "[?&]_hash_=[^&]*", options: .regularExpression) {
            hashFragment = String(packed[hashRange].dropFirst("?_hash_=".count))
            packed = String(packed[..<hashRange.lowerBound])
        }

        // Decode %3A / %20 etc., trim spaces, and remove the "-0" link number at the end.
        var decoded = (packed.removingPercentEncoding ?? packed).trimmingCharacters(in: .whitespaces)
        if let numberRange = decoded.range(of: "-[0-9]{1,2}$", options: .regularExpression) {
            decoded.removeSubrange(numberRange)
        }
        decoded = decoded.trimmingCharacters(in: .whitespaces)
        guard !decoded.isEmpty else { return nil }

        var scheme = "https"
        var rest: String
        if let schemeRange = decoded.range(of: "^https?[:/]+", options: [.regularExpression, .caseInsensitive]) {
            // Starts with http/https, followed by any mix of ":" and "/".
            scheme = decoded[schemeRange].lowercased().hasPrefix("https") ? "https" : "http"
            rest = String(decoded[schemeRange.upperBound...])
        } else {
            // No scheme means it's a page on health.gov itself.
            while decoded.hasPrefix("/") || decoded.hasPrefix(":") { decoded.removeFirst() }
            rest = "odphp.health.gov/" + decoded
        }
        rest = rest.replacingOccurrences(of: ":", with: "/")

        var address = "\(scheme)://\(rest)"
        if let hashFragment, !hashFragment.isEmpty { address += "#" + hashFragment }

        // Spaces or other odd characters? Percent-encode them so URL(string:) succeeds.
        return URL(string: address)
            ?? URL(string: address.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? address)
    }

    func openInAppBrowser(_ url: URL) {
        let safariVC = SFSafariViewController(url: url)
        safariVC.preferredControlTintColor = .systemBlue
        present(safariVC, animated: true)
    }
}

extension UIFont {
    func bold() -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(.traitBold) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
