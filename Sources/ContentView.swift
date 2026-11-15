import SwiftUI

// MARK: - Preorder Schedule

// The website has no closed state — it always shows "Preorders Open" and lets
// the server reject anything illegal (lead time, Wed–Sat only, capacity). This
// used to model the old Sunday market, and forceClosed = true meant the app
// could never place an order at all.
enum PreorderSchedule {
    static var isOpen: Bool { true }

}

// MARK: - Brand Colors

enum BrandColors {
    static let darkSoft = Color(red: 0.145, green: 0.133, blue: 0.125) // #252220
    static let teal = Color(red: 0.031, green: 0.569, blue: 0.702) // #0891B3

    // Neutral surfaces use white plus opacity of the two supplied colors.
    static let ivory = Color.white
    static let creamLight = Color.white
    static let oat = darkSoft.opacity(0.10)
    static let dark = darkSoft
    static let textMuted = darkSoft.opacity(0.80)
    static let divider = darkSoft.opacity(0.12)
    static let cardShadow = darkSoft.opacity(0.10)
}

// MARK: - Shared Surface Helpers

struct PremiumCard: ViewModifier {
    var radius: CGFloat = 24
    var shadow: Double = 0.10

    func body(content: Content) -> some View {
        content
            .background(BrandColors.creamLight)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(.white.opacity(0.75), lineWidth: 1)
            )
            .shadow(color: BrandColors.dark.opacity(shadow), radius: 18, x: 0, y: 10)
    }
}

extension View {
    func premiumCard(radius: CGFloat = 24, shadow: Double = 0.10) -> some View {
        modifier(PremiumCard(radius: radius, shadow: shadow))
    }
}

// MARK: - Content View (Tab Container)

struct ContentView: View {
    @EnvironmentObject var store: OrderStore
    @State private var selectedTab = 0
    @State private var showingAccount = false

    var body: some View {
        TabView(selection: $selectedTab) {
            MenuView(showingAccount: $showingAccount)
                .tabItem {
                    Label("Order", systemImage: "bag.fill")
                }
                .tag(0)

            OrderHistoryView(showingAccount: $showingAccount)
                .tabItem {
                    Label("My Orders", systemImage: "list.bullet.clipboard")
                }
                .tag(1)
        }
        .tint(BrandColors.teal)
        .sheet(isPresented: $showingAccount) {
            AccountView()
                .environmentObject(store)
        }
        .task {
            await store.loadOrders()
            // Headless verification: SIMCTL_CHILD_SKIP_PUSH_PROMPT=1 keeps the
            // system alert from blocking simctl screenshots. Unset in production,
            // so normal users still get the prompt on first launch.
            if ProcessInfo.processInfo.environment["SKIP_PUSH_PROMPT"] != "1" {
                PushNotificationManager.shared.requestPermission()
            }
        }
    }
}

// MARK: - Inventory Bar

// MARK: - Branded Header

struct BrandedHeader: View {
    var bagelCount: Int? = nil
    var bagelSubtotal: Double? = nil
    var onBagTap: (() -> Void)? = nil
    var showingAccount: Binding<Bool>? = nil

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                if let logo = UIImage(named: "gb-shaded") {
                    Image(uiImage: logo)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 72)
                        .shadow(color: .black.opacity(0.22), radius: 10, y: 6)
                }

                Spacer()

                if let count = bagelCount, count > 0 {
                    Button {
                        onBagTap?()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bag.fill")
                                .font(.caption)
                            Text("\(count)")
                                .font(.caption.bold().monospacedDigit())
                            if let sub = bagelSubtotal {
                                Text(BagelPricing.formattedPrice(sub))
                                    .font(.caption.bold().monospacedDigit())
                            }
                        }
                        .foregroundStyle(BrandColors.dark)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(BrandColors.teal)
                        .clipShape(Capsule())
                        .shadow(color: BrandColors.teal.opacity(0.24), radius: 10, y: 5)
                    }
                    .buttonStyle(.plain)
                }

                if let showingAccount {
                    Button {
                        showingAccount.wrappedValue = true
                    } label: {
                        Group {
                            if AccountManager.shared.isLoggedIn, let user = AccountManager.shared.user {
                                Text(user.initials)
                                    .font(.caption.bold())
                                    .foregroundStyle(BrandColors.dark)
                            } else {
                                Image(systemName: "person.fill")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(width: 38, height: 38)
                        .background(AccountManager.shared.isLoggedIn ? BrandColors.teal : .white.opacity(0.14))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

        }
        .padding(.horizontal, 20)
        .padding(.top, 30)
        .padding(.bottom, 10)
        .background(BrandColors.darkSoft)
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var light: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Capsule()
                .fill(
                    BrandColors.teal
                )
                .frame(width: 5, height: subtitle == nil ? 22 : 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.bagel(size: 25))
                    .foregroundStyle(light ? .white : BrandColors.dark)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(light ? .white.opacity(0.62) : BrandColors.textMuted)
                }
            }
            Spacer()
        }
    }
}
