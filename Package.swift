// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GoldysBagels",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .executable(name: "GoldysBagels", targets: ["GoldysBagels"])
    ],
    dependencies: [
        .package(url: "https://github.com/stripe/stripe-ios.git", from: "24.0.0")
    ],
    targets: [
        .executableTarget(
            name: "GoldysBagels",
            dependencies: [
                .product(name: "StripePaymentSheet", package: "stripe-ios")
            ],
            path: "Sources/GoldysBagels"
        )
    ]
)
