//
//  Models.swift
//  ShopifyLarp
//

import Foundation

// A single fake product that generates notifications.
// Order numbers are sequential and owned by NotificationStore.
struct FakeProduct: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String               // e.g. "Looksmaxxing Guide"
    var price: Double              // e.g. 39.99
    var storeName: String          // e.g. "Looksmaxxing"
    var notificationsPerSecond: Double  // e.g. 0.5 = one every 2 seconds
    var isEnabled: Bool = true
    var totalSent: Int = 0

    var priceFormatted: String {
        String(format: "$%.2f", price)
    }
}

// Global notification log entry
struct NotificationLog: Identifiable {
    let id = UUID()
    let productName: String
    let storeName: String
    let price: Double
    let orderNumber: Int
    let timestamp: Date

    var timeAgo: String {
        let s = -timestamp.timeIntervalSinceNow
        if s < 60   { return "just now" }
        if s < 3600 { return "\(Int(s/60))m ago" }
        return "\(Int(s/3600))h ago"
    }

    private static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var clockTime: String {
        NotificationLog.clockFormatter.string(from: timestamp)
    }
}
