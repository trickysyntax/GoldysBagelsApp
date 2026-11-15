import SwiftUI

// MARK: - Batman-Style Spinning Logo Splash

struct SplashView: View {
    @Binding var isActive: Bool
    @State private var logoScale: CGFloat = 0.01
    @State private var logoRotation: Double = -720
    @State private var logoOpacity: Double = 0
    @State private var backgroundOpacity: Double = 1
    @State private var zoomRingScale: CGFloat = 0.01
    @State private var zoomRingOpacity: Double = 0

    var body: some View {
        ZStack {
            // Background — solid black to match sticker
            Color.black
                .opacity(backgroundOpacity)
                .ignoresSafeArea()

            // Expanding zoom ring (gold burst)
            Circle()
                .stroke(Color(red: 0.82, green: 0.65, blue: 0.30).opacity(zoomRingOpacity * 0.5), lineWidth: 3)
                .frame(width: 200, height: 200)
                .scaleEffect(zoomRingScale)
                .opacity(zoomRingOpacity)

            VStack(spacing: 16) {
                // The sticker logo — spins in, overzooms, settles back
                if let uiImage = UIImage(named: "goldys-sticker") {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 280, height: 280)
                        .scaleEffect(logoScale)
                        .rotationEffect(.degrees(logoRotation))
                        .opacity(logoOpacity)
                        .shadow(color: Color(red: 0.82, green: 0.65, blue: 0.30).opacity(0.4), radius: 20)
                }
            }
        }
        .onAppear {
            runSplashSequence()
        }
    }

    private func runSplashSequence() {
        // Phase 1: Spin in — logo spins 720° from tiny to OVERZOOMED (1.8×)
        // (Batman POW! entrance — comes in hot, too big)
        withAnimation(.easeOut(duration: 0.7)) {
            logoScale = 1.8
            logoRotation = 0
            logoOpacity = 1.0
            zoomRingScale = 3.0
            zoomRingOpacity = 1.0
        }

        // Phase 1b: Zoom ring expands and fades
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeOut(duration: 0.5)) {
                zoomRingOpacity = 0
            }
        }

        // Phase 2: Overzoom → settle back to proper size (the "land")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                logoScale = 1.0
            }
        }

        // Phase 3: Hold for a beat

        // Phase 4: Spin out — rotate 720°, scale up and fade
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
            withAnimation(.easeIn(duration: 0.5)) {
                logoRotation = 720
                logoScale = 2.5
                logoOpacity = 0
                backgroundOpacity = 0
            }
        }

        // Phase 6: Transition to main app
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            isActive = true
        }
    }
}