//
//  ShopifyLarpApp.swift
//  ShopifyLarp — Fake Shopify order notification simulator
//

import SwiftUI

@main
struct ShopifyLarpApp: App {
    @StateObject private var store = NotificationStore.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
