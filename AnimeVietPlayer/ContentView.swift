import SwiftUI
import AVKit

private let apiBase = URL(string: "https://api.animapper.net/api/v1")!

struct Anime: Codable, Identifiable { let id: Int; let titles: [String: String]; let images: Images; let status: String?; let format: String?; var catalogOnly: Bool? = nil; var title: String { titles["vi"] ?? titles["en"] ?? titles["ja"] ?? "Không có tiêu đề" } }
struct Images: Codable { let coverLg: String?; let coverMd: String?; let bannerUrl: String? }
struct SearchResponse: Codable { let results: [Anime] }

@MainActor final class AnimeStore: ObservableObject {
    @Published var items: [Anime] = []; @Published var query = ""; @Published var loading = false; @Published var error: String?
    func load() async { await request(makeURL([("mediaType", "ANIME"), ("sortBy", "POPULARITY"), ("sortOrder", "DESC"), ("limit", "24")])) }
    func search() async { await request(makeURL([("title", query), ("mediaType", "ANIME"), ("limit", "24")])) }
    private func makeURL(_ values: [(String, String)]) -> URL { var c = URLComponents(url: apiBase.appendingPathComponent("search"), resolvingAgainstBaseURL: false)!; c.queryItems = values.map { URLQueryItem(name: $0.0, value: $0.1) }; return c.url! }
    private func request(_ url: URL) async {
        loading = true
        defer { loading = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse else { throw StreamError.invalid }
            guard (200..<300).contains(http.statusCode) else { throw StreamError.http(http.statusCode) }
            items = try JSONDecoder().decode(SearchResponse.self, from: data).results
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            do {
                let title = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name == "title" })?.value ?? ""
                var fallback = URLComponents(string: title.isEmpty
                    ? "https://api.jikan.moe/v4/top/anime" : "https://api.jikan.moe/v4/anime")!
                fallback.queryItems = [URLQueryItem(name: "limit", value: "24")]
                if !title.isEmpty { fallback.queryItems?.append(URLQueryItem(name: "q", value: title)) }
                let (data, response) = try await URLSession.shared.data(from: fallback.url!)
                guard let http = response as? HTTPURLResponse else { throw StreamError.invalid }
                guard (200..<300).contains(http.statusCode) else { throw StreamError.http(http.statusCode) }
                items = try JSONDecoder().decode(FallbackCatalog.self, from: data).data.map { entry in
                    Anime(id: entry.mal_id, titles: ["en": entry.title],
                          images: Images(coverLg: entry.images?.jpg?.large_image_url, coverMd: nil, bannerUrl: nil),
                          status: nil, format: entry.type, catalogOnly: true)
                }
                self.error = nil
            } catch {
                if !Task.isCancelled { self.error = "Không tải được danh mục. Kéo xuống để thử lại." }
            }
        }
    }

}

private struct FallbackCatalog: Decodable {
    struct Entry: Decodable {
        struct Artwork: Decodable {
            struct JPG: Decodable { let large_image_url: String? }
            let jpg: JPG?
        }
        let mal_id: Int
        let title: String
        let images: Artwork?
        let type: String?
    }
    let data: [Entry]
}

struct ContentView: View {
    @StateObject private var store = AnimeStore()
    var body: some View { TabView { NavigationStack { ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 16) { ForEach(store.items) { anime in NavigationLink { DetailView(anime: anime) } label: { AnimeCard(anime: anime) } } }.padding() }.refreshable { if store.query.isEmpty { await store.load() } else { await store.search() } }.navigationTitle("AnimeVietPlayer").searchable(text: $store.query, prompt: "Tìm anime").onSubmit(of: .search) { Task { await store.search() } }.task { if store.items.isEmpty { await store.load() } }.overlay { if store.loading { ProgressView() }; if let error = store.error { Text(error).foregroundStyle(.secondary).padding(.top, 80) } } }.tabItem { Label("Trang chủ", systemImage: "house") }; Text("Yêu thích sẽ được thêm sau").tabItem { Label("Yêu thích", systemImage: "heart") } }.tint(.pink) }
}
struct AnimeCard: View { let anime: Anime; var body: some View { VStack(alignment: .leading, spacing: 6) { AsyncImage(url: URL(string: anime.images.coverLg ?? anime.images.coverMd ?? "")) { $0.resizable().scaledToFill() } placeholder: { Color.gray.opacity(0.25) }.frame(height: 220).clipped().clipShape(RoundedRectangle(cornerRadius: 10)); Text(anime.title).font(.headline).lineLimit(2); Text(anime.format ?? "Anime").font(.caption).foregroundStyle(.secondary) } } }
private struct Episode: Decodable, Identifiable {
    let episodeId: String
    let title: String?
    var id: String { episodeId }
}

