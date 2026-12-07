import Foundation

// The "itemlist" endpoint returns every topic's ID and title (no article text):
//
// { "Result": { "Total": 104, "Items": { "Item": [ { "Type": "Topic", "Id": "25", "Title": "Keep Your Heart Healthy" }, ... ] } } }

struct TopicListResponse: Decodable {
    let result: TopicListResult

    enum CodingKeys: String, CodingKey {
        case result = "Result"
    }
}

struct TopicListResult: Decodable {
    let items: TopicItemList?

    enum CodingKeys: String, CodingKey {
        case items = "Items"
    }
}

struct TopicItemList: Decodable {
    let item: [TopicListItem]

    enum CodingKeys: String, CodingKey {
        case item = "Item"
    }
}

struct TopicListItem: Decodable {
    let id: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case title = "Title"
    }

    /// A lightweight HealthTopic with just the id and title.
    /// The Detail screen downloads the full article when it opens.
    var asHealthTopic: HealthTopic {
        HealthTopic(id: id, title: title, categories: nil, imageURLString: nil, imageAlt: nil,
                    accessibleVersion: nil, lastUpdate: nil, sectionList: nil, relatedItemList: nil)
    }
}
