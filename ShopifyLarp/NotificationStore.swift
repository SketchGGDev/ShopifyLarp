//
//  NotificationStore.swift
//  ShopifyLarp
//
//  Central state — manages products, the notification scheduler,
//  and UNUserNotificationCenter delivery.
//

import Foundation
import UserNotifications
import SwiftUI

class NotificationStore: ObservableObject {
    static let shared = NotificationStore()

    @Published var products: [FakeProduct] = []
    @Published var isGloballyEnabled: Bool = false
    @Published var log: [NotificationLog] = []
    @Published var totalSentAllTime: Int = 0
    @Published var notificationPermission: UNAuthorizationStatus = .notDetermined

    private var timers: [UUID: Timer] = [:]
    private let storageKey = "shopify_products_v1"
    private let enabledKey  = "shopify_enabled"

    init() {
        load()
        checkPermission()
        // If was running before, restart
        if isGloballyEnabled { startAll() }
    }

    // MARK: - Products CRUD

    func addProduct(_ p: FakeProduct) {
        products.append(p)
        save()
        if isGloballyEnabled && p.isEnabled { startTimer(for: p) }
    }

    func update(_ p: FakeProduct) {
        guard let i = products.firstIndex(where: { $0.id == p.id }) else { return }
        stopTimer(for: products[i].id)
        products[i] = p
        save()
        if isGloballyEnabled && p.isEnabled { startTimer(for: p) }
    }

    func delete(_ p: FakeProduct) {
        stopTimer(for: p.id)
        products.removeAll { $0.id == p.id }
        save()
    }

    func toggleGlobal() {
        isGloballyEnabled.toggle()
        UserDefaults.standard.set(isGloballyEnabled, forKey: enabledKey)
        if isGloballyEnabled { startAll() } else { stopAll() }
    }

    // MARK: - Scheduling

    func startAll() {
        products.filter(\.isEnabled).forEach { startTimer(for: $0) }
    }

    func stopAll() {
        timers.values.forEach { $0.invalidate() }
        timers.removeAll()
    }

    private func startTimer(for product: FakeProduct) {
        stopTimer(for: product.id)
        guard product.notificationsPerSecond > 0 else { return }
        let interval = 1.0 / product.notificationsPerSecond
        let t = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.fire(product)
        }
        RunLoop.main.add(t, forMode: .common)
        timers[product.id] = t
    }

    private func stopTimer(for id: UUID) {
        timers[id]?.invalidate()
        timers.removeValue(forKey: id)
    }

    private func fire(_ product: FakeProduct) {
        let orderNum = product.randomOrderNumber()
        scheduleNotification(product: product, orderNumber: orderNum)

        let entry = NotificationLog(
            productName: product.name,
            storeName: product.storeName,
            price: product.price,
            orderNumber: orderNum,
            timestamp: Date()
        )
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.log.insert(entry, at: 0)
            if self.log.count > 200 { self.log = Array(self.log.prefix(200)) }
            self.totalSentAllTime += 1
            // Update per-product count
            if let i = self.products.firstIndex(where: { $0.id == product.id }) {
                self.products[i].totalSent += 1
            }
        }
    }

    // MARK: - UNUserNotificationCenter

    func requestPermission(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                self.checkPermission()
                completion(granted)
            }
        }
    }

    func checkPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.notificationPermission = settings.authorizationStatus
            }
        }
    }

    private func scheduleNotification(product: FakeProduct, orderNumber: Int) {
        let content = UNMutableNotificationContent()
        content.title  = "Order #\(orderNumber)"
        content.body   = "\(product.priceFormatted), 1 item from Online Store · \(product.storeName)"
        content.subtitle = "from Shopify"
        content.sound  = .default

        // Fire immediately (0.1s)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(products) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        UserDefaults.standard.set(isGloballyEnabled, forKey: enabledKey)
    }

    private func load() {
        isGloballyEnabled = UserDefaults.standard.bool(forKey: enabledKey)
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([FakeProduct].self, from: data)
        else {
            // Default demo product
            products = [
                FakeProduct(
                    name: "Looksmaxxing Guide",
                    price: 39.99,
                    storeName: "Looksmaxxing",
                    notificationsPerSecond: 0.2
                )
            ]
            return
        }
        products = decoded
    }
}
