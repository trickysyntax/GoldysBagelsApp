import SwiftUI
import MapKit

struct MenuView: View {
    @EnvironmentObject var store: OrderStore
    @Binding var showingAccount: Bool
    @State private var showingCheckout = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var isIPad: Bool { sizeClass == .regular }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Full-bleed dark background behind the header safe area
            BrandColors.darkSoft
                .ignoresSafeArea()

            ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(spacing: 0) {
                    BrandedHeader(
                        bagelCount: store.totalBagels,
                        bagelSubtotal: store.totalBagels > 0 ? store.subtotal : nil,
                        onBagTap: { showingCheckout = true },
                        showingAccount: $showingAccount
                    )

                    VStack(spacing: 14) {
                        if isIPad {
                            let featured = store.varieties.filter { $0.featured }
                            if !featured.isEmpty {
                                HStack(alignment: .top, spacing: 20) {
                                    VStack(alignment: .leading, spacing: 12) {
                                        SectionHeader(title: "Featured Bagels", subtitle: "Fresh flavors with a little star power", light: true)
                                        ForEach(featured) { variety in
                                            featuredCard(variety)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        } else {
                            featuredSection
                        }

                        pickupLocationSection
                            .id("location")

                        if PreorderSchedule.isOpen {
                            pickupDaySection
                                .id("ordering")
                                .padding(.top, 26)

                            varietiesSection
                                .id("varieties")
                                // Matched to the 47pt between the Maps button and
                                // "Choose your pickup day" (141px vs 68px measured).
                                .padding(.top, 24)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, store.totalBagels > 0 ? 104 : 92)
                }
            }
            .background(
                BrandColors.darkSoft.opacity(0.04)
            )
            .task {
                // Headless verification only: simctl cannot swipe and there is
                // no Simulator GUI to drive, so this jumps to the ordering UI.
                // The env var is unset in production.
                let env = ProcessInfo.processInfo.environment
                guard env["SCROLL_TO_ORDERING"] == "1" || env["SCROLL_TO_LOCATION"] == "1"
                        || env["SCROLL_SHOT"] != nil else { return }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                if let shot = env["SCROLL_SHOT"], let y = Double(shot) {
                    // App Store screenshots: SCROLL_SHOT=<unit-point-y> tunes how
                    // far the grid lifts above the floating bars while keeping
                    // the header clear of the status bar. Runtime-tunable, so no
                    // rebuild between attempts.
                    scrollProxy.scrollTo("varieties", anchor: UnitPoint(x: 0.5, y: y))
                } else {
                    withAnimation {
                        scrollProxy.scrollTo(env["SCROLL_TO_LOCATION"] == "1" ? "location" : "ordering", anchor: .top)
                    }
                }
            }
            } // ScrollViewReader

            if PreorderSchedule.isOpen && store.totalBagels > 0 {
                orderBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: store.totalBagels)
        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: store.selectedPickupDate)
        .sheet(isPresented: $showingCheckout) {
            CheckoutView()
        }
        .task {
            await store.fetchWeeklyMenu()
            await store.fetchPickupDays()
            // Verification only: simctl cannot tap, so SEED_BAGELS=n pre-fills
            // n bagels purely so the cart affordance can be screenshotted.
            // Unset in production.
            if let seed = ProcessInfo.processInfo.environment["SEED_BAGELS"],
               let n = Int(seed), n > 0 {
                for _ in 0..<min(n, OrderStore.maxBagels) {
                    if let v = store.varieties.first { store.increment(v) }
                }
            }
            // ...and OPEN_CHECKOUT=1 presents the sheet, since simctl cannot tap.
            if ProcessInfo.processInfo.environment["OPEN_CHECKOUT"] == "1" {
                showingCheckout = true
            }
        }
    }

    // MARK: - Featured Cards (dynamic from API)

    private var featuredSection: some View {
        let featured = store.varieties.filter { $0.featured }
        if featured.isEmpty {
            return AnyView(EmptyView())
        }
        return AnyView(
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Featured Bagels", subtitle: "Fresh flavors with a little star power", light: true)
                ForEach(featured) { variety in
                    featuredCard(variety)
                }
            }
        )
    }

