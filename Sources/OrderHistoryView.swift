import SwiftUI

struct OrderHistoryView: View {
    @EnvironmentObject var store: OrderStore
    @Binding var showingAccount: Bool

    var body: some View {
        ZStack {
            BrandColors.darkSoft
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                BrandedHeader(bagelCount: nil, showingAccount: $showingAccount)

                if store.orders.isEmpty {
                    emptyState
                        .frame(minHeight: 500)
                } else {
                    VStack(spacing: 12) {
                        ForEach(store.orders) { order in
                            OrderCard(order: order)
                        }
                    }
                    .padding(.top, 20)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
        }
        }
        .background(BrandColors.darkSoft)
        .refreshable {
            await store.loadOrders()
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()

            Circle()
                .fill(BrandColors.darkSoft.opacity(0.6))
                .frame(width: 96, height: 96)
                .overlay(
                    Text("🥯").font(.system(size: 44))
                )

            Text("No orders yet")
                .font(.bagel(size: 17).weight(.bold))
                .foregroundStyle(.white)

            Text("Your preorders will appear here once you place your first order.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
    }
}

// MARK: - Order Card

struct OrderCard: View {
    let order: Order

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Status + date
            HStack {
                statusBadge
                Spacer()
                Text(order.formattedPickupDate)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
            }

            // Items
            Text(order.itemsDescription)
                .font(.subheadline)
                .foregroundStyle(.white)

            // Total + bagel count
            HStack {
                Text("\(order.totalBagels) bagels")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
                Spacer()
                Text(BagelPricing.formattedPrice(order.total))
                    .font(.subheadline.bold())
                    .foregroundStyle(BrandColors.teal)
            }

            // Progress timeline
            statusTimeline
        }
        .padding(16)
        .background(BrandColors.darkSoft.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Status Badge

    private var statusBadge: some View {
        HStack(spacing: 5) {
            Text(order.status.emoji)
                .font(.caption2)
            Text(order.status.displayName)
                .font(.caption.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(order.status.swiftUIColor.opacity(0.15))
        .foregroundStyle(order.status.swiftUIColor)
        .clipShape(Capsule())
    }

    // MARK: - Status Timeline

    private var statusTimeline: some View {
        let allStatuses: [OrderStatus] = [.pending, .paid, .inOven, .ready, .pickedUp]
        let currentIndex = allStatuses.firstIndex(of: order.status) ?? 0

        return HStack(spacing: 0) {
            ForEach(Array(allStatuses.enumerated()), id: \.offset) { idx, status in
                HStack(spacing: 0) {
                    Circle()
                        .fill(idx <= currentIndex ? BrandColors.teal : BrandColors.divider)
                        .frame(width: 10, height: 10)

                    if idx < allStatuses.count - 1 {
                        Rectangle()
                            .fill(idx < currentIndex ? BrandColors.teal : BrandColors.divider)
                            .frame(height: 2)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}