import Foundation

// MARK: - API response wrappers
// Created December 3,2026 by Jack McCotter
// The MyHealthfinder API returns JSON shaped like this:
//
// {
//   "Result": {
//     "Error": "False",
//     "Total": 6,
//     "Resources": {               <- this key is MISSING when there are 0 results
//       "Resource": [ { topic }, { topic }, ... ]
//     }
//   }
// }
//
// These small structs mirror that nesting so JSONDecoder can walk down to the topics.

struct TopicSearchResponse: Codable {
    let result: SearchResult

    enum CodingKeys: String, CodingKey {
        case result = "Result"
    }
}

struct SearchResult: Codable {
    let error: String
    let total: Int
    let language: String?
    let resources: ResourceList?   // Optional because the API leaves it out when nothing matches

    enum CodingKeys: String, CodingKey {
        case error = "Error"
        case total = "Total"
        case language = "Language"
        case resources = "Resources"
    }
}

extension SearchResult {
    // Custom decoder so a "Total" that arrives as a number OR a string both work.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        error = try container.decodeIfPresent(String.self, forKey: .error) ?? "False"
        language = try container.decodeIfPresent(String.self, forKey: .language)
        resources = try container.decodeIfPresent(ResourceList.self, forKey: .resources)

        if let number = try? container.decode(Int.self, forKey: .total) {
            total = number
        } else if let text = try? container.decode(String.self, forKey: .total), let number = Int(text) {
            total = number
        } else {
            total = 0
        }
    }
}

struct ResourceList: Codable {
    let resource: [HealthTopic]

    enum CodingKeys: String, CodingKey {
        case resource = "Resource"
    }
}

// MARK: - Primary model

/// One MyHealthfinder health topic (for example "Drink Alcohol Only in Moderation").
///
/// The first group of properties comes from the API. The second group is
/// local-only: the API never sends these keys, so they have default values and
/// are decoded with `decodeIfPresent`, which means decoding never fails when they're absent.
struct HealthTopic: Codable, Equatable {

    // From the API
    let id: String
    let title: String
    let categories: String?
    let imageURLString: String?
    let imageAlt: String?
    let accessibleVersion: String?   // Link to the full article on health.gov
    let lastUpdate: String?          // Unix timestamp sent as a string, e.g. "1787603812"
    let sectionList: SectionList?
    let relatedItemList: RelatedItemList?

    // Local-only (saved on the device, never sent by the API)
    var userNotes: String? = nil
    var isFavorite: Bool = false
    var rating: Int = 0                     // 0 = not rated, 1...5 stars
    var customImageFilename: String? = nil  // A photo the user attached, saved in Documents
    var highlights: [TopicHighlight] = []

    enum CodingKeys: String, CodingKey {
        // API keys (left) mapped to the API's capitalized JSON names (right)
        case id = "Id"
        case title = "Title"
        case categories = "Categories"
        case imageURLString = "ImageUrl"
        case imageAlt = "ImageAlt"
        case accessibleVersion = "AccessibleVersion"
        case lastUpdate = "LastUpdate"
        case sectionList = "Sections"
        case relatedItemList = "RelatedItems"

        // Local-only keys (only exist in our own saved JSON file)
        case userNotes
        case isFavorite
        case rating
        case customImageFilename
        case highlights
    }

    /// Two topics are "equal" when they are the same API topic, even if the user's notes differ.
    /// This makes `collection.contains(topic)` work the way you'd expect.
    static func == (lhs: HealthTopic, rhs: HealthTopic) -> Bool {
        lhs.id == rhs.id
    }
}

// The custom decoder lives in an extension so Swift still gives us the free
// memberwise initializer (used by `sampleItems` below).
extension HealthTopic {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        categories = try container.decodeIfPresent(String.self, forKey: .categories)
        imageURLString = try container.decodeIfPresent(String.self, forKey: .imageURLString)
        imageAlt = try container.decodeIfPresent(String.self, forKey: .imageAlt)
        accessibleVersion = try container.decodeIfPresent(String.self, forKey: .accessibleVersion)
        lastUpdate = try container.decodeIfPresent(String.self, forKey: .lastUpdate)
        sectionList = try container.decodeIfPresent(SectionList.self, forKey: .sectionList)
        relatedItemList = try container.decodeIfPresent(RelatedItemList.self, forKey: .relatedItemList)

