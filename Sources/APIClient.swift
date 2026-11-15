import Foundation

// MARK: - API Configuration

enum APIConfig {
    static let baseURL = URL(string: "https://goldysbagels.com")!

    #if DEBUG
    // Stripe test mode — use test cards (4242 4242 4242 4242) in Simulator
    static let stripePublishableKey = "pk_test_51TkUzlQgkOf4jF3qkX0e9TXuY9OTuDIWPsfZET1TgqF24YUJJIqE8ReVhBfeb3fsFhSUeDKeN0CfU7jECwZziaFx00U2ZZ3IaW"
    #else
    // Live mode
    static let stripePublishableKey = "pk_live_51I8UE3H0BFTKJjOc16Uy6oiigKHzGQQboDlvHehXNl1gsj3Y2q9W6pWgwGsFi6ttId4KB2S4IcyIfA4rZDANvInn00xNOxLBgW"
    #endif
}

// MARK: - API Client

class APIClient {
    static let shared = APIClient()

    private let session = URLSession.shared
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    // MARK: - Create Payment Intent

    struct PaymentIntentRequest: Encodable {
        let name: String
        let phone: String
        let notes: String
        let items: [Item]
        let total_bagels: Int
        let tip_amount: Int
        let user_id: String?
        let pickup_date: String?
        let email: String?

        struct Item: Encodable {
            let name: String
            let quantity: Int
        }
    }

    struct PaymentIntentResponse: Decodable {
        let client_secret: String
        let order_id: String
    }

    func createPaymentIntent(
        name: String,
        phone: String,
        notes: String,
        items: [OrderItem],
        totalBagels: Int,
        tipAmount: Double,
        userId: String? = nil,
        pickupDate: String? = nil,
        email: String? = nil
    ) async throws -> PaymentIntentResponse {
        let body = PaymentIntentRequest(
            name: name,
            phone: phone,
            notes: notes,
            items: items.filter { $0.quantity > 0 }.map { .init(name: $0.name, quantity: $0.quantity) },
            total_bagels: totalBagels,
            tip_amount: Int(tipAmount),
            user_id: userId,
            pickup_date: pickupDate,
            email: email
        )

        var request = URLRequest(url: APIConfig.baseURL.appendingPathComponent("api/create-payment-intent"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
        return try decoder.decode(PaymentIntentResponse.self, from: data)
    }

    // MARK: - Register Device Token

    struct RegisterDeviceRequest: Encodable {
        let customer_name: String
        let customer_phone: String
        let device_token: String
        let platform: String
    }

    func registerDevice(name: String, phone: String, token: String) async throws {
        let body = RegisterDeviceRequest(
            customer_name: name,
            customer_phone: phone,
            device_token: token,
            platform: "ios"
        )

        var request = URLRequest(url: APIConfig.baseURL.appendingPathComponent("api/register-device"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
    }

    // MARK: - Get Order

    struct OrderItemData: Decodable {
        let name: String
        let quantity: Int
    }

    struct OrderResponse: Decodable {
        let id: String
        let customer_name: String
        let customer_phone: String
        let items_json: [OrderItemData]
        let total_bagels: Int
        let subtotal_cents: Int
        let tip_cents: Int
        let status: String
        let created_at: Int
        let pickup_date: String?
    }

    func getOrder(id: String) async throws -> Order {
        let url = APIConfig.baseURL.appendingPathComponent("api/order/\(id)")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
        let resp = try decoder.decode(OrderResponse.self, from: data)
        return Order(
            id: resp.id,
            customerName: resp.customer_name,
            customerPhone: resp.customer_phone,
            items: resp.items_json.map { OrderItem(id: $0.name, name: $0.name, quantity: $0.quantity) },
            totalBagels: resp.total_bagels,
            subtotal: Double(resp.subtotal_cents) / 100,
            tipAmount: Double(resp.tip_cents) / 100,
            status: OrderStatus(rawValue: resp.status) ?? .pending,
            createdAt: resp.created_at,
            pickupDate: resp.pickup_date
        )
    }

    // MARK: - Get Orders by Phone

    struct OrdersResponse: Decodable {
        let orders: [OrderResponse]
    }

    func getOrders(phone: String) async throws -> [Order] {
        var components = URLComponents(
            url: APIConfig.baseURL.appendingPathComponent("api/orders"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "phone", value: phone)]
        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
        let resp = try decoder.decode(OrdersResponse.self, from: data)
        return resp.orders.map { r in
            Order(
                id: r.id,
                customerName: r.customer_name,
                customerPhone: r.customer_phone,
                items: r.items_json.map { OrderItem(id: $0.name, name: $0.name, quantity: $0.quantity) },
                totalBagels: r.total_bagels,
                subtotal: Double(r.subtotal_cents) / 100,
                tipAmount: Double(r.tip_cents) / 100,
                status: OrderStatus(rawValue: r.status) ?? .pending,
                createdAt: r.created_at,
                pickupDate: r.pickup_date
            )
        }
    }

    // MARK: - Inventory

    struct InventoryResponse: Decodable {
        let total: Int
        let remaining: Int
        let used: Int
        let pct_available: Double
    }

    func getInventory() async throws -> InventoryResponse {
        let url = APIConfig.baseURL.appendingPathComponent("api/inventory")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
        return try decoder.decode(InventoryResponse.self, from: data)
    }

    // MARK: - Pickup Days (the same endpoint the website renders)

    func getPickupDays() async throws -> PickupDaysResponse {
        let url = APIConfig.baseURL.appendingPathComponent("api/pickup-days")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
        return try decoder.decode(PickupDaysResponse.self, from: data)
    }

// MARK: - Weekly Menu

struct MenuBagel: Decodable {
    let name: String
    let description: String?
    let extra: MenuExtra?
}

struct MenuExtra: Decodable {
    let featured: Bool?
    let tags: [String]?
}

struct WeeklyMenuResponse: Decodable {
    let bagels: [MenuBagel]
    let shmears: [MenuBagel]
}

    func getWeeklyMenu() async throws -> WeeklyMenuResponse {
        let url = APIConfig.baseURL.appendingPathComponent("api/weekly-menu")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.requestFailed
        }
        return try decoder.decode(WeeklyMenuResponse.self, from: data)
    }

}

// MARK: - Errors

enum APIError: Error, LocalizedError {
    case requestFailed
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .requestFailed: return "Couldn't connect to Goldy's Bagels. Check your internet."
        case .invalidResponse: return "Something went wrong. Please try again."
        }
    }
}
