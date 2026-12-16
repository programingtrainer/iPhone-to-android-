import SwiftUI
import UIKit

struct PairingView: View {
    let onConnect: (String) -> Void
    @State private var mode = 0
    @State private var code = ""
    @State private var generatedCode = ""
    @State private var status = "Preparing secure device session…"
    @State private var busy = false
    @State private var copied = false
    @State private var breathe = false

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    hero(height: min(geo.size.height * 0.34, 290))
                    VStack(spacing: 18) {
                        HStack(spacing: 5) {
                            modeButton("Create a link", index: 0)
                            modeButton("Enter a code", index: 1)
                        }
                        Group {
                            if mode == 0 { createCard } else { enterCard }
                        }
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)), removal: .opacity))
                        HStack(spacing: 7) {
                            Image(systemName: "lock.shield.fill").foregroundStyle(Color(red: 36/255, green: 169/255, blue: 159/255))
                            Text(status).foregroundStyle(NexaTheme.muted)
                        }.font(.system(size: 11, weight: .medium))
                        Text("No accounts. No complicated setup. Just you two.")
                            .font(.system(size: 10)).foregroundStyle(NexaTheme.muted.opacity(0.72)).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 30)
                }
                .frame(minHeight: geo.size.height)
            }
            .background(NexaTheme.canvas.ignoresSafeArea())
            .ignoresSafeArea(edges: .top)
        }
        .task {
            do { try await NexaAPI.shared.registerDevice(); status = "Ready to connect"; await refreshCode() }
            catch { status = error.localizedDescription }
        }
        .task(id: generatedCode) {
            guard !generatedCode.isEmpty else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                guard !Task.isCancelled, mode == 0 else { continue }
                do {
                    let result = try await NexaAPI.shared.pairingStatus(code: generatedCode)
                    if result.status == "paired", let id = result.conversationId { onConnect(id); return }
                    status = result.status == "expired" ? "Code expired. Create a new one." : "Waiting for the other device…"
                } catch { status = error.localizedDescription }
            }
        }
    }

    @MainActor
    private func refreshCode() async {
        busy = true
        defer { busy = false }
        do {
            let result = try await NexaAPI.shared.createPairingCode()
            generatedCode = result.code
            copied = false
            status = "Waiting for the other device…"
        } catch { status = error.localizedDescription }
    }

    @MainActor
    private func claimCode() async {
        busy = true
        defer { busy = false }
        do {
            let conversationId = try await NexaAPI.shared.claim(code: code)
            onConnect(conversationId)
        } catch { status = error.localizedDescription }
    }

    private func hero(height: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 23/255, green: 27/255, blue: 57/255), Color(red: 52/255, green: 49/255, blue: 107/255), Color(red: 117/255, green: 104/255, blue: 233/255)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().stroke(.white.opacity(0.13), lineWidth: 1).frame(width: 220, height: 220).scaleEffect(breathe ? 1.04 : 0.96)
            Circle().stroke(.white.opacity(0.18), lineWidth: 1).frame(width: 164, height: 164)
            Circle().fill(LinearGradient(colors: [Color(red: 139/255, green: 130/255, blue: 1), NexaTheme.cyan], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 108, height: 108).shadow(color: NexaTheme.cyan.opacity(0.25), radius: 25)
                .overlay(Image(systemName: "dot.radiowaves.left.and.right").font(.system(size: 42, weight: .medium)).foregroundStyle(.white))
            VStack(spacing: 5) {
                BrandMark()
                Text("YOUR SPACE. YOUR PEOPLE.").font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(2.2).foregroundStyle(.white.opacity(0.58))
            }.frame(maxHeight: .infinity, alignment: .top).padding(.top, 62)
            Text("Private connection, made simple").font(.system(size: 14, weight: .medium)).foregroundStyle(.white.opacity(0.9)).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 21)
        }
        .frame(height: height).clipped()
        .onAppear { withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { breathe = true } }
    }

    private func modeButton(_ title: String, index: Int) -> some View {
        Button { withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { mode = index } } label: {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(mode == index ? NexaTheme.ink : NexaTheme.muted)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(mode == index ? .white : .clear, in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(.plain)
        .frame(maxWidth: .infinity).padding(5)
        .background(Color(red: 236/255, green: 238/255, blue: 246/255), in: RoundedRectangle(cornerRadius: 16))
    }

    private var createCard: some View {
        VStack(spacing: 12) {
            Text("Connect another device").font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(NexaTheme.ink)
            Text("Share this one-time code with the person you trust.").font(.system(size: 12)).foregroundStyle(NexaTheme.muted).multilineTextAlignment(.center)
            Text(generatedCode.isEmpty ? "------" : String(generatedCode.prefix(3)) + " " + String(generatedCode.suffix(3))).font(.system(size: 34, weight: .bold, design: .rounded)).tracking(5).foregroundStyle(NexaTheme.violet).padding(.top, 9)
            Text(generatedCode.isEmpty ? "CREATING SECURE SERVER CODE" : "ONE-TIME CODE · EXPIRES IN 5 MINUTES").font(.system(size: 9, weight: .semibold)).tracking(1.2).foregroundStyle(NexaTheme.muted)
            HStack(spacing: 10) {
                Button { UIPasteboard.general.string = generatedCode; copied = true; status = "Code copied" } label: {
                    Label(copied ? "Copied" : "Copy code", systemImage: "doc.on.doc").font(.system(size: 13, weight: .semibold)).foregroundStyle(NexaTheme.ink).padding(.horizontal, 17).padding(.vertical, 13).background(NexaTheme.canvas, in: RoundedRectangle(cornerRadius: 13))
                }
                Button { generatedCode = String(format: "%03d %03d", Int.random(in: 100...999), Int.random(in: 100...999)); copied = false } label: {
                    Text(busy ? "Please wait…" : "New code").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 21).padding(.vertical, 13).background(NexaTheme.gradient, in: RoundedRectangle(cornerRadius: 13))
                }
            }.padding(.top, 7)
        }.padding(22).frame(maxWidth: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 24)).shadow(color: .black.opacity(0.035), radius: 20, y: 8)
    }

    private var enterCard: some View {
        VStack(spacing: 13) {
            Text("Enter their code").font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(NexaTheme.ink)
            Text("Ask the other device to create a secure link.").font(.system(size: 12)).foregroundStyle(NexaTheme.muted).multilineTextAlignment(.center)
            TextField("•••  •••", text: $code).keyboardType(.numberPad).multilineTextAlignment(.center).font(.system(size: 28, weight: .bold, design: .rounded)).tracking(8).tint(NexaTheme.violet).padding(17).background(NexaTheme.canvas, in: RoundedRectangle(cornerRadius: 14)).onChange(of: code) { newValue in code = String(newValue.filter(\.isNumber).prefix(6)) }
            Button { Task { await claimCode() } } label: { Text(busy ? "Connecting…" : "Connect securely").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 16).background(NexaTheme.gradient, in: RoundedRectangle(cornerRadius: 15)) }.disabled(code.count != 6 || busy).opacity(code.count == 6 && !busy ? 1 : 0.55)
        }.padding(22).frame(maxWidth: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 24)).shadow(color: .black.opacity(0.035), radius: 20, y: 8)
    }
}
