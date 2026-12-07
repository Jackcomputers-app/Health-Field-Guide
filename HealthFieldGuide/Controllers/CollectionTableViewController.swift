import UIKit

/// This is tab two that stores the data on a users device. 
class CollectionTableViewController: UITableViewController {

    private let store = CollectionStore.shared

    private lazy var emptyLabel: UILabel = {
        let label = UILabel()
        label.text = "Nothing saved yet.\nFind a topic in Discover and tap Save to Collection."
        label.textAlignment = .center
        label.numberOfLines = 0
        label.textColor = .secondaryLabel
        label.font = UIFont.preferredFont(forTextStyle: .body)
        return label
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.leftBarButtonItem = editButtonItem   // Turns on reordering mode
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()   // Picks up items saved/edited on other screens
        updateEmptyState()
    }

    private func updateEmptyState() {
        tableView.backgroundView = store.items.isEmpty ? emptyLabel : nil
        editButtonItem.isEnabled = !store.items.isEmpty
        if store.items.isEmpty { setEditing(false, animated: true) }
    }

    private func summary(for topic: HealthTopic) -> String {
        var parts = [topic.ratingStars]
        if topic.isFavorite { parts.append("♥") }
        if let notes = topic.userNotes, !notes.isEmpty { parts.append(notes) }
        return parts.joined(separator: "  ·  ")
    }

    // MARK: - Table view data source

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        store.items.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SavedTopicCell", for: indexPath) as! TopicTableViewCell
        let topic = store.items[indexPath.row]
        cell.configure(with: topic, subtitle: summary(for: topic))
        return cell
    }

    // Swipe to delete
    override func tableView(_ tableView: UITableView,
                            commit editingStyle: UITableViewCell.EditingStyle,
                            forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        store.remove(at: indexPath.row)          // Saves to disk immediately
        tableView.deleteRows(at: [indexPath], with: .automatic)
        updateEmptyState()
    }

    // Reordering (tap Edit, then drag the handles)
    override func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        true
    }

    override func tableView(_ tableView: UITableView,
                            moveRowAt sourceIndexPath: IndexPath,
                            to destinationIndexPath: IndexPath) {
        store.move(from: sourceIndexPath.row, to: destinationIndexPath.row)   // Saves to disk immediately
    }

    // MARK: - Navigation

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "showSavedDetail",
              let detailVC = segue.destination as? TopicDetailViewController,
              let indexPath = tableView.indexPathForSelectedRow else { return }
        detailVC.topic = store.items[indexPath.row]
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
