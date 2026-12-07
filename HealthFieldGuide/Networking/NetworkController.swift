import UIKit

/// Everything that can go wrong while talking to the API.
enum NetworkError: Error, LocalizedError {
    case invalidURL
    case badResponse(statusCode: Int)
    case decodingFailed
    case apiReportedError
    case invalidImageData

    // These messages are what the user sees in the alert.
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The search address couldn't be built. Try different search words."
        case .badResponse(let statusCode):
            return "The health.gov server didn't respond correctly (code \(statusCode)). Please try again in a moment."
        case .decodingFailed:
            return "The server sent data the app couldn't read."
        case .apiReportedError:
            return "MyHealthfinder reported an error with this search."
        case .invalidImageData:
            return "The image couldn't be loaded."
        }
    }
}

/// API endput
///  (https://odphp.health.gov/myhealthfinder/api/v4).

struct NetworkController {
    static let shared = NetworkController()

    // Keeps downloaded images in memory so scrolling doesn't re-download them.
    private static let imageCache = NSCache<NSURL, UIImage>()

    /// Searches health topics, for example `fetchTopics(matching: "alcohol")`.
    func fetchTopics(matching keyword: String) async throws -> [HealthTopic] {
        // Build https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?keyword=...&lang=en
        var components = URLComponents()
        components.scheme = "https"
        components.host = "odphp.health.gov"
        components.path = "/myhealthfinder/api/v4/topicsearch.json"
        components.queryItems = [
            URLQueryItem(name: "keyword", value: keyword),
            URLQueryItem(name: "lang", value: "en")
        ]

        guard let url = components.url else {
            throw NetworkError.invalidURL
        }

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.badResponse(statusCode: -1)
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw NetworkError.badResponse(statusCode: httpResponse.statusCode)
        }

        let decoded: TopicSearchResponse
        do {
            decoded = try JSONDecoder().decode(TopicSearchResponse.self, from: data)
        } catch {
            print("Decoding failed: \(error)")   // Shows the exact missing/mismatched key in the console
            throw NetworkError.decodingFailed
        }

        // The API sends "Error": "True" as a string when something goes wrong on its side.
        if decoded.result.error.lowercased() == "true" {
            throw NetworkError.apiReportedError
        }

        // "Resources" is missing when there are no matches, so default to an empty array.
        return decoded.result.resources?.resource ?? []
    }

    /// Gets ALL topics with pictures, categories and full articles, sorted A–Z.
    /// Calling topicsearch.json with no keyword returns every topic (~1.6 MB).
    /// https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?lang=en
    /// If that big download fails, falls back to the light title-only list.
    func fetchAllTopics() async throws -> [HealthTopic] {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "odphp.health.gov"
        components.path = "/myhealthfinder/api/v4/topicsearch.json"
        components.queryItems = [URLQueryItem(name: "lang", value: "en")]
        guard let url = components.url else { throw NetworkError.invalidURL }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200..<300).contains(httpResponse.statusCode) else {
                throw NetworkError.badResponse(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1)
            }
            let decoded = try JSONDecoder().decode(TopicSearchResponse.self, from: data)
            let topics = decoded.result.resources?.resource ?? []
            guard !topics.isEmpty else { throw NetworkError.decodingFailed }
            return topics.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        } catch {
            if (error as? URLError)?.code == .cancelled { throw error }
            print("Full topic list failed, using title-only list: \(error)")
            return try await fetchTopicTitles()
        }
    }

    /// Backup: the list of all topics with id + title only (no pictures), sorted A–Z.
    /// https://odphp.health.gov/myhealthfinder/api/v4/itemlist.json?Type=topic&lang=en
    func fetchTopicTitles() async throws -> [HealthTopic] {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "odphp.health.gov"
        components.path = "/myhealthfinder/api/v4/itemlist.json"
        components.queryItems = [
            URLQueryItem(name: "Type", value: "topic"),
            URLQueryItem(name: "lang", value: "en")
        ]
        guard let url = components.url else { throw NetworkError.invalidURL }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw NetworkError.badResponse(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        do {
            let decoded = try JSONDecoder().decode(TopicListResponse.self, from: data)
            let items = decoded.result.items?.item ?? []
            return items.map(\.asHealthTopic)
                .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        } catch {
            print("Decoding failed: \(error)")
            throw NetworkError.decodingFailed
        }
    }

    /// Gets one full topic (with article sections) by its id.
    /// https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?TopicId=30533&lang=en
    func fetchTopic(id: String) async throws -> HealthTopic? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "odphp.health.gov"
        components.path = "/myhealthfinder/api/v4/topicsearch.json"
        components.queryItems = [
            URLQueryItem(name: "TopicId", value: id),
            URLQueryItem(name: "lang", value: "en")
        ]
        guard let url = components.url else { throw NetworkError.invalidURL }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw NetworkError.badResponse(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        do {
            let decoded = try JSONDecoder().decode(TopicSearchResponse.self, from: data)
            return decoded.result.resources?.resource.first
        } catch {
            print("Decoding failed: \(error)")
            throw NetworkError.decodingFailed
        }
    }

    /// Downloads an image (topic thumbnails and header photos).
    func fetchImage(from url: URL) async throws -> UIImage {
        if let cached = Self.imageCache.object(forKey: url as NSURL) {
            return cached
        }

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw NetworkError.badResponse(statusCode: (response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        guard let image = UIImage(data: data) else {
            throw NetworkError.invalidImageData
        }

        Self.imageCache.setObject(image, forKey: url as NSURL)
        return image
    }
}
