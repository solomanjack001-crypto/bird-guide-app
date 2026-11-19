import SwiftUI

@main
struct BirdsApp: App {
    @StateObject private var pack = DataPackManager()
    @StateObject private var favorites = FavoritesStore()
    @StateObject private var audio = AudioPlayer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(pack)
                .environmentObject(favorites)
                .environmentObject(audio)
                .task { await pack.bootstrap() }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var pack: DataPackManager
    @EnvironmentObject var audio: AudioPlayer
    /// 0 = 跟随系统， 1 = 浅色， 2 = 深色 (set in 我的 → 外观）
    @AppStorage("appearance") private var appearance = 0
    @State private var showPlayer = false
    @State private var selectedTab = 0

    /// Distance from the safe-area bottom to just above the tab bar:
    /// the iOS 26 floating bar sits higher than the classic bar.
    private static var miniPlayerBottomPadding: CGFloat {
        if #available(iOS 26.0, *) { return 64 }
        return 50
    }

    var body: some View {
        Group {
            if let db = pack.database, pack.phase == .ready {
                ZStack(alignment: .bottom) {
                TabView(selection: $selectedTab) {
                    DiscoverView(db: db)
                        .tabItem { Label("发现", systemImage: "safari") }
                        .tag(0)
                    GuideView(db: db)
                        .tabItem { Label("图鉴", systemImage: "books.vertical") }
                        .tag(1)
                    PlayTabView(db: db)
                        .tabItem { Label("播放", systemImage: "waveform") }
                        .tag(2)
                    QuizView()
                        .tabItem { Label("猜叫声", systemImage: "ear") }
                        .tag(3)
                    MineView(db: db)
                        .tabItem { Label("我的", systemImage: "person.crop.circle") }
                        .tag(4)
                }
                .onReceive(NotificationCenter.default.publisher(for: .switchToGuideSearch)) { _ in
                    selectedTab = 1
                }
                .onReceive(NotificationCenter.default.publisher(for: .switchToGuideTab)) { _ in
                    selectedTab = 1
                }
                .tint(Color.moss)
                .sheet(isPresented: $showPlayer) {
                    PlayerView()
                }
                .onReceive(NotificationCenter.default.publisher(for: .openFullPlayer)) { _ in
                    showPlayer = true
                }
                // The mini player is an overlay sibling of the TabView,
                // never a conditional modifier on it: toggling
                // `tabViewBottomAccessory` rebuilt the whole TabView and
                // reset every tab's navigation stack to its root
                // (reported 2026-11-19: play/close on the detail page
                // "returned to the home page").
                if audio.nowPlaying != nil {
                    MiniPlayerBar()
                        .padding(.bottom, Self.miniPlayerBottomPadding)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                }
                .animation(.easeInOut(duration: 0.25), value: audio.nowPlaying != nil)
            } else {
                DataPackStatusView()
            }
        }
        .preferredColorScheme(appearance == 1 ? .light : appearance == 2 ? .dark : nil)
    }
}

struct DataPackStatusView: View {
    @EnvironmentObject var pack: DataPackManager

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bird")
                .font(.system(size: 56))
                .foregroundStyle(Color.moss)
            Text("Birds · 世界鸟类图鉴")
                .font(.title3.bold())
                .foregroundStyle(Color.ink)
            switch pack.phase {
            case .checking:
                ProgressView("正在检查数据包…")
            case .downloading:
                ProgressView("正在下载鸟类数据包（约 19MB）…")
            case .unpacking:
                ProgressView("正在解压数据包…")
            case .failed(let message):
                Text("数据包没准备好：\(message)")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                Button("重试") { Task { await pack.bootstrap() } }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.moss)
            case .ready:
                ProgressView()
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .paperBackground()
    }
}