    private func featuredCard(_ variety: BagelVariety) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                    Text("FEATURED")
                        .font(.caption2.weight(.black))
                        .tracking(1.0)
                }
                .foregroundStyle(BrandColors.teal)

                Text(variety.name)
                    .font(.bagel(size: 20))
                    .foregroundStyle(BrandColors.dark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text(variety.desc ?? featuredFallback(for: variety.name))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.textMuted)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            ProductThumb(variety: variety, size: 96, elevated: true)
        }
        .padding(18)
        .frame(minHeight: 132)
        .background(BrandColors.creamLight)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.6), lineWidth: 1)
        )
        .shadow(color: BrandColors.dark.opacity(0.12), radius: 14, y: 7)
    }

    private func featuredFallback(for name: String) -> String {
        switch name.lowercased() {
        case "egg": return "Golden, rich, and perfectly toasted."
        case "dark chocolate": return "Deep cocoa swirled into every bite."
        default: return "A limited weekly bake from the Goldy's lineup."
        }
    }

    // MARK: - Step 1: Pick Your Quantity

    private var pickupDaySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Choose your pickup day",
                subtitle: store.selectedPickupDay.map {
                    "\($0.label) · \($0.remaining) left"
                } ?? "Wednesday through Saturday at Blue Sky Organic Farms",
                light: true
            )

            if store.pickupDays.isEmpty {
                Text("We need two farm days’ notice. Your available days appear here.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.pickupDays) { day in
                            PickupDayChip(
                                day: day,
                                isSelected: store.selectedPickupDate == day.date
                            ) {
                                store.selectPickupDay(day)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Pickup Location

    // Same point the site pins on OpenStreetMap.
    private static let farmCoordinate = CLLocationCoordinate2D(latitude: 33.503848, longitude: -112.4663623)

    private var pickupLocationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Pickup location",
                subtitle: "Blue Sky Organic Farms · Litchfield Park",
                light: true
            )

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BrandColors.teal)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    // Explicit white, not .primary/.secondary: this screen's
                    // background is hardcoded dark while the colour scheme still
                    // follows the system, so system colours resolve against the
                    // scheme and vanish (measured 1.2:1). SectionHeader does the
                    // same via its `light` flag.
                    Text("Blue Sky Organic Farms")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("4762 N 189th Ave")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.62))
                    Text("Litchfield Park, AZ 85340")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.62))
                }
                Spacer(minLength: 0)
            }

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "clock.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BrandColors.teal)
                    .frame(width: 24)
                Text("Wed 12p-5p, Thu 9a-3p, Fri 12p-5p, Sat 9a-3p")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            Button(action: openInAppleMaps) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.forward.app.fill")
                    Text("Open in Apple Maps")
                }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(BrandColors.teal)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func openInAppleMaps() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: Self.farmCoordinate))
        item.name = "Blue Sky Organic Farms"
        item.openInMaps()
    }

    // MARK: - Step 2: Pick Your Varieties

    private var varietiesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Pick your varieties",
                subtitle: store.remainingToPick > 0
                    ? "Choose up to \(store.remainingToPick) more"
                    : "That’s a full two dozen",
                light: true
            )

            progressCard

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(store.varieties) { variety in
                    BagelCard(
                        variety: variety,
                        quantity: store.quantity(for: variety),
                        canAdd: store.remainingToPick > 0,
                        onIncrement: { store.increment(variety) },
                        onDecrement: { store.decrement(variety) }
                    )
                }
            }
        }
    }

    private var progressCard: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Lineup progress")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(BrandColors.dark)
                Spacer()
                Text("\(store.totalBagels)/\(OrderStore.maxBagels)")
                    .font(.caption.monospacedDigit().weight(.black))
                    .foregroundStyle(store.totalBagels > 0 ? BrandColors.teal : BrandColors.textMuted)
            }
            ProgressView(value: Double(store.totalBagels), total: Double(OrderStore.maxBagels))
                .tint(BrandColors.teal)
        }
        .padding(10)
        .premiumCard(radius: 18, shadow: 0.04)
    }

    // MARK: - Order Bar (Sticky Bottom)

    // One line: two lines of text made this bar ~30pt taller than it needs to
    // be, which pushed the second variety row's steppers underneath it.
    private var orderBar: some View {
        HStack(spacing: 12) {
            Text("\(store.totalBagels) bagels · \(BagelPricing.formattedPrice(store.total))")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 6)
            Button {
                showingCheckout = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bag.fill")
                        .font(.subheadline.bold())
                    Text("View cart")
                    Image(systemName: "arrow.right")
                        .font(.subheadline.bold())
                }
                .font(.subheadline.bold())
                .foregroundStyle(BrandColors.dark)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(BrandColors.teal)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .background(BrandColors.darkSoft.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.12), lineWidth: 1))
        .shadow(color: BrandColors.dark.opacity(0.25), radius: 20, y: -8)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

