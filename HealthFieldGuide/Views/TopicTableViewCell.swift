import UIKit

/// Custom cell used by both the Discover and My Collection lists.
/// Layout (thumbnail on the left, title + subtitle on the right) is built with
/// Auto Layout constraints in Main.storyboard.
class TopicTableViewCell: UITableViewCell {

    @IBOutlet weak var thumbnailImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!

    private var imageTask: Task<Void, Never>?
    private var representedTopicID: String?

    override func awakeFromNib() {
        super.awakeFromNib()
        thumbnailImageView.layer.cornerRadius = 10
        thumbnailImageView.clipsToBounds = true
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        thumbnailImageView.image = nil
        thumbnailImageView.alpha = 1
    }

    func configure(with topic: HealthTopic, subtitle: String? = nil) {
        representedTopicID = topic.id
        titleLabel.text = topic.title
        subtitleLabel.text = subtitle ?? topic.categories ?? "Health topic"

        // 1. The user's own photo wins if they attached one.
        if let filename = topic.customImageFilename,
           let photo = CollectionStore.shared.loadImage(named: filename) {
            thumbnailImageView.contentMode = .scaleAspectFill
            thumbnailImageView.image = photo
            return
        }

        // 2. Otherwise show a placeholder, then download the API image.
        showPlaceholder()
        guard let url = topic.imageURL else { return }

        imageTask = Task { [weak self] in
            do {
                let image = try await NetworkController.shared.fetchImage(from: url)
                // The cell may have been reused for another row while we waited.
                guard let self, !Task.isCancelled, self.representedTopicID == topic.id else { return }
                self.fadeIn(image)
            } catch {
                // Keep the placeholder if the image fails; no alert needed for thumbnails.
            }
        }
    }

    private func showPlaceholder() {
        thumbnailImageView.contentMode = .center
        thumbnailImageView.tintColor = .tertiaryLabel
        thumbnailImageView.image = UIImage(systemName: "cross.case")
    }

    /// Fade the downloaded image in instead of having it pop in.
    @MainActor
    private func fadeIn(_ image: UIImage) {
        thumbnailImageView.alpha = 0
        thumbnailImageView.contentMode = .scaleAspectFill
        thumbnailImageView.image = image
        UIView.animate(withDuration: 0.35) {
            self.thumbnailImageView.alpha = 1
        }
    }
}
