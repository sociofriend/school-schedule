import Foundation
import Observation

/// Shared class-room state and client.
/// Talks to `ClassServer` when a server URL is configured, and gracefully works in local mode for offline preview/testing.
@MainActor
@Observable
final class ClassRoomStore {
    enum PostKind: String, Codable, CaseIterable, Identifiable {
        case insight
        case homework
        case note

        var id: Self { self }

        var title: String {
            switch self {
            case .insight: "Միտք"
            case .homework: "Տնային"
            case .note: "Գրառում"
            }
        }

        var emoji: String {
            switch self {
            case .insight: "💬"
            case .homework: "📚"
            case .note: "✏️"
            }
        }
    }

    struct Member: Codable, Identifiable, Hashable {
        let id: String
        let name: String
        let emoji: String
        let isAdmin: Bool
    }

    struct Post: Codable, Identifiable, Hashable {
        let id: String
        let dayKey: String // yyyy-MM-dd
        let subject: String
        let kind: PostKind
        let text: String
        let authorName: String
        let authorEmoji: String
        let isAdminAuthor: Bool
        let createdAt: String
    }

    struct Room: Codable, Hashable {
        let code: String
        var name: String
        var grade: Int?
        var members: [Member]
        var schedule: Timetable
        var posts: [Post]
    }

    private struct RoomResponse: Codable { let room: Room }
    private struct CreateResponse: Codable { let code: String; let adminToken: String; let coAdminPin: String; let room: Room }
    private struct JoinResponse: Codable { let room: Room; let adminToken: String? }

    private static let roomKey = "classroom.room"
    private static let adminTokenKey = "classroom.adminToken"
    private static let coAdminPinKey = "classroom.coAdminPin"
    private static let serverURLKey = "classroom.serverURL"

    var room: Room? { didSet { persistLocal() } }
    var adminToken: String? { didSet { AppGroup.defaults.set(adminToken, forKey: Self.adminTokenKey) } }
    var coAdminPin: String? { didSet { AppGroup.defaults.set(coAdminPin, forKey: Self.coAdminPinKey) } }
    var serverURLString: String {
        didSet { AppGroup.defaults.set(serverURLString.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.serverURLKey) }
    }
    var isLoading = false
    var statusMessage: String?

    var isAdmin: Bool { adminToken != nil }

