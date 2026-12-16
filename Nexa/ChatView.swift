import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import UIKit

struct ChatView: View {
    let conversationId: String
    let onBack: () -> Void
    @State private var draft = ""
    @State private var messages: [NexaMessage] = []
    @State private var status = "Connecting…"
    @State private var sending = false
    @State private var showingFilePicker = false
    @State private var transferStatus: String?
    @State private var shareURL: URL?
    @State private var peer: NexaPeer?
    @State private var editingMessage: NexaMessage?
    @State private var editText = ""
    @State private var showRename = false
    @State private var renamedDevice = ""
    @State private var showClearConfirm = false
    @State private var showRemoveConfirm = false
    @State private var notifiedMessageIDs = Set<String>()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) { Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).foregroundStyle(NexaTheme.ink).frame(width: 30, height: 42) }
                Circle().fill(Color(red: 232/255, green: 231/255, blue: 1)).frame(width: 42, height: 42).overlay(Image(systemName: "bubble.left.and.bubble.right.fill").foregroundStyle(NexaTheme.violet))
                VStack(alignment: .leading, spacing: 4) {
                    Text(peer?.name ?? "Nexa chat").font(.system(size: 15, weight: .bold)).foregroundStyle(NexaTheme.ink)
                    HStack(spacing: 5) {
                        Circle().fill(peer?.online == 1 ? Color.green : Color.gray).frame(width: 6, height: 6)
                        Text(status).font(.system(size: 10)).foregroundStyle(NexaTheme.muted)
                    }
                }
                Spacer()
                Menu {
                    Button("Rename chat", systemImage: "pencil") { renamedDevice = peer?.name ?? ""; showRename = true }
                    Button("Delete chat history", systemImage: "trash") { showClearConfirm = true }
                    Button("Remove paired device", systemImage: "person.crop.circle.badge.minus", role: .destructive) { showRemoveConfirm = true }
                } label: { Image(systemName: "ellipsis.circle").font(.system(size: 19)).foregroundStyle(NexaTheme.violet) }
            }.padding(.horizontal, 17).padding(.vertical, 12).background(.white)

            Text("PRIVATE CHAT").font(.system(size: 9, weight: .semibold)).tracking(1.5).foregroundStyle(NexaTheme.muted.opacity(0.8)).padding(.top, 22)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(messages) { message in
                            let mine = message.senderDeviceId == NexaAPI.shared.deviceId
                            HStack {
                                if mine { Spacer(minLength: 52) }
                                VStack(alignment: .leading, spacing: 7) {
                                    if message.deletedAt != nil {
                                        Text("This message was deleted").font(.system(size: 12)).italic().foregroundStyle(mine ? .white.opacity(0.75) : NexaTheme.muted)
                                    } else if let fileName = message.attachmentName, message.attachmentId != nil {
                                        Label(fileName, systemImage: "paperclip").font(.system(size: 13, weight: .semibold)).foregroundStyle(mine ? .white : NexaTheme.ink)
                                        Button {
                                            Task {
                                                do {
                                                    let data = try await NexaAPI.shared.downloadAttachment(message)
                                                    let safeName = fileName.replacingOccurrences(of: "/", with: "_")
                                                    let url = FileManager.default.temporaryDirectory.appendingPathComponent(safeName)
                                                    try data.write(to: url, options: .atomic)
                                                    shareURL = url
                                                    transferStatus = "Attachment downloaded"
                                                } catch { transferStatus = error.localizedDescription }
                                            }
                                        } label: {
                                            Label("Download", systemImage: "arrow.down.circle").font(.system(size: 12, weight: .semibold)).foregroundStyle(mine ? .white : NexaTheme.violet)
                                        }
                                        if let shareURL { ShareLink(item: shareURL) { Label("Share / Save", systemImage: "square.and.arrow.up").font(.system(size: 12)) } }
                                    } else if message.deletedAt == nil {
                                        Text(message.body).font(.system(size: 14)).foregroundStyle(mine ? .white : NexaTheme.ink)
                                    }
                                    if mine && message.deletedAt == nil {
                                        HStack(spacing: 3) {
                                            if message.editedAt != nil { Text("Edited").font(.system(size: 9)) }
                                            Text(message.readAt != nil ? "✓✓" : message.deliveredAt != nil ? "✓✓" : "✓")
                                                .font(.system(size: 10)).foregroundStyle(message.readAt != nil ? NexaTheme.cyan : .white.opacity(0.72))
                                        }.frame(maxWidth: .infinity, alignment: .trailing)
                                    }
                                }.padding(.horizontal, 16).padding(.vertical, 12)
                                    .background(mine ? AnyShapeStyle(NexaTheme.gradient) : AnyShapeStyle(.white), in: RoundedRectangle(cornerRadius: 18))
                                    .contextMenu {
                                        if mine && message.deletedAt == nil {
                                            Button("Edit message", systemImage: "pencil") { editingMessage = message; editText = message.body }
                                            Button("Delete for everyone", systemImage: "trash", role: .destructive) {
                                                Task { try? await NexaAPI.shared.deleteMessage(conversationId: conversationId, messageId: message.id) }
                                            }
                                        }
                                    }
                                if !mine { Spacer(minLength: 52) }
                            }.id(message.id).transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }.padding(.horizontal, 18).padding(.vertical, 22)
                }
                .onChange(of: messages.count) { _ in
                    if let last = messages.last { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }

            if let transferStatus {
                Text(transferStatus).font(.system(size: 10)).foregroundStyle(NexaTheme.muted).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 5)
            }
            HStack(spacing: 10) {
                Button { showingFilePicker = true } label: {
                    Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(NexaTheme.violet).frame(width: 40, height: 40).background(NexaTheme.canvas, in: Circle())
                }.disabled(sending)
                TextField("Write a message...", text: $draft, axis: .vertical).lineLimit(1...4).font(.system(size: 14)).padding(.horizontal, 16).padding(.vertical, 12).background(NexaTheme.canvas, in: RoundedRectangle(cornerRadius: 22))
                Button { Task { await send() } } label: {
                    Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(width: 42, height: 42).background(NexaTheme.gradient, in: Circle())
                }.disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending).opacity(draft.isEmpty || sending ? 0.5 : 1)
            }.padding(12).background(.white)
        }
        .background(NexaTheme.canvas.ignoresSafeArea())
        .preferredColorScheme(.light)
        .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task {
                    sending = true
                    transferStatus = "Preparing attachment…"
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        try await NexaAPI.shared.uploadAttachment(conversationId: conversationId, name: url.lastPathComponent, mimeType: UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream", data: data)
                        transferStatus = "Attachment sent"
                    } catch { transferStatus = error.localizedDescription }
                    sending = false
                }
            case .failure(let error): transferStatus = error.localizedDescription
            }
        }
        .task(id: conversationId) {
            while !Task.isCancelled {
                do {
                    async let incomingTask = NexaAPI.shared.messages(conversationId: conversationId, after: 0, afterId: "")
                    async let peerTask = NexaAPI.shared.peerStatus(conversationId: conversationId)
                    let incoming = try await incomingTask
                    peer = try await peerTask
                    let previous = Set(messages.map(\\.id))
                    let newIncoming = incoming.filter { $0.senderDeviceId != NexaAPI.shared.deviceId && !previous.contains($0.id) && $0.deletedAt == nil }
                    messages = incoming
                    if incoming.contains(where: { $0.senderDeviceId != NexaAPI.shared.deviceId && $0.readAt == nil && $0.deletedAt == nil }) {
                        try? await NexaAPI.shared.markRead(conversationId: conversationId)
                    }
                    status = peer?.online == 1 ? "Online" : (peer?.lastSeenAt ?? 0) > 0 ? "Last seen " + Date(timeIntervalSince1970: Double(peer!.lastSeenAt)/1000).formatted(date: .abbreviated, time: .shortened) : "Offline"
                    if UIApplication.shared.applicationState != .active {
                        for item in newIncoming where !notifiedMessageIDs.contains(item.id) {
                            notifiedMessageIDs.insert(item.id)
                            let content = UNMutableNotificationContent()
                            content.title = "New message on Nexa"
                            content.body = item.body.isEmpty ? (item.attachmentName ?? "New attachment") : item.body
                            content.sound = .default
                            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: nil)
                            try? await UNUserNotificationCenter.current().add(request)
                        }
                    }
                } catch { status = error.localizedDescription }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
        .alert("Rename chat", isPresented: $showRename) {
            TextField("Device name", text: $renamedDevice)
            Button("Save") { Task { try? await NexaAPI.shared.renameChatDevice(conversationId: conversationId, name: renamedDevice) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete all messages and files for both devices?", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("Delete chat history", role: .destructive) { Task { try? await NexaAPI.shared.clearChat(conversationId: conversationId); messages = [] } }
        }
        .confirmationDialog("Remove this paired device and delete this chat?", isPresented: $showRemoveConfirm, titleVisibility: .visible) {
            Button("Remove device", role: .destructive) { Task { try? await NexaAPI.shared.removePairedDevice(conversationId: conversationId); onBack() } }
        }
        .alert("Edit message", isPresented: Binding(get: { editingMessage != nil }, set: { if !$0 { editingMessage = nil } })) {
            TextField("Message", text: $editText)
            Button("Save") { if let message = editingMessage { Task { try? await NexaAPI.shared.editMessage(conversationId: conversationId, messageId: message.id, text: editText) } }; editingMessage = nil }
            Button("Cancel", role: .cancel) { editingMessage = nil }
        }
    }

    @MainActor
    private func send() async {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !sending else { return }
        draft = ""
        sending = true
        defer { sending = false }
        do {
            let sent = try await NexaAPI.shared.sendMessage(conversationId: conversationId, text: value)
            if !messages.contains(where: { $0.id == sent.id }) { messages.append(sent) }
            status = "Connected · message sent"
        } catch {
            draft = value
            status = error.localizedDescription
        }
    }
}
