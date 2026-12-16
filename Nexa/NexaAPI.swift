import Foundation
import Security

struct NexaMessage: Decodable, Identifiable {
    let id: String
    let senderDeviceId: String
    let clientMessageId: String
    let body: String
    let createdAt: Int64
    let attachmentId: String?
    let attachmentName: String?
    let attachmentMimeType: String?
    let attachmentSize: Int64?
    let attachmentChunkCount: Int?
    let editedAt: Int64?
    let deletedAt: Int64?
    let deliveredAt: Int64?
    let readAt: Int64?
}

struct NexaPairingStatus: Decodable {
    let status: String
    let conversationId: String?
}

struct DeviceResponse: Decodable { let deviceId: String; let token: String }
struct CodeResponse: Decodable { let code: String; let expiresAt: Int64; let expiresInSeconds: Int }
struct ClaimResponse: Decodable { let conversationId: String }
struct MessageResponse: Decodable { let message: NexaMessage }
struct MessagesResponse: Decodable { let messages: [NexaMessage] }
struct NexaConversation: Decodable, Identifiable {
    let conversationId: String
    let peerDeviceId: String
    let peerName: String
    let lastSeenAt: Int64
    let online: Int
    var id: String { conversationId }
}
struct NexaConversationsResponse: Decodable { let conversations: [NexaConversation] }
struct NexaActionResponse: Decodable {}
struct NexaPeer: Decodable {
    let deviceId: String?
    let name: String
    let lastSeenAt: Int64
    let online: Int
}
struct NexaPeerResponse: Decodable { let peer: NexaPeer? }
struct AttachmentInitResponse: Decodable { let attachmentId: String; let chunkSize: Int; let chunkCount: Int }

enum NexaAPIError: Error, LocalizedError {
    case invalidResponse
    case server(String)
    var errorDescription: String? {
        if case .server(let message) = self { return message }
        return "The server returned an invalid response."
    }
}

final class NexaAPI {
    static let shared = NexaAPI()
    private let tokenKey = "com.nexa.messenger.device-token"
    var deviceId: String? { UserDefaults.standard.string(forKey: "nexa.device_id") }
    private init() {}

    func registerDevice() async throws {
        if loadToken() != nil { return }
        let response: DeviceResponse = try await send(path: "/v1/devices", method: "POST", authenticated: false, body: Optional<Int>.none)
        saveToken(response.token)
        UserDefaults.standard.set(response.deviceId, forKey: "nexa.device_id")
    }

    func createPairingCode() async throws -> CodeResponse {
        try await registerDevice()
        return try await send(path: "/v1/pairing-codes", method: "POST", body: Optional<Int>.none)
    }

    func pairingStatus(code: String) async throws -> NexaPairingStatus {
        try await registerDevice()
        return try await send(path: "/v1/pairing-codes/status?code=\(code)", method: "GET", body: Optional<Int>.none)
    }

    func claim(code: String) async throws -> String {
        try await registerDevice()
        let result: ClaimResponse = try await send(path: "/v1/pairing-codes/claim", method: "POST", body: ["code": code])
        return result.conversationId
    }

    func messages(conversationId: String, after: Int64 = 0, afterId: String = "") async throws -> [NexaMessage] {
        try await registerDevice()
        let result: MessagesResponse = try await send(path: "/v1/conversations/\(conversationId)/messages?after=\(after)&afterId=\(afterId)&limit=100", method: "GET", body: Optional<Int>.none)
        return result.messages
    }

    func conversations() async throws -> [NexaConversation] {
        try await registerDevice()
        let result: NexaConversationsResponse = try await send(path: "/v1/conversations", method: "GET", body: Optional<Int>.none)
        return result.conversations
    }

    func peerStatus(conversationId: String) async throws -> NexaPeer? {
        try await registerDevice()
        let result: NexaPeerResponse = try await send(path: "/v1/conversations/\(conversationId)/status", method: "GET", body: Optional<Int>.none)
        return result.peer
    }

    func renameChatDevice(conversationId: String, name: String) async throws {
        try await registerDevice()
        let _: NexaActionResponse = try await send(path: "/v1/conversations/\(conversationId)/peer-alias", method: "PATCH", body: ["name": name])
    }

    func clearChat(conversationId: String) async throws {
        try await registerDevice()
        let _: NexaActionResponse = try await send(path: "/v1/conversations/\(conversationId)/clear", method: "POST", body: [String: String]())
    }

    func removePairedDevice(conversationId: String) async throws {
        try await registerDevice()
        let _: NexaActionResponse = try await send(path: "/v1/conversations/\(conversationId)/device", method: "DELETE", body: Optional<Int>.none)
    }

    func editMessage(conversationId: String, messageId: String, text: String) async throws {
        try await registerDevice()
        let _: NexaActionResponse = try await send(path: "/v1/conversations/\(conversationId)/messages/\(messageId)", method: "PATCH", body: ["body": text])
    }

