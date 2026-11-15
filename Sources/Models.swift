import Foundation

import SwiftUI

struct BagelVariety: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let emoji: String
    let featured: Bool
    let circleColorHex: String
    let desc: String?
    var itemType: String = "bagel"

    var circleColor: Color {
        Color(hex: circleColorHex)
    }

    var thumbURL: URL? {
        URL(string: "https://goldysbagels.com/assets/thumbs/\(itemType)-\(id).png")
    }

    static let all: [BagelVariety] = [
        BagelVariety(id: "plain", name: "Plain", emoji: "🥯", featured: false, circleColorHex: "D4B896", desc: nil),
        BagelVariety(id: "salt", name: "Salt", emoji: "🥯", featured: false, circleColorHex: "EDE3D2", desc: nil),
        BagelVariety(id: "sesame", name: "Sesame", emoji: "🥯", featured: false, circleColorHex: "E8C880", desc: nil),
        BagelVariety(id: "everything", name: "Everything", emoji: "🥯", featured: false, circleColorHex: "8B6F47", desc: nil),
    ]
}

// MARK: - Color Hex Extension

import SwiftUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self = Color(red: r, green: g, blue: b)
    }
}

// MARK: - Pricing

enum BagelPricing {
    // Tiered on the TOTAL bagel count:
    //   1-3   -> $3.00 each
    //   4-11  -> $2.50 each
    //   12+   -> $25.00 per complete dozen, then $3.00 each over
    static let perBagel = 3.0
    static let smallTier = 2.5
    static let dozen = 25.0

    static func calculateTotal(bagelCount: Int) -> Double {
        guard bagelCount > 0 else { return 0 }
        if bagelCount <= 3 { return Double(bagelCount) * perBagel }
        if bagelCount <= 11 { return Double(bagelCount) * smallTier }
        let dozens = bagelCount / 12
        let remainder = bagelCount % 12
        return Double(dozens) * dozen + Double(remainder) * perBagel
    }

    static func formattedPrice(_ amount: Double) -> String {
        String(format: "$%.2f", amount)
    }
}

// MARK: - Order Item

struct OrderItem: Identifiable, Codable {
    let id: String
    let name: String
    var quantity: Int
}

// MARK: - Order

enum OrderStatus: String, Codable, CaseIterable {
    case pending
    case paid
    case inOven = "in_oven"
    case ready
    case pickedUp = "picked_up"

    var displayName: String {
        switch self {
        case .pending: return "Pending"
        case .paid: return "Confirmed"
        case .inOven: return "In the Oven"
        case .ready: return "Ready for Pickup"
        case .pickedUp: return "Picked Up"
        }
    }

    var emoji: String {
        switch self {
        case .pending: return "⏳"
        case .paid: return "✅"
        case .inOven: return "🔥"
        case .ready: return "🥯"
        case .pickedUp: return "🎉"
        }
    }

    var color: String {
        switch self {
        case .pending: return "8E8E93"
        case .paid: return "5A8A5A"
        case .inOven: return "D4915E"
        case .ready: return "C89E3D"
        case .pickedUp: return "8E8E93"
        }
    }

    var swiftUIColor: Color {
        Color(hex: color)
    }
}

struct Order: Identifiable, Codable {
    let id: String
    let customerName: String
    let customerPhone: String
    let items: [OrderItem]
    let totalBagels: Int
    let subtotal: Double
    let tipAmount: Double
    var status: OrderStatus
    let createdAt: Int
    var pickupDate: String? = nil

    var total: Double { subtotal + tipAmount }

    var itemsDescription: String {
        items.filter { $0.quantity > 0 }.map { "\($0.quantity)× \($0.name)" }.joined(separator: ", ")
    }

    /// The order's actual pickup day from the server, formatted like the site.
    /// Falls back to a dash rather than inventing a date — the old version
    /// computed "next Sunday", which is never a pickup day any more.
    var formattedPickupDate: String {
        guard let iso = pickupDate, !iso.isEmpty else { return "—" }
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.dateFormat = "yyyy-MM-dd"
        guard let date = parse.date(from: iso) else { return iso }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US_POSIX")
        out.dateFormat = "EEEE, MMMM d"
        return out.string(from: date)
    }
}

// MARK: - Pickup Days (GET /api/pickup-days — same payload the website uses)

struct PickupDay: Identifiable, Codable, Equatable {
    var id: String { date }
    let date: String          // "2026-11-18"
    let weekday: String       // "Wednesday"
    let label: String         // "Wednesday, November 18"
    let shortLabel: String    // "Wed Nov 18"
    let capacity: Int
    let used: Int
    let remaining: Int
    let full: Bool
    let earliest: Bool

    enum CodingKeys: String, CodingKey {
        case date, weekday, label, capacity, used, remaining, full, earliest
        case shortLabel = "short_label"
    }
}

struct PickupDaysResponse: Codable {
    let pickupDays: [PickupDay]
    let location: String?
    let window: String?
    let varieties: [String]?
    let maxPerOrder: Int?

    enum CodingKeys: String, CodingKey {
        case pickupDays = "pickup_days", location, window, varieties
        case maxPerOrder = "max_per_order"
    }
}