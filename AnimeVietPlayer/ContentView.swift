import SwiftUI
import AVKit

private let apiBase = URL(string: "https://api.animapper.net/api/v1")!

struct Anime: Codable, Identifiable { let id: Int; let titles: [String: String]; let images: Images; let status: String?; let format: String?; var title: String { titles["vi"] ?? titles["en"] ?? titles["ja"] ?? "Không có tiêu đề" } }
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
            if !Task.isCancelled {
                self.error = "Không kết nối được nguồn AnimeVietSub. Kéo xuống để thử lại."
            }
        }
    }
}

private struct AnimeVietSubView: View {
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
                if let error {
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


struct ContentView: View {
    @AppStorage("catalogSource") private var source = "KKPhim"

    var body: some View {
        VStack(spacing: 0) {
            Picker("Nguồn phim", selection: $source) {
                Text("KKPhim").tag("KKPhim")
                Text("AnimeVietSub").tag("AnimeVietSub")
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            if source == "KKPhim" {
                KKCatalogView()
            } else {
                AnimeVietSubView()
            }
        }
    }
}

private struct KKCatalog: Decodable {
    struct Page: Decodable {
        let items: [Film]
        let APP_DOMAIN_CDN_IMAGE: String?
    }
    struct Film: Decodable, Identifiable {
        let slug: String
        let name: String
        let poster_url: String?
        var id: String { slug }
    }
    let data: Page
}

private struct KKDetail: Decodable {
    struct Server: Decodable {
        let server_name: String
        let server_data: [Episode]
    }
    struct Episode: Decodable {
        let name: String
        let link_m3u8: URL?
    }
    let episodes: [Server]
}

private func kkGet<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
    var url = URLComponents()
    url.scheme = "https"
    url.host = "phimapi.com"
    url.path = path
    url.queryItems = query.isEmpty ? nil : query
    guard let address = url.url else { throw StreamError.invalid }
    let (data, response) = try await URLSession.shared.data(from: address)
    guard let http = response as? HTTPURLResponse else { throw StreamError.invalid }
    guard (200..<300).contains(http.statusCode) else { throw StreamError.http(http.statusCode) }
    return try JSONDecoder().decode(T.self, from: data)
}

private struct KKCatalogView: View {
    @State private var page: KKCatalog.Page?
    @State private var query = ""
    @State private var search = ""
    @State private var failed = false

    var body: some View {
        NavigationStack {
            List {
                if failed { Text("Không tải được KKPhim. Kéo xuống để thử lại.") }
                if let page {
                    ForEach(page.items) { film in
                        NavigationLink {
                            KKDetailView(film: film)
                        } label: {
                            HStack {
                                AsyncImage(url: poster(for: film, in: page)) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: { Color.gray.opacity(0.2) }
                                .frame(width: 48, height: 68)
                                .clipped()
                                Text(film.name)
                            }
                        }
                    }
                    if page.items.isEmpty { Text("Không tìm thấy phim.") }
                } else if !failed {
                    ProgressView("Đang tải phim")
                }
            }
            .navigationTitle("Anime & hoạt hình")
            .searchable(text: $query, prompt: "Tìm trên KKPhim")
            .onSubmit(of: .search) { search = query.trimmingCharacters(in: .whitespacesAndNewlines) }
            .onChange(of: query) { if $0.isEmpty { search = "" } }
            .task(id: search) { await load() }
            .refreshable { await load() }
        }
    }

    private func poster(for film: KKCatalog.Film, in page: KKCatalog.Page) -> URL? {
        guard let poster = film.poster_url, !poster.isEmpty else { return nil }
        if let url = URL(string: poster), url.scheme == "https" { return url }
        guard let base = page.APP_DOMAIN_CDN_IMAGE.flatMap(URL.init(string:)) else { return nil }
        return base.appendingPathComponent("uploads/movies").appendingPathComponent(poster)
    }

    private func load() async {
        let term = search
        failed = false
        do {
            let path = term.isEmpty ? "/v1/api/danh-sach/hoat-hinh" : "/v1/api/tim-kiem"
            let params = term.isEmpty ? [] : [URLQueryItem(name: "keyword", value: term)]
            let result: KKCatalog = try await kkGet(path, query: params)
            if !Task.isCancelled && term == search { page = result.data }
        } catch {
            if !Task.isCancelled && term == search { failed = true }
        }
    }
}

private struct KKDetailView: View {
    let film: KKCatalog.Film
    @State private var detail: KKDetail?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        List {
            if failed {
                Button("Không tải được tập. Thử lại") { attempt += 1 }
            } else if let detail {
                ForEach(detail.episodes.indices, id: \.self) { i in
                    let server = detail.episodes[i]
                    Section(server.server_name) {
                        ForEach(server.server_data.indices, id: \.self) { j in
                            let episode = server.server_data[j]
                            if let url = episode.link_m3u8, url.scheme == "https", url.host != nil {
                                NavigationLink(episode.name) { KKPlayerView(url: url) }
                            } else {
                                Text("\(episode.name) · Không có HLS")
                            }
                        }
                    }
                }
                if detail.episodes.isEmpty { Text("Chưa có tập.") }
            } else {
                ProgressView("Đang tải tập")
            }
        }
        .navigationTitle(film.name)
        .task(id: attempt) {
            failed = false
            do { detail = try await kkGet("/phim/\(film.slug)") }
            catch { if !Task.isCancelled { failed = true } }
        }
    }
}

private struct KKPlayerView: View {
    let url: URL
    @State private var player: AVPlayer?

    var body: some View {
        VideoPlayer(player: player)
            .background(Color.black)
            .task {
                let activePlayer = AVPlayer(url: url)
                player = activePlayer
                activePlayer.play()
            }
            .onDisappear { player?.pause() }
    }
}
