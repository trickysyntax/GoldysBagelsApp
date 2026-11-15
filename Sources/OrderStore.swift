import Foundation
import SwiftUI

// MARK: - Order Store (ObservableObject)

class OrderStore: ObservableObject {
    @Published var quantities: [String: Int] = [:]
    @Published var customerName: String = UserDefaults.standard.string(forKey: "customerName") ?? ""
    @Published var customerPhone: String = UserDefaults.standard.string(forKey: "customerPhone") ?? ""
    @Published var specialNotes: String = ""
    @Published var tipAmount: Double = 0
    @Published var orders: [Order] = []
    @Published var lastPaymentError: String?
    @Published var isProcessing = false

    // Pickup day selection (from GET /api/pickup-days — same source as the site)
    @Published var pickupDays: [PickupDay] = []
    @Published var selectedPickupDate: String? = nil

    // Dynamic varieties from API
    @Published var varieties: [BagelVariety] = BagelVariety.all
    @Published var shmears: [BagelVariety] = []

    // MARK: - Computed

    static let maxBagels = 24

    var totalBagels: Int {
        quantities.values.reduce(0, +)
    }

    var subtotal: Double {
        BagelPricing.calculateTotal(bagelCount: totalBagels)
    }

    var total: Double {
        subtotal + tipAmount
    }

    /// How many more bagels may still be added — this is what the site's
    /// "Choose up to N more" line reports.
    var remainingToPick: Int {
        Self.maxBagels - totalBagels
    }

    var canCheckout: Bool {
        totalBagels > 0
            && !customerName.isEmpty
            && !customerPhone.isEmpty
            && selectedPickupDate != nil
    }

    // MARK: - Quantity Management

    func quantity(for variety: BagelVariety) -> Int {
        quantities[variety.id] ?? 0
    }

    func increment(_ variety: BagelVariety) {
        guard remainingToPick > 0 else { return }
        quantities[variety.id] = (quantities[variety.id] ?? 0) + 1
    }

    var selectedPickupDay: PickupDay? {
        pickupDays.first { $0.date == selectedPickupDate }
    }

    func fetchPickupDays() async {
        do {
            let payload = try await APIClient.shared.getPickupDays()
            DispatchQueue.main.async {
                self.pickupDays = payload.pickupDays.filter { !$0.full }
                if self.selectedPickupDate == nil {
                    self.selectedPickupDate = self.pickupDays.first?.date
                }
            }
        } catch {
            // keep defaults — the site's copy stays visible either way
        }
    }

    func decrement(_ variety: BagelVariety) {
        let current = quantities[variety.id] ?? 0
        if current > 0 {
            quantities[variety.id] = current - 1
        }
    }

    func selectPickupDay(_ day: PickupDay) {
        selectedPickupDate = day.date
    }

    // MARK: - Weekly Menu

    func fetchWeeklyMenu() async {
        do {
            let menu = try await APIClient.shared.getWeeklyMenu()
            DispatchQueue.main.async {
                // Display only. The website's own comment says it:
                // "WEEKLY MENU (display only — ordering uses the four staples)",
                // and it reads shmears alone. Overwriting `varieties` here was
                // letting Gruyere/Chai Spice into the order grid.
                self.shmears = menu.shmears.map { BagelVariety(
                    id: $0.name.lowercased().replacingOccurrences(of: "'", with: "").replacingOccurrences(of: " ", with: "-"),
                    name: $0.name,
                    emoji: "🧈",
                    featured: $0.extra?.featured ?? false,
                    circleColorHex: Self.varietyColor(for: $0.name),
                    desc: ($0.description ?? "").isEmpty ? nil : $0.description,
                    itemType: "shmear"
                )}
            }
        } catch {
            // keep defaults
        }
    }

    // MARK: - Build Order Items

    var orderItems: [OrderItem] {
        var items: [OrderItem] = []
        for variety in varieties {
            let qty = quantity(for: variety)
            if qty > 0 {
                items.append(OrderItem(id: variety.id, name: variety.name, quantity: qty))
            }
        }
        return items
    }

    // MARK: - Save Customer Info

    func saveCustomerInfo() {
        UserDefaults.standard.set(customerName, forKey: "customerName")
        UserDefaults.standard.set(customerPhone, forKey: "customerPhone")
    }

    // MARK: - Variety Colors

    static func varietyColor(for name: String) -> String {
        switch name.lowercased() {
        case "plain": return "D4B896"
        case "sesame": return "E8C880"
        case "everything": return "8B6F47"
        case "cinnamon raisin", "cinnamon-raisin": return "C89878"
        case "egg": return "E8D070"
        case "dark chocolate", "dark-chocolate": return "6B4226"
        default: return "D4B896"
        }
    }

    // MARK: - Reset

    func resetOrder() {
        quantities = [:]
        selectedPickupDate = nil
        specialNotes = ""
        tipAmount = 0
    }

    // MARK: - Load Orders

    func loadOrders() async {
        // Prefer server user ID (Sign in with Apple) for fetching orders
        if let serverUserId = UserDefaults.standard.string(forKey: "serverUserId") {
            let userOrders = await AccountManager.shared.fetchUserOrders()
            if !userOrders.isEmpty {
                orders = userOrders
                return
            }
        }
        // Fall back to phone-based lookup
        guard !customerPhone.isEmpty else { return }
        do {
            orders = try await APIClient.shared.getOrders(phone: customerPhone)
        } catch {
            // silently fail — user might not have orders yet
        }
    }
}