private struct EpisodeResponse: Decodable {
    struct Group: Decodable { let episodes: [Episode] }
    let episodes: [Episode]

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        if let episodes = try fields.decodeIfPresent([Episode].self, forKey: .episodes) {
            self.episodes = episodes
        } else {
            self.episodes = try fields.decode(Group.self, forKey: .result).episodes
        }
    }

    enum Keys: String, CodingKey { case episodes, result }
}

private struct StreamSource: Decodable {
    let type: String
    let url: URL
}

private enum StreamError: LocalizedError {
    case http(Int)
    case invalid
    case unsupported

    var errorDescription: String? {
        switch self {
        case .http(let code): return "Nguồn phim trả về lỗi HTTP \(code)."
        case .invalid: return "Phản hồi từ nguồn phim không hợp lệ."
        case .unsupported: return "Tập này chưa có luồng HLS HTTPS để phát trong app."
        }
    }
}

private func fetch<Value: Decodable>(
    _ path: String, parameters: [String: String]
) async throws -> Value {
    var components = URLComponents(
        url: apiBase.appendingPathComponent(path), resolvingAgainstBaseURL: false
    )
    components?.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
    guard let url = components?.url else { throw StreamError.invalid }
    let (data, response) = try await URLSession.shared.data(from: url)
    guard let http = response as? HTTPURLResponse else { throw StreamError.invalid }
    guard (200..<300).contains(http.statusCode) else { throw StreamError.http(http.statusCode) }
    return try JSONDecoder().decode(Value.self, from: data)
}

struct DetailView: View {
    let anime: Anime
    @State private var episodes: [Episode]?
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        List {
            Section {
                AnimeCard(anime: anime)
            }
            Section("Tập phim • AnimeVietSub") {
                if anime.catalogOnly == true {
                    Text("Đang dùng danh mục dự phòng. Nguồn tập AnimeVietSub tạm thời không truy cập được.")
                } else if let error {
                    Text(error).foregroundStyle(.secondary)
                    Button("Thử lại") { attempt += 1 }
                } else if let episodes {
                    if episodes.isEmpty { Text("Nguồn chưa có tập cho phim này.") }
                    ForEach(Array(episodes.enumerated()), id: \.element.id) { index, episode in
                        let label = episode.title ?? "Tập \(index + 1)"
                        NavigationLink(label) { EpisodePlayer(episode: episode, label: label) }
                    }
                } else {
                    ProgressView("Đang tải tập")
                }
            }
        }
        .navigationTitle(anime.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: attempt) {
            guard anime.catalogOnly != true else { return }
            error = nil
            do {
                let response: EpisodeResponse = try await fetch("stream/episodes", parameters: [
                    "id": String(anime.id), "provider": "ANIMEVIETSUB"
                ])
                episodes = response.episodes
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}

private struct EpisodePlayer: View {
    let episode: Episode
    let label: String
    @State private var player: AVPlayer?
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        Group {
            if let error {
                VStack(spacing: 16) {
                    Text(error).multilineTextAlignment(.center)
                    Button("Thử lại") { attempt += 1 }
                }.padding()
            } else if let player {
                VideoPlayer(player: player)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)
                    .onReceive(NotificationCenter.default.publisher(
                        for: .AVPlayerItemFailedToPlayToEndTime, object: player.currentItem
                    )) { _ in
                        self.error = "Không phát được luồng video trên mạng hiện tại."
                    }
            } else {
                ProgressView("Đang mở video")
            }
        }
        .navigationTitle(label)
        .task(id: attempt) {
            player?.pause()
            player = nil
            error = nil
            do {
                let source: StreamSource = try await fetch("stream/source", parameters: [
                    "episodeData": episode.episodeId, "provider": "ANIMEVIETSUB", "server": "DU"
                ])
                guard source.type.uppercased() == "HLS", source.url.scheme == "https",
                      source.url.host != nil else { throw StreamError.unsupported }
                try Task.checkCancellation()
                let nextPlayer = AVPlayer(url: source.url)
                player = nextPlayer
                nextPlayer.play()
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
        .onDisappear { player?.pause() }
    }
}