    private var baseURL: URL? {
        let trimmed = serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed)
    }

    init() {
        serverURLString = AppGroup.defaults.string(forKey: Self.serverURLKey) ?? ""
        adminToken = AppGroup.defaults.string(forKey: Self.adminTokenKey)
        coAdminPin = AppGroup.defaults.string(forKey: Self.coAdminPinKey)
        if let data = AppGroup.defaults.data(forKey: Self.roomKey),
           let decoded = try? JSONDecoder().decode(Room.self, from: data) {
            room = decoded
        }
    }

    /// Creates a new shared class room (for teachers/parents).
    func createRoom(name: String, grade: Int?, creatorName: String, creatorEmoji: String, schedule: Timetable) async {
        isLoading = true
        defer { isLoading = false }

        if let base = baseURL {
            do {
                let payload: [String: Any] = [
                    "name": name,
                    "grade": grade as Any,
                    "creatorName": creatorName,
                    "creatorEmoji": creatorEmoji,
                    "schedule": try JSONSerialization.jsonObject(with: JSONEncoder().encode(schedule))
                ]
                let data = try await request(url: base.appendingPathComponent("rooms"), method: "POST", json: payload)
                let decoded = try JSONDecoder().decode(CreateResponse.self, from: data)
                room = decoded.room
                adminToken = decoded.adminToken
                coAdminPin = decoded.coAdminPin
                statusMessage = "Սենյակը ստեղծվեց՝ \(decoded.code)"
                return
            } catch {
                statusMessage = "Սերվերին միանալ չհաջողվեց, բացվեց տեղային ռեժիմով։"
            }
        }

        // Local/offline fallback so the full class-room experience works even before deploying the server.
        let code = Self.randomCode()
        let pin = String(Int.random(in: 1000...9999))
        room = Room(
            code: code,
            name: name.isEmpty ? "Իմ դասարանը" : name,
            grade: grade,
            members: [Member(id: UUID().uuidString, name: creatorName.isEmpty ? "Ադմին" : creatorName, emoji: creatorEmoji, isAdmin: true)],
            schedule: schedule,
            posts: []
        )
        adminToken = UUID().uuidString
        coAdminPin = pin
        statusMessage = "Սենյակը ստեղծվեց՝ \(code)"
    }

    /// Joins an existing class room using its 6-character code (and optional 4-digit co-admin PIN).
    func joinRoom(code: String, name: String, emoji: String, pin: String = "") async {
        let cleanCode = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleanCode.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }

        if let base = baseURL {
            do {
                let payload: [String: Any] = [
                    "name": name.isEmpty ? "Աշակերտ" : name,
                    "emoji": emoji,
                    "coAdminPin": pin.trimmingCharacters(in: .whitespacesAndNewlines)
                ]
                let data = try await request(url: base.appendingPathComponent("rooms/\(cleanCode)/join"), method: "POST", json: payload)
                let decoded = try JSONDecoder().decode(JoinResponse.self, from: data)
                room = decoded.room
                adminToken = decoded.adminToken
                statusMessage = "Միացար \(decoded.room.name) սենյակին"
                return
            } catch {
                statusMessage = "Սենյակը չգտնվեց կամ սերվերը հասանելի չէ։"
                return
            }
        }

        // Local preview join when no server URL is set.
        let isCoAdmin = !pin.isEmpty
        room = Room(
            code: cleanCode,
            name: "Դասարան \(cleanCode)",
            grade: nil,
            members: [Member(id: UUID().uuidString, name: name.isEmpty ? "Աշակերտ" : name, emoji: emoji, isAdmin: isCoAdmin)],
            schedule: Timetable(),
            posts: []
        )
        adminToken = isCoAdmin ? UUID().uuidString : nil
        statusMessage = "Միացար տեղային սենյակին՝ \(cleanCode)"
    }

    func refresh() async {
        guard let base = baseURL, let code = room?.code else { return }
        isLoading = true
        defer { isLoading = false }
        if let data = try? await request(url: base.appendingPathComponent("rooms/\(code)"), method: "GET"),
           let decoded = try? JSONDecoder().decode(RoomResponse.self, from: data) {
            room = decoded.room
        }
    }

    /// Admin publishes their timetable as the class's default schedule.
    func publishSchedule(_ schedule: Timetable) async {
        guard isAdmin, var current = room else { return }
        current.schedule = schedule
        room = current
        if let base = baseURL, let token = adminToken {
            if let encoded = try? JSONEncoder().encode(schedule),
               let obj = try? JSONSerialization.jsonObject(with: encoded),
               let data = try? await request(url: base.appendingPathComponent("rooms/\(current.code)/schedule"),
                                             method: "PUT", json: ["schedule": obj], adminToken: token),
               let decoded = try? JSONDecoder().decode(RoomResponse.self, from: data) {
                room = decoded.room
            }
        }
        statusMessage = "Դասացուցակը հրապարակվեց դասարանի համար ✅"
    }

    /// Posts a laconic insight, homework, or note under a subject for today or tomorrow.
    func addPost(day: Date, subject: String, kind: PostKind, text: String, authorName: String, authorEmoji: String) async {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, var current = room else { return }
        let dayKey = Self.dayKey(for: day)

        if let base = baseURL {
            let payload: [String: Any] = [
                "dayKey": dayKey,
                "subject": subject,
                "kind": kind.rawValue,
                "text": clean,
                "authorName": authorName.isEmpty ? "Աշակերտ" : authorName,
                "authorEmoji": authorEmoji
            ]
            if let data = try? await request(url: base.appendingPathComponent("rooms/\(current.code)/posts"),
                                             method: "POST", json: payload, adminToken: adminToken),
               let decoded = try? JSONDecoder().decode(RoomResponse.self, from: data) {
                room = decoded.room
                return
            }
        }

        let post = Post(
            id: UUID().uuidString,
            dayKey: dayKey,
            subject: subject,
            kind: kind,
            text: clean,
            authorName: authorName.isEmpty ? "Աշակերտ" : authorName,
            authorEmoji: authorEmoji,
            isAdminAuthor: isAdmin,
            createdAt: ISO8601DateFormatter().string(from: .now)
        )
        current.posts.insert(post, at: 0)
        room = current
    }

    /// Admin removes any comment, homework, or note to keep the class space clean.
    func deletePost(_ post: Post) async {
        guard isAdmin, var current = room else { return }
        current.posts.removeAll { $0.id == post.id }
        room = current
        if let base = baseURL, let token = adminToken {
            _ = try? await request(url: base.appendingPathComponent("rooms/\(current.code)/posts/\(post.id)"),
                                   method: "DELETE", adminToken: token)
        }
    }

    func leaveRoom() {
        room = nil
        adminToken = nil
        coAdminPin = nil
        statusMessage = nil
    }

    func posts(on day: Date, subject: String) -> [Post] {
        let key = Self.dayKey(for: day)
        return (room?.posts ?? []).filter { $0.dayKey == key && $0.subject == subject }
    }

    static func dayKey(for date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private func persistLocal() {
        if let room, let data = try? JSONEncoder().encode(room) {
            AppGroup.defaults.set(data, forKey: Self.roomKey)
        } else {
            AppGroup.defaults.removeObject(forKey: Self.roomKey)
        }
    }

    private func request(url: URL, method: String, json: [String: Any]? = nil, adminToken: String? = nil) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 8
        if let adminToken { req.setValue(adminToken, forHTTPHeaderField: "X-Admin-Token") }
        if let json {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private static func randomCode() -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<6).compactMap { _ in chars.randomElement() })
    }
}
