import SwiftUI
import AuthenticationServices

// MARK: - Account Manager

class AccountManager: ObservableObject {
    static let shared = AccountManager()

    @Published var isLoggedIn: Bool = false
    @Published var user: AppUser?

    private let defaults = UserDefaults.standard

    private init() {
        loadUser()
    }

    // MARK: - User Model

    struct AppUser: Codable {
        let id: String          // Apple ID identifier
        let name: String
        let email: String?
        let phone: String
        var token: String?      // Apple ID token for server auth

        var initials: String {
            let parts = name.split(separator: " ")
            if parts.count >= 2 {
                return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
            }
            return String(name.prefix(2)).uppercased()
        }
    }

    // MARK: - Persistence

    func loadUser() {
        if let data = defaults.data(forKey: "appUser"),
           let user = try? JSONDecoder().decode(AppUser.self, from: data) {
            self.user = user
            self.isLoggedIn = true
        }
    }

    func saveUser(_ user: AppUser) {
        self.user = user
        self.isLoggedIn = true
        if let data = try? JSONEncoder().encode(user) {
            defaults.set(data, forKey: "appUser")
        }
    }

    func logout() {
        user = nil
        isLoggedIn = false
        defaults.removeObject(forKey: "appUser")
    }

    // MARK: - Sign in with Apple Result

    func handleSignIn(authorization: ASAuthorization) {
        if let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
            let id = credential.user
            let name = (credential.fullName?.givenName ?? "") + " " + (credential.fullName?.familyName ?? "")
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let email = credential.email

            // Get the identity token for server verification
            var tokenString: String?
            if let tokenData = credential.identityToken {
                tokenString = String(data: tokenData, encoding: .utf8)
            }

            // Use existing phone from defaults (user might have set it before)
            let existingPhone = UserDefaults.standard.string(forKey: "customerPhone") ?? ""

            let appUser = AppUser(
                id: id,
                name: trimmedName.isEmpty ? "Goldy's Customer" : trimmedName,
                email: email,
                phone: existingPhone,
                token: tokenString
            )

            saveUser(appUser)

            // Also save name to defaults for auto-filling checkout
            UserDefaults.standard.set(trimmedName, forKey: "customerName")

            // Send token to server to create/retrieve account
            if let token = tokenString {
                Task { await authenticateWithServer(token: token, name: trimmedName, phone: existingPhone) }
            }
        }
    }

    // MARK: - Server Authentication

    func authenticateWithServer(token: String, name: String, phone: String) async {
        guard let url = URL(string: APIConfig.baseURL.appendingPathComponent("api/auth/apple").absoluteString) else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "identity_token": token,
            "name": name,
            "phone": phone
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }

            if let result = try? JSONDecoder().decode(ServerUserResponse.self, from: data) {
                // Update the user with the server-assigned ID
                if var updatedUser = self.user {
                    let serverUser = AppUser(
                        id: updatedUser.id,
                        name: result.name,
                        email: result.email,
                        phone: result.phone,
                        token: token
                    )
                    // Store the server user ID for fetching orders
                    UserDefaults.standard.set(result.id, forKey: "serverUserId")
                    saveUser(serverUser)
                }
            }
        } catch {
            // Silent fail — account still works locally
        }
    }

    // MARK: - Fetch Orders by User

    func fetchUserOrders() async -> [Order] {
        guard let serverUserId = UserDefaults.standard.string(forKey: "serverUserId") else {
            return []
        }

        guard let url = URL(string: APIConfig.baseURL.appendingPathComponent("api/user/\(serverUserId)/orders").absoluteString) else {
            return []
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return [] }

            let resp = try JSONDecoder().decode(UserOrdersResponse.self, from: data)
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
                    createdAt: r.created_at
                )
            }
        } catch {
            return []
        }
    }

    // MARK: - Server Response Models

    struct ServerUserResponse: Decodable {
        let id: String
        let apple_user_id: String
        let name: String
        let email: String
        let phone: String
    }

    struct UserOrderResponse: Decodable {
        let id: String
        let customer_name: String
        let customer_phone: String
        let items_json: [APIClient.OrderItemData]
        let total_bagels: Int
        let subtotal_cents: Int
        let tip_cents: Int
        let status: String
        let created_at: Int
    }

    struct UserOrdersResponse: Decodable {
        let orders: [UserOrderResponse]
    }
}

// MARK: - Sign in with Apple Button Wrapper

struct SignInWithAppleButtonWrapper: View {
    @ObservedObject var accountManager = AccountManager.shared

    var body: some View {
        SignInWithAppleButton(
            .signIn,
            onRequest: { request in
                request.requestedScopes = [.fullName, .email]
            },
            onCompletion: { result in
                switch result {
                case .success(let authorization):
                    accountManager.handleSignIn(authorization: authorization)
                case .failure(let error):
                    print("Sign in with Apple failed: \(error.localizedDescription)")
                }
            }
        )
        .signInWithAppleButtonStyle(.black)
        .frame(height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Account View (Sheet)

struct AccountView: View {
    @ObservedObject var accountManager = AccountManager.shared
    @EnvironmentObject var store: OrderStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if accountManager.isLoggedIn, let user = accountManager.user {
                    // Logged in
                    VStack(spacing: 16) {
                        // Avatar
                        Circle()
                            .fill(BrandColors.teal.opacity(0.15))
                            .frame(width: 80, height: 80)
                            .overlay(
                                Text(user.initials)
                                    .font(.title.bold())
                                    .foregroundStyle(BrandColors.teal)
                            )

                        Text(user.name)
                            .font(.bagel(size: 17))
                            .foregroundStyle(BrandColors.dark)

                        if let email = user.email {
                            Text(email)
                                .font(.subheadline)
                                .foregroundStyle(BrandColors.textMuted)
                        }

                        Text(user.phone.isEmpty ? "No phone on file" : user.phone)
                            .font(.subheadline)
                            .foregroundStyle(BrandColors.textMuted)

                        // Sign out
                        Button {
                            accountManager.logout()
                            dismiss()
                        } label: {
                            Text("Sign Out")
                                .font(.headline)
                                .foregroundStyle(BrandColors.dark)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(BrandColors.creamLight)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(BrandColors.divider, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding(.top, 40)
                } else {
                    // Not logged in
                    VStack(spacing: 24) {
                        Spacer()

                        VStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.badge.questionmark")
                                .font(.system(size: 56))
                                .foregroundStyle(BrandColors.textMuted)

                            Text("Sign in to sync your orders")
                                .font(.bagel(size: 17))
                                .foregroundStyle(BrandColors.dark)

                            Text("Use your Apple ID to save your info, track orders, and get notifications when your bagels are ready.")
                                .font(.subheadline)
                                .foregroundStyle(BrandColors.textMuted)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }

                        SignInWithAppleButtonWrapper()

                        Spacer()
                    }
                    .padding(.horizontal, 24)
                }

                Spacer()
            }
            .background(BrandColors.ivory)
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(BrandColors.textMuted)
                }
            }
        }
    }
}