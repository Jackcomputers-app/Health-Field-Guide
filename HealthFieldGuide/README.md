
# Health Field Guide

A two-tab iOS "Explorer's Field Guide" for health topics, built with Swift, UIKit, and Xcode Storyboards. Users search live health articles, read the full details, and save topics to a personal collection with notes, a 1–5 star rating, a favorite toggle, a photo, and text highlights.

# Public API

MyHealthfinder API (v4) from the U.S. Office of Disease Prevention and Health Promotion (health.gov). It's free and needs no API key.

Endpoint used: GET https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json
Query parameters: keyword (the user's search text) and lang=en
Sample pull: https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?keyword=alcohol&lang=en
Documentation: https://odphp.health.gov/our-work/national-health-initiatives/health-literacy/consumer-health-content/free-web-content/apis-developers/how-use-api



The URL is built with URLComponents and URLQueryItem in NetworkController.swift. Each response's Result.Resources.Resource[] array is decoded into HealthTopic models.

# Features

Discover tab: search topics, with a custom cell showing a thumbnail, title, and categories.
Detail screen: a scrolling view of the full article, with Save to Collection, Share, and an in-app browser for links.
My Collection tab: saved topics are stored as JSON in the Documents folder, with swipe-to-delete and reordering.
Edit screen: notes, rating, favorite switch, and photo picker; changes are sent back with an unwind segue.
