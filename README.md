
# Health Field Guide

A two-tab iOS "Explorer's Field Guide" for health topics, built with Swift, UIKit, and Storyboards. The user will be able to access the Office of Disease Prevention and Health Promotion(health.gov) and read articles about their health. When the users opens the app the app with query and get all of the avabile topics from health.gov and allow the user to read, highlight and makes notes on the article. 

<img width="461" height="911" alt="Screenshot 2026-12-07 at 1 39 10 PM" src="https://github.com/user-attachments/assets/24cbdd98-4214-4666-a196-79eecdec6ad9" />


# Public API

MyHealthfinder API (v4) from the U.S. Office of Disease Prevention and Health Promotion (health.gov). It's free and needs no API key.

Endpoint used: GET https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json


Query parameters: keyword (the user's search text) and lang=en


Sample pull: https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?keyword=alcohol&lang=en


Documentation: https://odphp.health.gov/our-work/national-health-initiatives/health-literacy/consumer-health-content/free-web-content/apis-developers/how-use-api

Please note this data comes from the health.gov 

API info: https://odphp.health.gov/our-work/national-health-initiatives/health-literacy/consumer-health-content/free-web-content/apis-developers/api-documentation 

How do an example query for sleep: https://odphp.health.gov/myhealthfinder/api/v4/topicsearch.json?keyword=sleep&lang=en any articles that talks about sleep will come up. 

The URL is built with URLComponents and URLQueryItem in NetworkController.swift. Each response's Result.Resources.Resource[] array is decoded into HealthTopic models.

# Features

Discover tab: search topics, with a custom cell showing a thumbnail, title, and categories.
Detail screen: a scrolling view of the full article, with Save to Collection, Share, and an in-app browser for links.
My Collection tab: saved topics are stored as JSON in the Documents folder, with swipe-to-delete and reordering.
Edit screen: notes, rating, favorite switch, and photo picker; changes are sent back with an unwind segue.

# Challanges
Some of the challnges came with getting the Picutres and links working. The API gives the user other links from other goverment health websites. Some of the links were not in a correct formatt so creating a unwrapping statement with guard was nessessary to ensure that all links opned in the in app browser. 
