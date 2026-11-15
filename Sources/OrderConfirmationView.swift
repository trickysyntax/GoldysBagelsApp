import SwiftUI

struct OrderConfirmationView: View {
    @EnvironmentObject var store: OrderStore
    @Environment(\.dismiss) private var dismiss
    let orderId: String

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Gold checkmark seal
            ZStack {
                Circle()
                    .fill(BrandColors.teal.opacity(0.12))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(BrandColors.teal)
                    .frame(width: 72, height: 72)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                    )
                    .shadow(color: BrandColors.teal.opacity(0.4), radius: 12, y: 4)
            }

            // Title
            VStack(spacing: 6) {
                Text("Preorder Confirmed!")
                    .font(.bagel(size: 24).weight(.bold))
                    .foregroundStyle(BrandColors.dark)
                Text("We'll have your bagels ready at Blue Sky Organic Farms")
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.textMuted)
            }

            // Order details card
            VStack(spacing: 14) {
                detailRow(label: "Order ID", value: String(orderId.prefix(8)).uppercased())
                Divider().overlay(BrandColors.divider)
                detailRow(label: "Bagels", value: "\(store.totalBagels)")
                Divider().overlay(BrandColors.divider)
                detailRow(label: "Total", value: BagelPricing.formattedPrice(store.total))
                Divider().overlay(BrandColors.divider)
                detailRow(label: "Name", value: store.customerName)
                Divider().overlay(BrandColors.divider)
                detailRow(label: "Pickup", value: store.selectedPickupDay?.label ?? "Blue Sky Organic Farms, Litchfield Park")
            }
            .padding(20)
            .background(BrandColors.creamLight)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)

            Spacer()

            // Done button
            Button {
                store.resetOrder()
                Task { await store.loadOrders() }
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(BrandColors.teal)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .shadow(color: BrandColors.teal.opacity(0.3), radius: 8, y: 4)
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(BrandColors.ivory)
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(BrandColors.textMuted)
            Spacer()
            Text(value)
                .font(.subheadline.bold())
                .foregroundStyle(BrandColors.dark)
        }
    }
}