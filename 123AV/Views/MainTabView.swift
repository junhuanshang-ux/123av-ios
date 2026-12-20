import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("首页", systemImage: "house.fill")
            }

            NavigationStack {
                ListingView(mode: .new)
            }
            .tabItem {
                Label("最新", systemImage: "sparkles")
            }

            NavigationStack {
                ListingView(mode: .hot)
            }
            .tabItem {
                Label("热门", systemImage: "flame.fill")
            }

            NavigationStack {
                SearchView()
            }
            .tabItem {
                Label("搜索", systemImage: "magnifyingglass")
            }

            NavigationStack {
                FavoritesView()
            }
            .tabItem {
                Label("我的", systemImage: "person.fill")
            }
        }
        .tint(Theme.accent)
    }
}
