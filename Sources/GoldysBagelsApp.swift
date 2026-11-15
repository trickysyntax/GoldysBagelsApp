import SwiftUI
import StripePaymentSheet

@main
struct GoldysBagelsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var orderStore = OrderStore()
    @State private var splashDone = false

    init() {
        StripeAPI.defaultPublishableKey = APIConfig.stripePublishableKey
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Main app content (hidden until splash finishes)
                ContentView()
                    .environmentObject(orderStore)
                    .opacity(splashDone ? 1 : 0)

                // Splash overlay — always on top until done
                if !splashDone {
                    SplashView(isActive: $splashDone)
                        .ignoresSafeArea()
                        .zIndex(1)
                }
            }
            .background(BrandColors.ivory)
        }
    }
}
