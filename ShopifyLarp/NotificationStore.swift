//
//  NotificationStore.swift
//  ShopifyLarp
//
//  Central state — manages products, the notification scheduler,
//  UNUserNotificationCenter delivery, and sale sound playback.
//

import Foundation
import UserNotifications
import AVFoundation
import SwiftUI

// MARK: - Sound player (singleton, persists between firings)

final class SaleSoundPlayer: NSObject {
    static let shared = SaleSoundPlayer()
    private var player: AVAudioPlayer?

    override init() {
        super.init()
        prepare()
    }

    private func prepare() {
        guard let url = Bundle.main.url(forResource: "shopify-sales", withExtension: "mp3") else {
            print("[SaleSoundPlayer] shopify-sales.mp3 not found in bundle")
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .mixWithOthers)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
        } catch {
            print("[SaleSoundPlayer] setup error: \(error)")
        }
    }

    func play() {
        // Restart from beginning each time
        player?.currentTime = 0
        player?.play()
    }
}

// MARK: - Main store

class NotificationStore: ObservableObject {
    static let shared = NotificationStore()

    @Published var products: [FakeProduct]       = []
    @Published var isGloballyEnabled: Bool        = false
    @Published var isSoundEnabled: Bool           = true          // ← NEW
    @Published var log: [NotificationLog]         = []
    @Published var totalSentAllTime: Int          = 0
    @Published var notificationPermission: UNAuthorizationStatus = .notDetermined

    private var timers: [UUID: Timer] = [:]

    private let storageKey   = "shopify_products_v1"
    private let enabledKey   = "shopify_enabled"
    private let soundKey     = "shopify_sound_enabled"            // ← NEW

    init() {
        load()
        checkPermission()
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

    // MARK: - Global on/off

    func toggleGlobal() {
        isGloballyEnabled.toggle()
        UserDefaults.standard.set(isGloballyEnabled, forKey: enabledKey)
        if isGloballyEnabled { startAll() } else { stopAll() }
    }

    // MARK: - Sound on/off

    func toggleSound() {
        isSoundEnabled.toggle()
        UserDefaults.standard.set(isSoundEnabled, forKey: soundKey)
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

        // 1. Push notification
        scheduleNotification(product: product, orderNumber: orderNum)

        // 2. Sound — only if enabled
        if isSoundEnabled {
            SaleSoundPlayer.shared.play()
        }

        // 3. Update log & counters on main thread
        let entry = NotificationLog(
            productName: product.name,
            storeName:   product.storeName,
            price:       product.price,
            orderNumber: orderNum,
            timestamp:   Date()
        )
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.log.insert(entry, at: 0)
            if self.log.count > 300 { self.log = Array(self.log.prefix(300)) }
            self.totalSentAllTime += 1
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
        let content          = UNMutableNotificationContent()
        content.title        = "Order #\(orderNumber)"
        content.subtitle     = "from Shopify"
        content.body         = "\(product.priceFormatted), 1 item from Online Store · \(product.storeName)"
        content.sound        = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content:    content,
            trigger:    trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(products) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        UserDefaults.standard.set(isGloballyEnabled, forKey: enabledKey)
        UserDefaults.standard.set(isSoundEnabled,    forKey: soundKey)
    }

    private func load() {
        isGloballyEnabled = UserDefaults.standard.bool(forKey: enabledKey)

        // Sound defaults to ON if never set
        if UserDefaults.standard.object(forKey: soundKey) == nil {
            isSoundEnabled = true
        } else {
            isSoundEnabled = UserDefaults.standard.bool(forKey: soundKey)
        }

        guard let data    = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([FakeProduct].self, from: data)
        else {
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
