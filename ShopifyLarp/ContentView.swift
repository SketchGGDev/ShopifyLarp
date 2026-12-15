//
//  ContentView.swift
//  ShopifyLarp
//
//  Main screen: global toggle + sound toggle + product list + live log
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: NotificationStore
    @State private var showAddProduct      = false
    @State private var editProduct: FakeProduct? = nil
    @State private var showPermissionAlert = false
    @State private var selectedTab         = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.07, green: 0.07, blue: 0.08).ignoresSafeArea()

                VStack(spacing: 0) {
                    headerBar
                    controlStrip          // Live + Sound toggles
                    tabPicker
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)

                    if selectedTab == 0 {
                        productsTab
                    } else {
                        logTab
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showAddProduct) {
                ProductEditorView(product: nil)
            }
            .sheet(item: $editProduct) { p in
                ProductEditorView(product: p)
            }
            .alert("Enable Notifications", isPresented: $showPermissionAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow notifications in Settings to receive fake Shopify order alerts.")
            }
        }
        .tint(Color(red: 0.55, green: 0.80, blue: 0.20))
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 14) {
            // Shopify S badge
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(red: 0.55, green: 0.80, blue: 0.20))
                    .frame(width: 38, height: 38)
                Text("S")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Shopify")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                Text("Order Notifications")
                    .font(.system(size: 12))
                    .foregroundColor(Color(white: 0.45))
            }

            Spacer()

            // Add product button
            Button { showAddProduct = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Color(white: 0.14))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    // MARK: - Control strip (Live toggle + Sound toggle side by side)

    private var controlStrip: some View {
        HStack(spacing: 10) {
            // ── Live / Off ───────────────────────────────────────────────────
            Button { handleToggle() } label: {
                HStack(spacing: 8) {
                    // Animated dot
                    ZStack {
                        if store.isGloballyEnabled {
                            Circle()
                                .fill(Color(red:0.55,green:0.80,blue:0.20).opacity(0.3))
                                .frame(width: 16, height: 16)
                                .scaleEffect(store.isGloballyEnabled ? 1.4 : 1.0)
                                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                                           value: store.isGloballyEnabled)
                        }
                        Circle()
                            .fill(store.isGloballyEnabled
                                  ? Color(red:0.55,green:0.80,blue:0.20)
                                  : Color(white:0.30))
                            .frame(width: 8, height: 8)
                    }
                    .frame(width: 16, height: 16)

                    Text(store.isGloballyEnabled ? "Live" : "Off")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(store.isGloballyEnabled
                                         ? Color(red:0.55,green:0.80,blue:0.20)
                                         : Color(white:0.50))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    store.isGloballyEnabled
                        ? Color(red:0.55,green:0.80,blue:0.20).opacity(0.12)
                        : Color(white:0.09)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(
                            store.isGloballyEnabled
                                ? Color(red:0.55,green:0.80,blue:0.20).opacity(0.35)
                                : Color(white:0.12),
                            lineWidth: 1
                        )
                )
            }
            .buttonStyle(PlainButtonStyle())

            // ── Sound toggle ─────────────────────────────────────────────────
            Button { store.toggleSound() } label: {
                HStack(spacing: 8) {
                    Image(systemName: store.isSoundEnabled
                          ? "speaker.wave.2.fill"
                          : "speaker.slash.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(store.isSoundEnabled
                                         ? Color(red:0.55,green:0.80,blue:0.20)
                                         : Color(white:0.35))

                    Text(store.isSoundEnabled ? "Sound On" : "Sound Off")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(store.isSoundEnabled
                                         ? Color(red:0.55,green:0.80,blue:0.20)
                                         : Color(white:0.40))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    store.isSoundEnabled
                        ? Color(red:0.55,green:0.80,blue:0.20).opacity(0.12)
                        : Color(white:0.09)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(
                            store.isSoundEnabled
                                ? Color(red:0.55,green:0.80,blue:0.20).opacity(0.35)
                                : Color(white:0.12),
                            lineWidth: 1
                        )
                )
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 2)
    }

    // MARK: - Tab picker

    private var tabPicker: some View {
        HStack(spacing: 0) {
            tabButton("Products", index: 0)
            tabButton("Live Log", index: 1)
        }
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        Button {
            withAnimation(.spring(response: 0.3)) { selectedTab = index }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(selectedTab == index ? .white : Color(white: 0.45))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    selectedTab == index
                        ? Color(red:0.55,green:0.80,blue:0.20).opacity(0.20)
                        : Color.clear
                )
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Products tab

    private var productsTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                statsRow.padding(.top, 4)

                if store.products.isEmpty {
                    emptyState
                } else {
                    ForEach(store.products) { product in
                        ProductCard(product: product) {
                            editProduct = product
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            StatTile(
                label: "Total Sent",
                value: "\(store.totalSentAllTime)",
                icon: "bell.fill",
                color: Color(red:0.55,green:0.80,blue:0.20)
            )
            StatTile(
                label: "Products",
                value: "\(store.products.count)",
                icon: "shippingbox.fill",
                color: Color(red:0.3,green:0.6,blue:1.0)
            )
            StatTile(
                label: "Next Order",
                value: "#\(store.nextOrderNumber)",
                icon: "number.fill",
                color: Color(red:1.0,green:0.75,blue:0.25)
            )
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "shippingbox")
                .font(.system(size: 48, weight: .light))
                .foregroundColor(Color(white: 0.25))
            Text("No products yet")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Color(white: 0.35))
            Text("Tap + to add a fake product\nand start sending order notifications.")
                .font(.system(size: 14))
                .foregroundColor(Color(white: 0.3))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            Button { showAddProduct = true } label: {
                Label("Add Product", systemImage: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24).padding(.vertical, 12)
                    .background(Color(red:0.55,green:0.80,blue:0.20))
                    .clipShape(Capsule())
            }
        }
        .padding(.top, 60)
    }

    // MARK: - Log tab

    private var logTab: some View {
        Group {
            if store.log.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "bell.slash")
                        .font(.system(size: 44, weight: .light))
                        .foregroundColor(Color(white: 0.22))
                    Text("No notifications sent yet")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(Color(white: 0.3))
                    Text("Enable a product and tap Live to start.")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.28))
                }
                .padding(.top, 80)
                Spacer()
            } else {
                VStack(spacing: 0) {
                    // Header + clear / reset controls
                    HStack {
                        Text("\(store.log.count) notifications · next #\(store.nextOrderNumber)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(Color(white: 0.35))
                        Spacer()
                        Button {
                            store.resetOrderNumbers()
                        } label: {
                            Text("Reset #")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color(white: 0.4))
                        }
                        Button {
                            withAnimation { store.log.removeAll() }
                        } label: {
                            Text("Clear")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color(white: 0.4))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)

                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 1) {
                            ForEach(store.log) { entry in
                                LogRow(entry: entry)
                            }
                        }
                        .padding(.bottom, 40)
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func handleToggle() {
        if store.notificationPermission == .denied {
            showPermissionAlert = true
            return
        }
        if store.notificationPermission == .notDetermined {
            store.requestPermission { granted in
                if granted { store.toggleGlobal() }
            }
        } else {
            store.toggleGlobal()
        }
    }
}

