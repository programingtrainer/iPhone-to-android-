import SwiftUI

struct ChatMessage: Identifiable { let id = UUID(); let text: String; let isMine: Bool }

struct ChatView: View {
    let onBack: () -> Void
    @State private var draft = ""
    @State private var messages = [ChatMessage(text: "Hey! We're connected ✨", isMine: false), ChatMessage(text: "Nice. This feels effortless.", isMine: true)]
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onBack) { Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).foregroundStyle(NexaTheme.ink).frame(width: 30, height: 42) }
                Circle().fill(Color(red: 232/255, green: 231/255, blue: 1)).frame(width: 42, height: 42).overlay(Text("A").font(.system(size: 17, weight: .bold)).foregroundStyle(NexaTheme.violet))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Alex's device").font(.system(size: 15, weight: .bold)).foregroundStyle(NexaTheme.ink)
                    HStack(spacing: 5) { Circle().fill(Color(red: 54/255, green: 198/255, blue: 154/255)).frame(width: 6, height: 6); Text("Connected · secure session").font(.system(size: 10)).foregroundStyle(NexaTheme.muted) }
                }
                Spacer(); Image(systemName: "lock.fill").foregroundStyle(NexaTheme.violet)
            }.padding(.horizontal, 17).padding(.vertical, 12).background(.white)
            Text("TODAY  ·  PRIVATE CHAT").font(.system(size: 9, weight: .semibold)).tracking(1.5).foregroundStyle(NexaTheme.muted.opacity(0.8)).padding(.top, 22)
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(messages) { message in
                        HStack {
                            if message.isMine { Spacer(minLength: 52) }
                            Text(message.text).font(.system(size: 14)).foregroundStyle(message.isMine ? .white : NexaTheme.ink).padding(.horizontal, 16).padding(.vertical, 12)
                                .background(message.isMine ? AnyShapeStyle(NexaTheme.gradient) : AnyShapeStyle(.white), in: RoundedRectangle(cornerRadius: 18))
                            if !message.isMine { Spacer(minLength: 52) }
                        }.transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                    }
                }.padding(.horizontal, 18).padding(.vertical, 22)
            }
            HStack(spacing: 10) {
                Button {} label: { Image(systemName: "paperclip").font(.system(size: 18)).foregroundStyle(NexaTheme.muted).frame(width: 34, height: 44) }
                TextField("Write a message...", text: $draft, axis: .vertical).lineLimit(1...4).font(.system(size: 14)).padding(.horizontal, 16).padding(.vertical, 12).background(NexaTheme.canvas, in: RoundedRectangle(cornerRadius: 22))
                Button { send() } label: { Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(width: 42, height: 42).background(NexaTheme.gradient, in: Circle()) }.disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).opacity(draft.isEmpty ? 0.5 : 1)
            }.padding(12).background(.white)
        }.background(NexaTheme.canvas.ignoresSafeArea()).preferredColorScheme(.light)
    }
    private func send() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) { messages.append(ChatMessage(text: value, isMine: true)); draft = "" }
    }
}
