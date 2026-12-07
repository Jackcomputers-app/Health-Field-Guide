import UIKit


class DiscoverTableViewController: UITableViewController, UISearchBarDelegate {

    @IBOutlet weak var searchBar: UISearchBar!

    private let useSampleData = false

    var topics: [HealthTopic] = []        // What the table is showing right now
    private var allTopics: [HealthTopic] = []     // The full A–Z list shown when the app opens
    private var currentSearchTerm: String?        // nil = showing the full list

    private var searchTask: Task<Void, Never>?
    private var isLoading = false
    private let loadingIndicator = UIActivityIndicatorView(style: .large)

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationController?.navigationBar.prefersLargeTitles = true
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        tableView.keyboardDismissMode = .onDrag
        searchBar.delegate = self

        if useSampleData {
            topics = HealthTopic.sampleItems
            tableView.reloadData()
        } else {
            loadAllTopics()
        }
    }

    // MARK: - All topics (shown when the app opens)

    private func loadAllTopics() {
        searchTask?.cancel()
        setLoading(true)

        searchTask = Task {
            do {
                let results = try await NetworkController.shared.fetchAllTopics()
                guard !Task.isCancelled else { return }
                allTopics = results
                showAllTopics()
            } catch {
                if Task.isCancelled || (error as? URLError)?.code == .cancelled { return }
                setLoading(false)
                presentAlert(title: "Couldn't Load Topics", message: error.localizedDescription)
            }
        }
    }

    @MainActor
    private func showAllTopics() {
        setLoading(false)
        currentSearchTerm = nil
        topics = allTopics
        UIView.transition(with: tableView, duration: 0.3, options: .transitionCrossDissolve) {
            self.tableView.reloadData()
        }
    }

    // Clearing the search box goes back to the full list.
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        guard searchText.isEmpty else { return }
        searchTask?.cancel()
        if allTopics.isEmpty {
            loadAllTopics()
        } else {
            showAllTopics()
        }
    }


    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        let term = (searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        performSearch(for: term)
    }

    private func performSearch(for term: String) {
        searchTask?.cancel()
        setLoading(true)

        searchTask = Task {
            do {
                let results = try await NetworkController.shared.fetchTopics(matching: term)
                guard !Task.isCancelled else { return }
                showResults(results, for: term)
            } catch {
                if Task.isCancelled || (error as? URLError)?.code == .cancelled { return }
                setLoading(false)
                presentAlert(title: "Couldn't Load Topics", message: error.localizedDescription)
            }
        }
    }

    @MainActor
    private func showResults(_ results: [HealthTopic], for term: String) {
        setLoading(false)
        currentSearchTerm = term
        topics = results

        // Cross-fade the table when new results arrive.
        UIView.transition(with: tableView, duration: 0.3, options: .transitionCrossDissolve) {
            self.tableView.reloadData()
        }

        if results.isEmpty {
            presentAlert(title: "No Results",
                         message: "No health topics matched \u{201C}\(term)\u{201D}. Try a broader word like \u{201C}drugs\u{201D}, \u{201C}alcohol\u{201D}, or \u{201C}sleep\u{201D}.")
        }
    }

    /// Fades a spinner in and out while a search is running.
    @MainActor
    private func setLoading(_ loading: Bool) {
        isLoading = loading
        if loading {
            loadingIndicator.alpha = 0
            loadingIndicator.startAnimating()
            tableView.backgroundView = loadingIndicator
            UIView.animate(withDuration: 0.25) {
                self.loadingIndicator.alpha = 1
            }
        } else {
            UIView.animate(withDuration: 0.25, animations: {
                self.loadingIndicator.alpha = 0
            }, completion: { _ in
                guard !self.isLoading else { return }   // A new search started meanwhile
                self.loadingIndicator.stopAnimating()
                self.tableView.backgroundView = nil
            })
        }
    }



    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        topics.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard !topics.isEmpty else { return nil }
        if let term = currentSearchTerm {
            return "Results for \u{201C}\(term)\u{201D}"
        }
        return "All Topics (\(topics.count))"
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TopicCell", for: indexPath) as! TopicTableViewCell
        cell.configure(with: topics[indexPath.row])
        return cell
    }



    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "showDetail",
              let detailVC = segue.destination as? TopicDetailViewController,
              let indexPath = tableView.indexPathForSelectedRow else { return }

        let topic = topics[indexPath.row]
        // If it's already saved, open the saved copy so the user's notes show up.
        detailVC.topic = CollectionStore.shared.item(withID: topic.id) ?? topic
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
