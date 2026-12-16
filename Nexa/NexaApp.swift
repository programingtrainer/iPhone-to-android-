import SwiftUI

@main
struct NexaApp: App {
    var body: some Scene {
        WindowGroup {
            RootView().preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @State private var conversationId: String? = UserDefaults.standard.string(forKey: "nexa.conversation_id")
    @State private var showingChat = UserDefaults.standard.string(forKey: "nexa.conversation_id") != nil

    var body: some View {
        ZStack {
            if showingChat, let id = conversationId {
                ChatView(conversationId: id, onBack: {
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) { showingChat = false }
                }).transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                PairingView(onConnect: { id in
                    UserDefaults.standard.set(id, forKey: "nexa.conversation_id")
                    conversationId = id
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.86)) { showingChat = true }
                }).transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
    }
}