// MARK: - Pickup Day Chip

struct PickupDayChip: View {
    let day: PickupDay
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 3) {
                Text(day.shortLabel.uppercased())
                    .font(.caption2.weight(.black))
                    .tracking(0.8)
                    .foregroundStyle(isSelected ? .white : BrandColors.textMuted)
                Text("\(day.remaining) left")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isSelected ? .white.opacity(0.9) : BrandColors.dark)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isSelected ? BrandColors.teal : BrandColors.creamLight)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? BrandColors.teal : .white.opacity(0.8), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(day.full)
        .opacity(day.full ? 0.45 : 1)
    }
}

// MARK: - Bagel Card

struct BagelCard: View {
    let variety: BagelVariety
    let quantity: Int
    let canAdd: Bool
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 2) {
                Text(variety.name)
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(BrandColors.dark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                if let desc = variety.desc, !desc.isEmpty {
                    Text(desc)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(BrandColors.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            HStack(spacing: 10) {
                Button(action: onDecrement) {
                    Image(systemName: "minus")
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(quantity > 0 ? BrandColors.dark : BrandColors.textMuted.opacity(0.45))
                        .frame(width: 32, height: 32)
                        .background(quantity > 0 ? BrandColors.darkSoft.opacity(0.10) : BrandColors.divider.opacity(0.45))
                        .clipShape(Circle())
                }
                .disabled(quantity == 0)

                Text("\(quantity)")
                    .font(.headline.monospacedDigit().weight(.black))
                    .foregroundStyle(quantity > 0 ? BrandColors.teal : BrandColors.textMuted)
                    .frame(minWidth: 22)

                Button(action: onIncrement) {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(canAdd ? .white : BrandColors.textMuted.opacity(0.45))
                        .frame(width: 32, height: 32)
                        .background(canAdd ? BrandColors.teal : BrandColors.divider.opacity(0.45))
                        .clipShape(Circle())
                }
                .disabled(!canAdd)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        // Flat fill: the diagonal teal gradient on selection was visually noisy.
        // Opaque, not teal.opacity(...) — a translucent fill composites over the
        // dark screen and would render the selected card dark among light ones.
        .background(quantity > 0 ? Color(hex: "D3EBF1") : BrandColors.creamLight)
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(quantity > 0 ? BrandColors.teal.opacity(0.65) : .white.opacity(0.82), lineWidth: quantity > 0 ? 1.5 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: BrandColors.dark.opacity(quantity > 0 ? 0.13 : 0.07), radius: 16, y: 8)
    }
}

// MARK: - Product Thumbnail

struct ProductThumb: View {
    let variety: BagelVariety
    let size: CGFloat
    var elevated: Bool

    var body: some View {
        AsyncImage(url: variety.thumbURL) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.10)
            default:
                Text(variety.emoji)
                    .font(.system(size: size * 0.42))
            }
        }
        .frame(width: size, height: size)
        .shadow(color: BrandColors.dark.opacity(elevated ? 0.30 : 0.12), radius: elevated ? 18 : 10, y: elevated ? 10 : 5)
    }
}
