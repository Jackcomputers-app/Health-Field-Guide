import UIKit
import PhotosUI


class EditTopicTableViewController: UITableViewController, PHPickerViewControllerDelegate {

    @IBOutlet weak var notesTextView: UITextView!
    @IBOutlet weak var ratingSegmentedControl: UISegmentedControl!
    @IBOutlet weak var favoriteSwitch: UISwitch!
    @IBOutlet weak var photoImageView: UIImageView!
    @IBOutlet weak var choosePhotoButton: UIButton!

    /// Passed in from the Detail screen.
    var topic: HealthTopic!

    /// Filled in right before the unwind segue; the Detail screen reads it.
    var updatedTopic: HealthTopic?

    private var pickedImage: UIImage?

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.prompt = topic.title

        notesTextView.text = topic.userNotes
        notesTextView.layer.cornerRadius = 8
        notesTextView.backgroundColor = .secondarySystemBackground
        notesTextView.textContainerInset = UIEdgeInsets(top: 10, left: 6, bottom: 10, right: 6)

        ratingSegmentedControl.selectedSegmentIndex = min(max(topic.rating, 0), 5)
        favoriteSwitch.isOn = topic.isFavorite

        photoImageView.layer.cornerRadius = 12
        photoImageView.clipsToBounds = true
        if let filename = topic.customImageFilename,
           let photo = CollectionStore.shared.loadImage(named: filename) {
            showPhoto(photo)
        } else {
            photoImageView.contentMode = .center
            photoImageView.tintColor = .tertiaryLabel
            photoImageView.image = UIImage(systemName: "photo")
        }
    }

    private func showPhoto(_ image: UIImage) {
        photoImageView.contentMode = .scaleAspectFill
        photoImageView.image = image
        choosePhotoButton.setTitle("Change Photo…", for: .normal)
    }

    // MARK: - Actions

    @IBAction func choosePhotoTapped(_ sender: UIButton) {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1

        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }

    @IBAction func cancelTapped(_ sender: UIBarButtonItem) {
        dismiss(animated: true)
    }

    // MARK: - PHPickerViewControllerDelegate

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)

        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self) else { return }

        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let image = object as? UIImage else { return }
            // loadObject calls back on a background thread; UI work must go to the main thread.
            DispatchQueue.main.async {
                self?.pickedImage = image
                self?.showPhoto(image)
            }
        }
    }

    // MARK: - Navigation

    /// Runs right before the Save button's unwind segue.
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "saveUnwind" else { return }

        var edited = topic!
        let notes = notesTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.userNotes = notes.isEmpty ? nil : notes
        edited.rating = ratingSegmentedControl.selectedSegmentIndex   // 0 = not rated
        edited.isFavorite = favoriteSwitch.isOn

        if let image = pickedImage,
           let filename = CollectionStore.shared.saveImage(image) {
            if let oldFilename = edited.customImageFilename {
                CollectionStore.shared.deleteImage(named: oldFilename)
            }
            edited.customImageFilename = filename
        }

        updatedTopic = edited
    }
}
