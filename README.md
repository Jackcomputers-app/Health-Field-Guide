# Health Field Guide

A two-tab iOS "Explorer's Field Guide" for health topics, built with Swift, UIKit, and Xcode Storyboards. Users search live health articles, read the full details, and save topics to a personal collection with notes, a 1–5 star rating, a favorite toggle, a photo, and text highlights.

<img width="461" height="911" alt="Screenshot 2026-12-07 at 1 39 10 PM" src="https://github.com/user-attachments/assets/71bea3f6-9110-4073-93eb-1f8f9a984167" />


## Public API

**MyHealthfinder API (v4)** from the U.S. Office of Disease Prevention and Health Promotion (health.gov). It's free and needs no API key.

- **All topics (shown when the app opens):** `GET https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?lang=en` (no keyword returns every topic 
- **One full topic:** `GET https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?TopicId=30533&lang=en`
- **Documentation:** https://odphp.health.gov/our-work/national-health-initiatives/health-literacy/consumer-health-content/free-web-content/apis-developers/how-use-api

The URL is built with `URLComponents` and `URLQueryItem` in `NetworkController.swift`. Each response's `Result.Resources.Resource[]` array is decoded into `HealthTopic` models.

Please note this data comes from the health.gov 

- API info: https://odphp.health.gov/our-work/national-health-initiatives/health-literacy/consumer-health-content/free-web-content/apis-developers/api-documentation 

- How do an example query for sleep: https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?keyword=sleep&lang=en any articles that talks about sleep will come up. 

The URL is built with URLComponents and URLQueryItem in NetworkController.swift. Each response's Result.Resources.Resource[] array is decoded into HealthTopic models.

## Features

- **Discover tab:** opens with an A–Z list of every topic; search to filter, and clear the search to see the full list again, with a custom cell showing a thumbnail, title, and categories.
- **Detail screen:** a scrolling view of the full article, with Save to Collection, Share, and an in-app browser for links.
- **My Collection tab:** saved topics are stored as JSON in the Documents folder, with swipe-to-delete and reordering.
- **Edit screen:** notes, rating, favorite switch, and photo picker; changes are sent back with an unwind segue.

# Challanges
Some of the challnges came with getting the Picutres and links working. The API gives the user other links from other goverment health websites. Some of the links were not in a correct formatt so creating a unwrapping statement with guard was nessessary to ensure that all links opned in the in app browser. 

## Running

Open `HealthFieldGuide.xcodeproj` in Xcode, ensure that you have an iPhone simulator installed, and press **Run** (⌘R). The app requires iOS 17 or later.