    func deleteMessage(conversationId: String, messageId: String) async throws {
        try await registerDevice()
        let _: NexaActionResponse = try await send(path: "/v1/conversations/\(conversationId)/messages/\(messageId)", method: "DELETE", body: Optional<Int>.none)
    }

    func markRead(conversationId: String) async throws {
        try await registerDevice()
        let _: NexaActionResponse = try await send(path: "/v1/conversations/\(conversationId)/read", method: "POST", body: [String: String]())
    }

    func signOut() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: tokenKey]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: "nexa.device_id")
        UserDefaults.standard.removeObject(forKey: "nexa.conversation_id")
    }

    func sendMessage(conversationId: String, text: String) async throws -> NexaMessage {
        try await registerDevice()
        let payload: [String: String] = ["body": text, "clientMessageId": UUID().uuidString.replacingOccurrences(of: "-", with: "")]
        let result: MessageResponse = try await send(path: "/v1/conversations/\(conversationId)/messages", method: "POST", body: payload)
        return result.message
    }

    func uploadAttachment(conversationId: String, name: String, mimeType: String, data: Data) async throws {
        guard !data.isEmpty && data.count <= 25 * 1024 * 1024 else { throw NexaAPIError.server("File must be 25 MB or smaller.") }
        try await registerDevice()
        let payload: [String: String] = [
            "name": name, "mimeType": mimeType, "size": String(data.count),
            "clientMessageId": UUID().uuidString.replacingOccurrences(of: "-", with: "")
        ]
        let initBody: [String: Any] = ["name": name, "mimeType": mimeType, "size": data.count,
                                       "clientMessageId": payload["clientMessageId"]!]
        let initData = try JSONSerialization.data(withJSONObject: initBody)
        var initRequest = URLRequest(url: NexaAPIConfig.baseURL.appending(path: "/v1/conversations/\(conversationId)/attachments"))
        initRequest.httpMethod = "POST"
        initRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = loadToken() { initRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        initRequest.httpBody = initData
        let (responseData, response) = try await URLSession.shared.data(for: initRequest)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: responseData)["error"]) ?? "Attachment initialization failed."
            throw NexaAPIError.server(message)
        }
        let initResult = try JSONDecoder().decode(AttachmentInitResponse.self, from: responseData)
        for index in 0..<initResult.chunkCount {
            let start = index * initResult.chunkSize
            let end = min(data.count, start + initResult.chunkSize)
            var request = URLRequest(url: NexaAPIConfig.baseURL.appending(path: "/v1/attachments/\(initResult.attachmentId)/chunks/\(index)"))
            request.httpMethod = "PUT"
            request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
            if let token = loadToken() { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
            request.httpBody = data.subdata(in: start..<end)
            let (_, chunkResponse) = try await URLSession.shared.data(for: request)
            guard let chunkHTTP = chunkResponse as? HTTPURLResponse, (200...299).contains(chunkHTTP.statusCode) else {
                throw NexaAPIError.server("Could not upload attachment part \(index + 1).")
            }
        }
        var complete = URLRequest(url: NexaAPIConfig.baseURL.appending(path: "/v1/attachments/\(initResult.attachmentId)/complete"))
        complete.httpMethod = "POST"
        if let token = loadToken() { complete.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        complete.setValue("application/json", forHTTPHeaderField: "Content-Type")
        complete.httpBody = Data("{}".utf8)
        let (_, completeResponse) = try await URLSession.shared.data(for: complete)
        guard let completeHTTP = completeResponse as? HTTPURLResponse, (200...299).contains(completeHTTP.statusCode) else {
            throw NexaAPIError.server("Attachment upload could not be completed.")
        }
    }

    func downloadAttachment(_ message: NexaMessage) async throws -> Data {
        guard let id = message.attachmentId, let count = message.attachmentChunkCount else { throw NexaAPIError.invalidResponse }
        try await registerDevice()
        var result = Data()
        for index in 0..<count {
            var request = URLRequest(url: NexaAPIConfig.baseURL.appending(path: "/v1/attachments/\(id)/chunks/\(index)"))
            request.httpMethod = "GET"
            if let token = loadToken() { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
            let (part, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw NexaAPIError.server("Could not download attachment part \(index + 1).")
            }
            result.append(part)
        }
        return result
    }

    private func send<T: Decodable, Body: Encodable>(path: String, method: String, authenticated: Bool = true, body: Body?) async throws -> T {
        var request = URLRequest(url: NexaAPIConfig.baseURL.appending(path: path))
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = loadToken(), authenticated {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw NexaAPIError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data)["error"]) ?? "Request failed (HTTP \(http.statusCode))."
            throw NexaAPIError.server(message)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func saveToken(_ token: String) {
        let data = Data(token.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: tokenKey]
        SecItemDelete(query as CFDictionary)
        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(insert as CFDictionary, nil)
    }

    private func loadToken() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: tokenKey, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