        // Local-only properties: absent in API JSON, so fall back to defaults.
        userNotes = try container.decodeIfPresent(String.self, forKey: .userNotes)
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        rating = try container.decodeIfPresent(Int.self, forKey: .rating) ?? 0
        customImageFilename = try container.decodeIfPresent(String.self, forKey: .customImageFilename)
        highlights = try container.decodeIfPresent([TopicHighlight].self, forKey: .highlights) ?? []
    }
}
struct TopicHighlight: Codable, Equatable {
    var id = UUID()
    let sectionIndex: Int   // Which article section the text is in
    let quote: String       // Get what the text was selected
    var note: String
}

// MARK: - Convenience

extension HealthTopic {
    var sections: [TopicSection] {
        sectionList?.section ?? []
    }

    var relatedItems: [RelatedItem] {
        relatedItemList?.relatedItem ?? []
    }

    var imageURL: URL? {
        guard let imageURLString, !imageURLString.isEmpty else { return nil }
        return URL(string: imageURLString)
    }

    var webURL: URL? {
        guard let accessibleVersion, !accessibleVersion.isEmpty else { return nil }
        return URL(string: accessibleVersion)
    }

    var lastUpdatedDate: Date? {
        guard let lastUpdate, let seconds = TimeInterval(lastUpdate) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    var ratingStars: String {
        guard rating > 0 else { return "Not rated" }
        return String(repeating: "★", count: rating) + String(repeating: "☆", count: max(0, 5 - rating))
    }
}

// MARK: - Nested types

/// The API nests sections as "Sections": { "section": [ ... ] }
struct SectionList: Codable {
    let section: [TopicSection]
}

extension SectionList {
    // Be forgiving: accept either an array of sections or a single section object.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let many = try? container.decode([TopicSection].self, forKey: .section) {
            section = many
        } else if let one = try? container.decode(TopicSection.self, forKey: .section) {
            section = [one]
        } else {
            section = []
        }
    }
}

struct TopicSection: Codable {
    let title: String?     // Can be null in the API
    let content: String?   // HTML, e.g. "<p>Talk to your child about...</p>"

    enum CodingKeys: String, CodingKey {
        case title = "Title"
        case content = "Content"
    }
}

/// The API nests related items as "RelatedItems": { "RelatedItem": [ ... ] }
struct RelatedItemList: Codable {
    let relatedItem: [RelatedItem]

    enum CodingKeys: String, CodingKey {
        case relatedItem = "RelatedItem"
    }
}

extension RelatedItemList {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let many = try? container.decode([RelatedItem].self, forKey: .relatedItem) {
            relatedItem = many
        } else if let one = try? container.decode(RelatedItem.self, forKey: .relatedItem) {
            relatedItem = [one]
        } else {
            relatedItem = []
        }
    }
}

struct RelatedItem: Codable {
    let type: String?
    let id: String?
    let title: String?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case type = "Type"
        case id = "Id"
        case title = "Title"
        case url = "Url"
    }
}

// MARK: - Sample data (for testing the table layout before networking works)

extension HealthTopic {
    static let sampleItems: [HealthTopic] = [
        HealthTopic(
            id: "sample-1",
            title: "Drink Alcohol Only in Moderation",
            categories: "Substance Use and Misuse",
            imageURLString: nil,
            imageAlt: nil,
            accessibleVersion: "https://odphp.health.gov/myhealthfinder",
            lastUpdate: nil,
            sectionList: SectionList(section: [
                TopicSection(title: "The Basics: Overview",
                             content: "<p>Drinking too much alcohol raises your risk of injuries, liver disease, and some cancers.</p>"),
                TopicSection(title: "Take Action: Set a Limit",
                             content: "<p>Decide ahead of time how much you will drink, and keep track.</p>")
            ]),
            relatedItemList: nil
        ),
        HealthTopic(
            id: "sample-2",
            title: "Talk to Your Kids About Tobacco, Alcohol, and Drugs",
            categories: "Substance Use and Misuse, Healthy Relationships",
            imageURLString: nil,
            imageAlt: nil,
            accessibleVersion: "https://odphp.health.gov/myhealthfinder",
            lastUpdate: nil,
            sectionList: SectionList(section: [
                TopicSection(title: "The Basics: Overview",
                             content: "<p>Kids who learn about the risks from their parents are less likely to use these substances.</p>")
            ]),
            relatedItemList: nil,
            userNotes: "Sample note to check the layout.",
            isFavorite: true,
            rating: 4
        ),
        HealthTopic(
            id: "sample-3",
            title: "Quit Smoking",
            categories: "Substance Use and Misuse, Heart Health",
            imageURLString: nil,
            imageAlt: nil,
            accessibleVersion: "https://odphp.health.gov/myhealthfinder",
            lastUpdate: nil,
            sectionList: nil,
            relatedItemList: nil
        )
    ]
}
