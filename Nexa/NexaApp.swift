import SwiftUI
import UserNotifications

@main
struct NexaApp: App {
    var body: some Scene {
        WindowGroup {
            RootView().preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @State private var conversationId: String?
    @State private var showingPairing = UserDefaults.standard.string(forKey: "nexa.device_id") == nil
    @State private var conversations: [NexaConversation] = []

    var body: some View {
        ZStack {
            if let id = conversationId {
                ChatView(conversationId: id, onBack: {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { conversationId = nil }
                    Task { await refreshConversations() }
                }).transition(.move(edge: .trailing).combined(with: .opacity))
            } else if showingPairing {
                PairingView(onConnect: { id in
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                        conversationId = id
                        showingPairing = false
                    }
                    Task { await refreshConversations() }
                }).transition(.move(edge: .leading).combined(with: .opacity))
            } else {
                DeviceListView(
                    conversations: conversations,
                    onAdd: { showingPairing = true },
                    onOpen: { id in withAnimation { conversationId = id } },
                    onRefresh: { Task { await refreshConversations() } },
                    onSignOut: {
                        NexaAPI.shared.signOut()
                        conversations = []
                        showingPairing = true
                    },
                    onRename: { item, name in
                        Task {
                            try? await NexaAPI.shared.renameChatDevice(conversationId: item.conversationId, name: name)
                            await refreshConversations()
                        }
                    },
                    onClear: { item in
                        Task {
                            try? await NexaAPI.shared.clearChat(conversationId: item.conversationId)
                            await refreshConversations()
                        }
                    },
                    onRemove: { item in
                        Task {
                            try? await NexaAPI.shared.removePairedDevice(conversationId: item.conversationId)
                            await refreshConversations()
                        }
                    }
                ).transition(.opacity)
            }
        }
        .task {
            let center = UNUserNotificationCenter.current()
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshConversations()
        }
    }

    @MainActor
    private func refreshConversations() async {
        guard UserDefaults.standard.string(forKey: "nexa.device_id") != nil else { conversations = []; return }
        do { conversations = try await NexaAPI.shared.conversations() }
        catch { }
    }
}

private struct DeviceListView: View {
    let conversations: [NexaConversation]
    let onAdd: () -> Void
    let onOpen: (String) -> Void
    let onRefresh: () -> Void
    let onSignOut: () -> Void
    let onRename: (NexaConversation, String) -> Void
    let onClear: (NexaConversation) -> Void
    let onRemove: (NexaConversation) -> Void
    @State private var renameTarget: NexaConversation?
    @State private var renameText = ""
    @State private var confirmClear: NexaConversation?
    @State private var confirmRemove: NexaConversation?

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nexa").font(.system(size: 31, weight: .bold, design: .rounded)).foregroundStyle(NexaTheme.ink)
                        Text("Your connected devices").font(.system(size: 12)).foregroundStyle(NexaTheme.muted)
                    }
                    Spacer()
                    Button("Sign out", action: onSignOut).font(.system(size: 12, weight: .semibold)).foregroundStyle(NexaTheme.muted)
                }.padding(.horizontal, 20).padding(.top, 14)

                Button(action: onAdd) {
                    Label("Add device", systemImage: "plus").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(NexaTheme.gradient, in: RoundedRectangle(cornerRadius: 15))
                }.padding(.horizontal, 20)

                if conversations.isEmpty {
                    Spacer()
                    Image(systemName: "dot.radiowaves.left.and.right").font(.system(size: 42)).foregroundStyle(NexaTheme.violet)
                    Text("No paired devices yet").font(.system(size: 17, weight: .bold)).foregroundStyle(NexaTheme.ink)
                    Text("Add another device to start chatting.").font(.system(size: 12)).foregroundStyle(NexaTheme.muted)
                    Spacer()
                } else {
                    List(conversations) { item in
                        Button { onOpen(item.conversationId) } label: {
                            HStack(spacing: 12) {
                                Circle().fill(Color(red: 0.91, green: 0.90, blue: 1)).frame(width: 44, height: 44)
                                    .overlay(Text(String(item.peerName.prefix(1)).uppercased()).font(.system(size: 17, weight: .bold)).foregroundStyle(NexaTheme.violet))
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(item.peerName).font(.system(size: 14, weight: .semibold)).foregroundStyle(NexaTheme.ink)
                                    HStack(spacing: 5) {
                                        Circle().fill(item.online == 1 ? Color.green : Color.gray).frame(width: 6, height: 6)
                                        Text(item.online == 1 ? "Online" : item.lastSeenAt > 0 ? "Last seen " + Date(timeIntervalSince1970: Double(item.lastSeenAt)/1000).formatted(date: .abbreviated, time: .shortened) : "Offline")
                                            .font(.system(size: 10)).foregroundStyle(NexaTheme.muted)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(NexaTheme.muted)
                            }.padding(.vertical, 5)
                        }
                        .contextMenu {
                            Button("Rename chat", systemImage: "pencil") { renameTarget = item; renameText = item.peerName }
                            Button("Delete chat history", systemImage: "trash") { confirmClear = item }
                            Button("Remove paired device", systemImage: "person.crop.circle.badge.minus", role: .destructive) { confirmRemove = item }
                        }
                    }.listStyle(.plain)
                }
            }
            .background(NexaTheme.canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { onRefresh() }
            .task {
                while !Task.isCancelled {
                    onRefresh()
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                }
            }
            .alert("Rename device", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
                TextField("Device name", text: $renameText)
                Button("Save") { if let item = renameTarget { onRename(item, renameText) }; renameTarget = nil }
                Button("Cancel", role: .cancel) { renameTarget = nil }
            }
            .confirmationDialog("Delete all messages and files in this chat for both devices?", isPresented: Binding(get: { confirmClear != nil }, set: { if !$0 { confirmClear = nil } }), titleVisibility: .visible) {
                Button("Delete chat history", role: .destructive) { if let item = confirmClear { onClear(item) }; confirmClear = nil }
            }
            .confirmationDialog("Remove this paired device and permanently delete its chat?", isPresented: Binding(get: { confirmRemove != nil }, set: { if !$0 { confirmRemove = nil } }), titleVisibility: .visible) {
                Button("Remove device", role: .destructive) { if let item = confirmRemove { onRemove(item) }; confirmRemove = nil }
            }
        }
    }
}
