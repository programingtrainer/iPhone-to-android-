import SwiftUI

@main
struct NexaApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @State private var showingChat = false
    var body: some View {
        ZStack {
            if showingChat {
                ChatView(onBack: { withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) { showingChat = false } })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                PairingView(onConnect: { withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) { showingChat = true } })
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
    }
}
