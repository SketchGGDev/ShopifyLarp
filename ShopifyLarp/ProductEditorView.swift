//
//  ProductEditorView.swift
//  ShopifyLarp
//
//  Add / edit a fake product with full customisation.
//

import SwiftUI

struct ProductEditorView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var store: NotificationStore

    let product: FakeProduct?

    @State private var name: String
    @State private var price: String
    @State private var storeName: String
    @State private var notifsPerSecond: Double
    @State private var showDeleteAlert = false

    // Rate presets
    private let presets: [(String, Double)] = [
        ("0.1/s",  0.1),
        ("0.2/s",  0.2),
        ("0.5/s",  0.5),
        ("1/s",    1.0),
        ("2/s",    2.0),
        ("5/s",    5.0),
        ("10/s",   10.0),
        ("20/s",   20.0),
    ]
    @State private var selectedPreset: Double = 0.2

    init(product: FakeProduct?) {
        self.product = product
        _name           = State(initialValue: product?.name ?? "")
        _price          = State(initialValue: product != nil ? String(format: "%.2f", product!.price) : "")
        _storeName      = State(initialValue: product?.storeName ?? "")
        _notifsPerSecond = State(initialValue: product?.notificationsPerSecond ?? 0.2)
        _selectedPreset  = State(initialValue: product?.notificationsPerSecond ?? 0.2)
    }

    var isEditing: Bool { product != nil }

    private var isValid: Bool {
        !name.isEmpty && !storeName.isEmpty && (Double(price) ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red:0.07,green:0.07,blue:0.08).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {

                        // Preview notification
                        notificationPreview

                        // Form
                        VStack(spacing: 20) {
                            formSection("Product Details") {
                                editorField("Product name", placeholder: "e.g. Looksmaxxing Guide", text: $name)
                                editorField("Store name",   placeholder: "e.g. Looksmaxxing",       text: $storeName)
                                priceField
                            }

                            formSection("Notification Rate") {
                                rateSelector
                                rateSlider
                                rateDescription
                            }
                        }
                        .padding(.horizontal, 20)

                        // Delete button (edit mode)
                        if isEditing {
                            Button(role: .destructive) { showDeleteAlert = true } label: {
                                Label("Delete Product", systemImage: "trash")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.red)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(Color.red.opacity(0.10))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .padding(.horizontal, 20)
                        }

                        Spacer(minLength: 40)
                    }
                    .padding(.top, 20)
                }
            }
            .navigationTitle(isEditing ? "Edit Product" : "New Product")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundColor(.white)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add") {
                        saveProduct()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isValid
                        ? Color(red:0.55,green:0.80,blue:0.20)
                        : Color(white:0.3))
                    .disabled(!isValid)
                }
            }
            .alert("Delete Product", isPresented: $showDeleteAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    if let p = product { store.delete(p) }
                    dismiss()
                }
            } message: {
                Text("Remove this product and stop its notifications?")
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Notification preview

    private var notificationPreview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Preview")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color(white:0.4))
                .padding(.horizontal, 20)

            // Realistic iOS notification banner
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(red:0.55,green:0.80,blue:0.20))
                        .frame(width: 36, height: 36)
                    Text("S")
                        .font(.system(size: 20, weight: .black))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Order #\(store.nextOrderNumber)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        Text("now")
                            .font(.system(size: 11))
                            .foregroundColor(Color(white:0.4))
                    }
                    Text("from Shopify")
                        .font(.system(size: 12))
                        .foregroundColor(Color(white:0.55))
                    Text("\(previewPrice), 1 item from Online Store · \(storeName.isEmpty ? "Your Store" : storeName)")
                        .font(.system(size: 12))
                        .foregroundColor(Color(white:0.55))
                        .lineLimit(1)
                }
            }
            .padding(14)
            .background(Color(white:0.14))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 20)
        }
    }

    private var previewPrice: String {
        if let v = Double(price) { return String(format: "$%.2f", v) }
        return "$0.00"
    }

    // MARK: Form helpers

    @ViewBuilder
    private func formSection(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color(white:0.4))
                .padding(.leading, 4)

            VStack(spacing: 1) {
                content()
            }
            .background(Color(white:0.09))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func editorField(_ label: String, placeholder: String, text: Binding<String>) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(Color(white:0.5))
                .frame(width: 120, alignment: .leading)
            TextField(placeholder, text: text)
                .font(.system(size: 14))
                .foregroundColor(.white)
                .tint(Color(red:0.55,green:0.80,blue:0.20))
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }

    private var priceField: some View {
        HStack {
            Text("Price")
                .font(.system(size: 14))
                .foregroundColor(Color(white:0.5))
                .frame(width: 120, alignment: .leading)
            HStack(spacing: 4) {
                Text("$").foregroundColor(Color(white:0.4))
                TextField("39.99", text: $price)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .tint(Color(red:0.55,green:0.80,blue:0.20))
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }

    private var rateSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.1) { label, value in
                    if value > 0 {
                        Button {
                            notifsPerSecond = value
                            selectedPreset  = value
                        } label: {
                            Text(label)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(abs(notifsPerSecond - value) < 0.001 ? .black : .white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(abs(notifsPerSecond - value) < 0.001
                                    ? Color(red:0.55,green:0.80,blue:0.20)
                                    : Color(white:0.14))
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private var rateSlider: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Fine tune")
                    .font(.system(size: 12))
                    .foregroundColor(Color(white:0.4))
                Spacer()
                Text(String(format: "%.2f / sec", notifsPerSecond))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(Color(red:0.55,green:0.80,blue:0.20))
            }
            Slider(value: $notifsPerSecond, in: 0.05...20.0, step: 0.05)
                .tint(Color(red:0.55,green:0.80,blue:0.20))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var rateDescription: some View {
        let interval = 1.0 / notifsPerSecond
        let desc: String
        if interval < 1 {
            desc = "\(String(format: "%.1f", notifsPerSecond)) notifications per second"
        } else if interval < 60 {
            desc = "1 notification every \(String(format: "%.1f", interval)) seconds"
        } else {
            desc = "1 notification every \(Int(interval/60)) minute(s)"
        }
        return Text(desc)
            .font(.system(size: 12))
            .foregroundColor(Color(white:0.35))
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Save

    private func saveProduct() {
        guard let priceVal = Double(price) else { return }
        if var existing = product {
            existing.name                  = name
            existing.price                 = priceVal
            existing.storeName             = storeName
            existing.notificationsPerSecond = notifsPerSecond
            store.update(existing)
        } else {
            let p = FakeProduct(
                name: name,
                price: priceVal,
                storeName: storeName,
                notificationsPerSecond: notifsPerSecond
            )
            store.addProduct(p)
        }
        dismiss()
    }
}