// MARK: - Stat tile

struct StatTile: View {
    let label: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(color)
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(Color(white: 0.45))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(white: 0.09))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Product card

struct ProductCard: View {
    @EnvironmentObject var store: NotificationStore
    let product: FakeProduct
    let onEdit: () -> Void

    private var rateText: String {
        let r = product.notificationsPerSecond
        if r >= 1 {
            return r == r.rounded() ? "\(Int(r))/s" : String(format: "%.1f/s", r)
        }
        let secs = 1.0 / r
        if secs < 60 { return "every \(String(format: "%.0f", secs))s" }
        return "every \(Int(secs/60))m"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                // Green S badge
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(product.isEnabled
                              ? Color(red:0.55,green:0.80,blue:0.20).opacity(0.18)
                              : Color(white:0.10))
                        .frame(width: 46, height: 46)
                    Text("S")
                        .font(.system(size: 24, weight: .black))
                        .foregroundColor(product.isEnabled
                                         ? Color(red:0.55,green:0.80,blue:0.20)
                                         : Color(white:0.3))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(product.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(product.priceFormatted)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(red:0.55,green:0.80,blue:0.20))
                        Text("·").foregroundColor(Color(white:0.3))
                        Text(product.storeName)
                            .font(.system(size: 12))
                            .foregroundColor(Color(white:0.5))
                            .lineLimit(1)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Toggle("", isOn: Binding(
                        get: { product.isEnabled },
                        set: { val in var u = product; u.isEnabled = val; store.update(u) }
                    ))
                    .labelsHidden()
                    .tint(Color(red:0.55,green:0.80,blue:0.20))
                    .scaleEffect(0.82)

                    Text(rateText)
                        .font(.system(size: 10))
                        .foregroundColor(Color(white:0.4))
                }
            }
            .padding(14)

            // Bottom stats bar
            HStack(spacing: 0) {
                bottomStat("Sent",   "\(product.totalSent)")
                Divider().background(Color(white:0.14)).frame(height: 24)
                bottomStat("Rate",   rateText)
                Divider().background(Color(white:0.14)).frame(height: 24)
                Button(action: onEdit) {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil").font(.system(size: 11))
                        Text("Edit").font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(Color(white:0.45))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(PlainButtonStyle())
            }
            .background(Color(white:0.065))
        }
        .background(Color(white:0.09))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func bottomStat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(Color(white:0.4))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - Log row

struct LogRow: View {
    let entry: NotificationLog

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(red:0.55,green:0.80,blue:0.20))
                    .frame(width: 36, height: 36)
                Text("S")
                    .font(.system(size: 20, weight: .black))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Order #\(entry.orderNumber)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                Text("from Shopify")
                    .font(.system(size: 12))
                    .foregroundColor(Color(white:0.5))
                Text("\(String(format:"$%.2f",entry.price)), 1 item from Online Store · \(entry.storeName)")
                    .font(.system(size: 12))
                    .foregroundColor(Color(white:0.5))
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.clockTime)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(Color(white:0.35))
                Text(entry.timeAgo)
                    .font(.system(size: 10))
                    .foregroundColor(Color(white:0.28))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(white:0.065))
    }
}
