import Kingfisher
import SwiftUI

@main
struct BirdsApp: App {
    @StateObject private var pack = DataPackManager()
    @StateObject private var favorites = FavoritesStore()
    @StateObject private var audio = AudioPlayer()
    @StateObject private var entitlement = EntitlementStore()
    @StateObject private var ownStickers = OwnStickerStore()
    @StateObject private var lifeList = LifeListStore()

    init() {
        // Image cache (Kingfisher): memory + disk tiers, sized for the
        // sticker/photo library; entries expire after 30 days.
        let cache = KingfisherManager.shared.cache
        cache.memoryStorage.config.totalCostLimit = 60 * 1024 * 1024
        cache.diskStorage.config.sizeLimit = 600 * 1024 * 1024
        cache.diskStorage.config.expiration = .days(30)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(pack)
                .environmentObject(favorites)
                .environmentObject(audio)
                .environmentObject(entitlement)
                .environmentObject(ownStickers)
                .environmentObject(lifeList)
                .task { await pack.bootstrap() }
                // Paywall: reconcile the cached unlock flag with
                // StoreKit entitlements at launch.
                .task { await entitlement.refreshEntitlements() }
                // Own-sticker manifest: adopt a newer remote set in
                // the background; the seed/persisted set already
                // covers this launch.
                .task { await ownStickers.refresh() }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var pack: DataPackManager
    /// 0 = 跟随系统， 1 = 浅色， 2 = 深色 (set in 我的 → 外观）
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showPlayer = false
    @State private var selectedTab = 0

    var body: some View {
        Group {
            if !hasSeenOnboarding {
                // First launch only: welcome cover + three-page guide
                // over the pack bootstrap (docs/onboarding-and-rating.md).
                // Later launches go straight to the status view while
                // a pack update downloads.
                OnboardingView { hasSeenOnboarding = true }
            } else if let db = pack.database, pack.phase == .ready {
                // The welcome cover is page 0 of onboarding (2026-11-20
                // spec); there is no separate welcome step anymore.
                TabView(selection: $selectedTab) {
                    DiscoverView(db: db)
                        .tabItem { Label("发现", systemImage: "safari") }
                        .tag(0)
                    GuideView(db: db)
                        .tabItem { Label("图鉴", systemImage: "books.vertical") }
                        .tag(1)
                    QuizView(db: db)
                        .tabItem { Label("猜叫声", systemImage: "ear") }
                        .tag(2)
                    // No standalone 播放 tab (泉, 2026-11-19): Discover
                    // （今日之声/热门鸟鸣） and Guide cover discovery and
                    // quick listening; the full player opens from any
                    // recording row. PlayTabView was removed.
                    MineView(db: db)
                        .tabItem { Label("我的", systemImage: "person.crop.circle") }
                        .tag(3)
                }
                    .onReceive(NotificationCenter.default.publisher(for: .switchToGuideSearch)) { _ in
                        selectedTab = 1
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .switchToGuideTab)) { _ in
                        selectedTab = 1
                    }
                    .tint(Color.mossDeep)
                    .sheet(isPresented: $showPlayer) {
                        PlayerView()
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .openFullPlayer)) { _ in
                        showPlayer = true
                    }
                    // No bottom mini player bar (泉, 2026-11-19): playback
                    // state lives on the recording row itself (highlight,
                    // pause icon, progress line). The bar's conditional
                    // tabViewBottomAccessory also rebuilt the whole TabView
                    // on play/stop and reset navigation to the root.
            } else {
                DataPackStatusView()
            }
        }
        .onAppear {
            // Rating gate: prompts never fire in the first session.
            RatingPrompt.noteSessionStart()
            // 「我的」观鸟天数 starts counting at first launch.
            if UserDefaults.standard.double(forKey: "stats.firstDay") == 0 {
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "stats.firstDay")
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
            Text("翠语 · 世界鸟类图鉴")
                .font(.title3.bold())
                .foregroundStyle(Color.ink)
            switch pack.phase {
            case .checking:
                ProgressView("正在检查数据包…")
            case .downloading:
                ProgressView("正在下载鸟类数据包…")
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
