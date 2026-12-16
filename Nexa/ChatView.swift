import SwiftUI
import UniformTypeIdentifiers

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

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) { Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).foregroundStyle(NexaTheme.ink).frame(width: 30, height: 42) }
                Circle().fill(Color(red: 232/255, green: 231/255, blue: 1)).frame(width: 42, height: 42).overlay(Image(systemName: "bubble.left.and.bubble.right.fill").foregroundStyle(NexaTheme.violet))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nexa chat").font(.system(size: 15, weight: .bold)).foregroundStyle(NexaTheme.ink)
                    HStack(spacing: 5) {
                        Circle().fill(status.hasPrefix("Connected") ? Color.green : Color.orange).frame(width: 6, height: 6)
                        Text(status).font(.system(size: 10)).foregroundStyle(NexaTheme.muted)
                    }
                }
                Spacer()
                Image(systemName: "lock.fill").foregroundStyle(NexaTheme.violet)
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
                                    if let fileName = message.attachmentName, message.attachmentId != nil {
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
                                    } else {
                                        Text(message.body).font(.system(size: 14)).foregroundStyle(mine ? .white : NexaTheme.ink)
                                    }
                                }.padding(.horizontal, 16).padding(.vertical, 12)
                                    .background(mine ? AnyShapeStyle(NexaTheme.gradient) : AnyShapeStyle(.white), in: RoundedRectangle(cornerRadius: 18))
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
            var cursor: Int64 = 0
            var cursorId = ""
            while !Task.isCancelled {
                do {
                    let incoming = try await NexaAPI.shared.messages(conversationId: conversationId, after: cursor, afterId: cursorId)
                    if !incoming.isEmpty {
                        messages = (messages + incoming).reduce(into: [NexaMessage]()) { result, item in
                            if !result.contains(where: { $0.id == item.id }) { result.append(item) }
                        }.sorted { $0.createdAt < $1.createdAt }
                        if let last = incoming.max(by: { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }) {
                            cursor = last.createdAt
                            cursorId = last.id
                        }
                    }
                    status = "Connected · syncing messages"
                } catch { status = error.localizedDescription }
                try? await Task.sleep(nanoseconds: 2_200_000_000)
            }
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
