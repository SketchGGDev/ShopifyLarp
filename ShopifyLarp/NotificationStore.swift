//
//  NotificationStore.swift
//  ShopifyLarp
//
//  Central state — notification scheduling, sound, background keep-alive.
//

import Foundation
import UserNotifications
import AVFoundation
import SwiftUI

// MARK: - Sound player

final class SaleSoundPlayer: NSObject {
    static let shared = SaleSoundPlayer()
    private var player: AVAudioPlayer?
    private var silentLoop: AVAudioPlayer?   // zero-volume loop keeps app alive in background

    override init() {
        super.init()
        activateSession()
        prepareSaleSound()
    }

    private func activateSession() {
        do {
            try AVAudioSession.sharedInstance()
                .setCategory(.playback, mode: .default, options: .mixWithOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { print("[Sound] session error: \(error)") }
    }

    private func prepareSaleSound() {
        guard let url = Bundle.main.url(forResource: "shopify-sales", withExtension: "mp3") else {
            print("[Sound] shopify-sales.mp3 not found")
            return
        }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.prepareToPlay()
    }

    func play() {
        guard let p = player else { return }
        p.currentTime = 0
        p.play()
    }

    // Start a silent looping track so AVAudioSession stays active while screen is off
    func startBackgroundKeepAlive() {
        guard silentLoop == nil,
              let url = Bundle.main.url(forResource: "shopify-sales", withExtension: "mp3")
        else { return }
        silentLoop = try? AVAudioPlayer(contentsOf: url)
        silentLoop?.volume = 0.0
        silentLoop?.numberOfLoops = -1
        silentLoop?.prepareToPlay()
        silentLoop?.play()
    }

    func stopBackgroundKeepAlive() {
        silentLoop?.stop()
        silentLoop = nil
    }
}

// MARK: - Main store

class NotificationStore: ObservableObject {
    static let shared = NotificationStore()

    @Published var products: [FakeProduct]       = []
    @Published var isGloballyEnabled: Bool        = false
    @Published var isSoundEnabled: Bool           = true
    @Published var log: [NotificationLog]         = []
    @Published var totalSentAllTime: Int          = 0
    @Published var nextOrderNumber: Int            = 1
    @Published var notificationPermission: UNAuthorizationStatus = .notDetermined

    // Raw counter — only touched on fireQueue or main during resets.
    private var orderCounter: Int = 1

    private var timers: [UUID: DispatchSourceTimer] = [:]
    private var pendingRefreshTimer: DispatchSourceTimer?
    private let fireQueue = DispatchQueue(label: "com.demo.shopifylarp.fire", qos: .userInitiated)

    // iOS allows max 64 pending notification requests per app. We keep a
    // safety margin and back off when the queue gets close to the cap.
    private var schedulingBudget = 50

    private let storageKey      = "shopify_products_v1"
    private let enabledKey      = "shopify_enabled"
    private let soundKey        = "shopify_sound_enabled"
    private let orderCounterKey  = "shopify_next_order_number"
    private let totalSentKey     = "shopify_total_sent_all_time"

    init() {
        orderCounter    = UserDefaults.standard.integer(forKey: orderCounterKey)
        totalSentAllTime = UserDefaults.standard.integer(forKey: totalSentKey)
        if orderCounter < 1 { orderCounter = 1 }
        nextOrderNumber = orderCounter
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
        if isGloballyEnabled {
            startAll()
        } else {
            stopAll()
            SaleSoundPlayer.shared.stopBackgroundKeepAlive()
        }
    }

    // MARK: - Sound on/off

    func toggleSound() {
        isSoundEnabled.toggle()
        UserDefaults.standard.set(isSoundEnabled, forKey: soundKey)
    }

    // MARK: - Order numbering

    func resetOrderNumbers() {
        fireQueue.sync {
            self.orderCounter = 1
            UserDefaults.standard.set(1, forKey: orderCounterKey)
        }
        DispatchQueue.main.async { self.nextOrderNumber = 1 }
    }

    // MARK: - Scheduling

    func startAll() {
        products.filter(\.isEnabled).forEach { startTimer(for: $0) }
        startPendingBudgetRefresh()
        SaleSoundPlayer.shared.startBackgroundKeepAlive()
    }

    func stopAll() {
        timers.values.forEach { $0.cancel() }
        timers.removeAll()
        pendingRefreshTimer?.cancel()
        pendingRefreshTimer = nil
        SaleSoundPlayer.shared.stopBackgroundKeepAlive()
    }

    private func startTimer(for product: FakeProduct) {
        stopTimer(for: product.id)
        guard product.notificationsPerSecond > 0 else { return }
        let interval = max(1.0 / Double(product.notificationsPerSecond), 0.05)

        let t = DispatchSource.makeTimerSource(queue: fireQueue)
        // First shot almost immediately so turning Live on feels instant.
        t.schedule(deadline: .now() + 0.2, repeating: interval)
        t.setEventHandler { [weak self] in
            self?.fire(product)
        }
        t.resume()
        timers[product.id] = t
    }

    private func stopTimer(for id: UUID) {
        timers[id]?.cancel()
        timers.removeValue(forKey: id)
    }

    // Track how many requests are still queued so we never blow past the
    // 64-request cap (the reason 20/s previously stalled after a few seconds).
    private func startPendingBudgetRefresh() {
        guard pendingRefreshTimer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: fireQueue)
        t.schedule(deadline: .now() + 0.5, repeating: 0.5)
        t.setEventHandler { [weak self] in
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                guard let self else { return }
                self.fireQueue.async {
                    self.schedulingBudget = max(0, 50 - requests.count)
                }
            }
        }
        t.resume()
        pendingRefreshTimer = t
    }

    private func fire(_ product: FakeProduct) {
        let orderNum = orderCounter
        orderCounter += 1
        UserDefaults.standard.set(orderCounter, forKey: orderCounterKey)
        let playSound = isSoundEnabled

        if schedulingBudget > 0 {
            schedulingBudget -= 1
            scheduleNotification(product: product, orderNumber: orderNum)
        }

        if playSound {
            SaleSoundPlayer.shared.play()
        }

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
            if self.log.count > 300 { self.log.removeLast(self.log.count - 300) }
            self.totalSentAllTime += 1
            UserDefaults.standard.set(self.totalSentAllTime, forKey: self.totalSentKey)
            self.nextOrderNumber = self.orderCounter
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

        // Explicitly attach the Shopify bag icon so the banner always shows it,
        // independent of any cached bundle-icon state on the device.
        if let iconURL = Bundle.main.url(forResource: "AppIcon60x60@3x", withExtension: "png"),
           let attachment = try? UNNotificationAttachment(
               identifier: "shopify-icon-\(orderNumber)",
               url: iconURL,
               options: nil
           ) {
            content.attachments = [attachment]
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "order-\(orderNumber)-\(UUID().uuidString)",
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
        UserDefaults.standard.set(isSoundEnabled, forKey: soundKey)
    }

    private func load() {
        isGloballyEnabled = UserDefaults.standard.bool(forKey: enabledKey)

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
