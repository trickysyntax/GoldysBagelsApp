import SwiftUI
import StripePaymentSheet
import StripeApplePay
import PassKit

struct CheckoutView: View {
    @EnvironmentObject var store: OrderStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingConfirmation = false
    @State private var confirmedOrderId: String?
    @State private var errorMessage: String?
    @State private var paymentSheet: PaymentSheet?
    @State private var paymentIntentSecret: String?
    @State private var canShowApplePay = false

    let tipOptions: [Double] = [0, 2, 5]

    var body: some View {
        // The sheet paints its own light background (BrandColors.ivory), but
        // TextField, placeholder colours and default text colour follow the
        // system scheme — in dark mode that yields black fields, white-on-pale
        // tip labels and borders that vanish. Pin the whole sheet to light.
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    orderSummary
                    customerInfoSection
                    tipSection
                    totalSection
                    paymentButtons
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(BrandColors.teal)
                            .padding(.horizontal)
                    }
                }
                .padding()
                .padding(.top, 8)
            }
            .background(BrandColors.ivory)
            .preferredColorScheme(.light)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Checkout")
                        .font(.bagel(size: 17).weight(.bold))
                        .foregroundStyle(BrandColors.dark)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(BrandColors.textMuted)
                }
            }
        }
        .sheet(isPresented: $showingConfirmation) {
            if let orderId = confirmedOrderId {
                OrderConfirmationView(orderId: orderId)
                    .environmentObject(store)
            }
        }
    }

    // MARK: - Order Summary

    private var orderSummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Your Order")

            VStack(spacing: 8) {
                ForEach(store.orderItems) { item in
                    HStack {
                        Text("\(item.quantity)× \(item.name)")
                            .font(.subheadline)
                            .foregroundStyle(BrandColors.dark)
                        Spacer()
                    }
                }
                if let day = store.selectedPickupDay {
                    Divider()
                    HStack {
                        Text("Pickup")
                            .font(.subheadline)
                            .foregroundStyle(BrandColors.textMuted)
                        Spacer()
                        Text(day.label)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(BrandColors.dark)
                    }
                }
            }
            .padding(16)
            .background(BrandColors.creamLight)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - Customer Info

    private var customerInfoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Pickup Details")

            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "person.fill")
                        .foregroundStyle(BrandColors.textMuted)
                    TextField("Your name", text: $store.customerName)
                        .textFieldStyle(.roundedBorder)
                }

                HStack(spacing: 8) {
                    Image(systemName: "phone.fill")
                        .foregroundStyle(BrandColors.textMuted)
                    TextField("Phone number", text: $store.customerPhone)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.phonePad)
                }

                HStack(spacing: 8) {
                    Image(systemName: "note.text")
                        .foregroundStyle(BrandColors.textMuted)
                    TextField("Special notes (optional)", text: $store.specialNotes, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(2...4)
                }
            }
        }
    }

    // MARK: - Tip

    private var tipSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Add a tip", subtitle: "Support your local bagel makers")

            HStack(spacing: 10) {
                ForEach(tipOptions, id: \.self) { tip in
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            store.tipAmount = tip
                        }
                    } label: {
                        Text(tip == 0 ? "No tip" : BagelPricing.formattedPrice(tip))
                            .font(.subheadline.bold())
                            // explicit colours: on a light fill the selected
                            // label used to inherit white and disappear
                            .foregroundStyle(store.tipAmount == tip ? .white : BrandColors.dark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(store.tipAmount == tip ? BrandColors.teal : BrandColors.oat)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(store.tipAmount == tip ? BrandColors.teal : BrandColors.darkSoft.opacity(0.30),
                                            lineWidth: store.tipAmount == tip ? 2 : 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Total

    private var totalSection: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Subtotal")
                Spacer()
                Text(BagelPricing.formattedPrice(store.subtotal))
            }
            .font(.subheadline)
            .foregroundStyle(BrandColors.textMuted)

            if store.tipAmount > 0 {
                HStack {
                    Text("Tip")
                    Spacer()
                    Text(BagelPricing.formattedPrice(store.tipAmount))
                }
                .font(.subheadline)
                .foregroundStyle(BrandColors.textMuted)
            }

            Divider()
                .overlay(BrandColors.divider)

            HStack {
                Text("Total")
                    .font(.headline)
                Spacer()
                Text(BagelPricing.formattedPrice(store.total))
                    .font(.title2.bold())
                    .foregroundStyle(BrandColors.teal)
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Payment Buttons

    private var paymentButtons: some View {
        VStack(spacing: 12) {
            // Apple Pay button (primary) — native PassKit button
            if StripeAPI.deviceSupportsApplePay() {
                Button {
                    Task { await startApplePayCheckout() }
                } label: {
                    // Use SwiftUI representation of PKPaymentButton
                    HStack(spacing: 6) {
                        Image(systemName: "apple.logo")
                            .font(.title3)
                        Text("Pay")
                            .font(.headline)
                        Image(systemName: "creditcard.fill")
                            .font(.title3)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!store.canCheckout || store.isProcessing)
            }

            // Card payment button (secondary)
            Button {
                Task { await startCardCheckout() }
            } label: {
                HStack(spacing: 8) {
                    if store.isProcessing {
                        ProgressView()
                            .tint(BrandColors.dark)
                    } else {
                        Image(systemName: "creditcard.fill")
                            .font(.headline)
                    }
                    Text(store.isProcessing ? "Processing..." : "Pay with card")
                        .font(.headline)
                }
                .foregroundStyle(BrandColors.dark)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(BrandColors.creamLight)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(BrandColors.darkSoft.opacity(0.30), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .disabled(!store.canCheckout || store.isProcessing)
        }
    }

    // MARK: - Apple Pay Checkout

    private func startApplePayCheckout() async {
        errorMessage = nil
        store.isProcessing = true
        store.saveCustomerInfo()

        do {
            let response = try await APIClient.shared.createPaymentIntent(
                name: store.customerName,
                phone: store.customerPhone,
                notes: store.specialNotes,
                items: store.orderItems,
                totalBagels: store.totalBagels,
                tipAmount: store.tipAmount,
                userId: UserDefaults.standard.string(forKey: "serverUserId"),
                pickupDate: store.selectedPickupDate,
                email: AccountManager.shared.user?.email
            )

            paymentIntentSecret = response.client_secret

            await MainActor.run {
                var config = PaymentSheet.Configuration()
                config.merchantDisplayName = "Goldy's Bagels"
                config.allowsDelayedPaymentMethods = true
                config.applePay = PaymentSheet.ApplePayConfiguration(
                    merchantId: "merchant.com.goldysbagels.app",
                    merchantCountryCode: "US",
                    buttonType: .buy
                )

                if let secret = paymentIntentSecret {
                    paymentSheet = PaymentSheet(paymentIntentClientSecret: secret, configuration: config)
                }

                presentPaymentSheet(orderId: response.order_id)
            }
        } catch {
            errorMessage = error.localizedDescription
            store.isProcessing = false
        }
    }

    // MARK: - Card Checkout

    private func startCardCheckout() async {
        errorMessage = nil
        store.isProcessing = true
        store.saveCustomerInfo()

        do {
            let response = try await APIClient.shared.createPaymentIntent(
                name: store.customerName,
                phone: store.customerPhone,
                notes: store.specialNotes,
                items: store.orderItems,
                totalBagels: store.totalBagels,
                tipAmount: store.tipAmount,
                pickupDate: store.selectedPickupDate,
                email: AccountManager.shared.user?.email
            )

            paymentIntentSecret = response.client_secret

            await MainActor.run {
                var config = PaymentSheet.Configuration()
                config.merchantDisplayName = "Goldy's Bagels"
                config.allowsDelayedPaymentMethods = true

                if let secret = paymentIntentSecret {
                    paymentSheet = PaymentSheet(paymentIntentClientSecret: secret, configuration: config)
                }

                presentPaymentSheet(orderId: response.order_id)
            }
        } catch {
            errorMessage = error.localizedDescription
            store.isProcessing = false
        }
    }

    // MARK: - Present Payment Sheet

    private func presentPaymentSheet(orderId: String) {
        guard let sheet = paymentSheet else {
            errorMessage = "Couldn't initialize payment."
            store.isProcessing = false
            return
        }

        guard let rootVC = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController })
            .first else {
            errorMessage = "Couldn't initialize payment."
            store.isProcessing = false
            return
        }
        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }

        sheet.present(from: topVC) { result in
            switch result {
            case .completed:
                store.isProcessing = false
                confirmedOrderId = orderId
                showingConfirmation = true
                PushNotificationManager.shared.ensureRegistered()
            case .canceled:
                store.isProcessing = false
            case .failed(let error):
                store.isProcessing = false
                errorMessage = error.localizedDescription
            }
        }
    }
}