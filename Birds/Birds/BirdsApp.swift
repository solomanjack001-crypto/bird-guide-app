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

    var body: some View {
        if let db = pack.database, pack.phase == .ready {
            TabView {
                BrowseView(db: db)
                    .tabItem { Label("图鉴", systemImage: "books.vertical") }
                DailyBirdView(db: db)
                    .tabItem { Label("每日一鸟", systemImage: "sun.max") }
                QuizView()
                    .tabItem { Label("猜叫声", systemImage: "ear") }
                ProfileView(db: db)
                    .tabItem { Label("我的", systemImage: "person.crop.circle") }
            }
        } else {
            DataPackStatusView()
        }
    }
}

struct DataPackStatusView: View {
    @EnvironmentObject var pack: DataPackManager

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bird")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("Birds · 世界鸟类图鉴")
                .font(.title3.bold())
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
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                Button("重试") { Task { await pack.bootstrap() } }
                    .buttonStyle(.borderedProminent)
            case .ready:
                ProgressView()
            }
        }
        .padding()
    }
}
