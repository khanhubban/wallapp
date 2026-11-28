//
//  HomeScreenView.swift
//  StillScenes — For You tab: kicker + serif title, Suggested / Liked tabs, photo grid.
//

import WallApp
import SwiftUI

struct HomeScreenView: View {
    let viewState: HomeViewState
    let theme: Theme
    let render: RenderIos
    
    var body: some View {
        ZStack {
            switch(onEnum(of: viewState)) {
            case .loading(_):
                LoadingView(theme: theme, render: render)
            case .data(let data):
                HomeTabPagedView(data: data, render: render, theme: theme)
            case .noData(_):
                let _ = 0 // ignore this
            }
        }
        .animation(.easeInOut, value: viewState)
    }
}


struct HomeTabPagedView: View {
    let data: HomeViewState.Data
    let render: RenderIos
    let theme: Theme
    
    @StateObject var toolbarOffsetController = ScrollOffsetController()
    @EnvironmentObject var navbarOffsetController: ScrollOffsetController
    
    @State private var selectedTab = 0
    
    var body: some View {
        let tabs = data.tabs.tabs
        ZStack(alignment: .top) {
            HomeToolbarView(
                homeTopBarState: data.topBar,
                selectedTab: $selectedTab,
                render: render,
                theme: theme,
                scrollOffsetController: toolbarOffsetController
            )
            .zIndex(1)
            
            CustomPagerView(selectedTab: $selectedTab, pageCount: tabs.count) {
                ForEach(tabs.indices, id: \.self) { index in
                    if let view = tabs[index].view, let viewState = view.viewState as? FeedViewState {
                        FeedGrid(
                            render: render,
                            theme: theme,
                            feedViewState: viewState,
                            scrollOffsetControllers: [
                                toolbarOffsetController,
                                navbarOffsetController
                            ]
                        )
                        .frame(maxHeight: .infinity)
                        .ignoresSafeArea(.all, edges: .all)
                    }
                }
            }
            .frame(maxHeight: .infinity)
            .onChange(of: selectedTab) { index in
                navbarOffsetController.setToShow()
                toolbarOffsetController.setToShow()
            }
        }
        .transition(.fade)
    }
}

struct HomeToolbarView: View {
    let homeTopBarState: HomeTopBarViewState
    @Binding var selectedTab: Int
    let render: RenderIos
    let theme: Theme
    let scrollOffsetController: ScrollOffsetController

    @ObservedObject private var catalog = CatalogKicker.shared

    @State var messageBar: MessageBarViewState? = nil
    @State var headerHeight: CGFloat = 0

    var body: some View {
        let viewSpec = homeTopBarState.viewSpec
        // Same total height as before (the feed's top spacer is sized from it):
        // the old avatar row now holds the kicker + title, the tab strip keeps its height.
        let titleAreaHeight = viewSpec.height.toCGFloat() - viewSpec.tabContainerHeight.toCGFloat()
        let tabTitles = SSBrowse.tabTitles(homeTopBarState.tabs)

        ZStack(alignment: .top) {
            StatusBarView(render: render, theme: theme, color: SS.Palette.bg)
                .zIndex(1.0)
            VStack(alignment: .leading, spacing: 0) {
                StatusBarView(render: render, theme: theme, color: Color.clear)

                if let messageBar {
                    MessageBarView(render: render, theme: theme, viewState: messageBar)
                        .scaleEffect(y: messageBar != nil ? 1 : 0)
                        .background(SS.Palette.bg)
                }

                SSPageTitle(
                    kicker: forYouKicker,
                    title: SSBrowse.forYouTitle
                )
                .frame(maxWidth: .infinity, alignment: .bottomLeading)
                .frame(height: titleAreaHeight, alignment: .bottomLeading)

                SSTabStrip(titles: tabTitles, selectedTab: $selectedTab)
                    .frame(height: viewSpec.tabContainerHeight.toCGFloat())
            }
            .frame(maxWidth: .infinity)
            .frame(height: headerHeight, alignment: .top)
            .background(SS.Palette.bg)
            .onAppear {
                headerHeight = calculateHeaderHeight(viewState: homeTopBarState)
                messageBar = homeTopBarState.messageBar
            }
            .onChange(of: homeTopBarState) { viewState in
                withAnimation {
                    headerHeight = calculateHeaderHeight(viewState: viewState)
                }
                withAnimation {
                    messageBar = viewState.messageBar
                }
            }
            .onChange(of: headerHeight) { newHeight in
                scrollOffsetController.update(maxOffset: newHeight)
            }
            .offset(y: scrollOffsetController.offset)
            .animation(.spring(duration: 0.2), value: scrollOffsetController.offset)
        }
    }

    /// "YOUR PICKS · NATURE, WATER" when For You is built from the onboarding picks; otherwise the
    /// catalog name. No photo count (owner: no counts anywhere).
    private var forYouKicker: String? {
        if let picks = homeTopBarState.picksKicker, !picks.isEmpty {
            return picks.uppercased()
        }
        return SSBrowse.kicker(collectionName: catalog.collectionName, photoCount: 0)
    }

    private func calculateHeaderHeight(viewState: HomeTopBarViewState) -> CGFloat {
        return viewState.viewSpec.height.toCGFloat() + (viewState.messageBar?.viewSpec.maxHeight.toCGFloat() ?? 0) + render.windowFrame.statusBarHeight.toCGFloat()
    }
}


// MARK: - Browse header pieces (shared by For You, Explore, Collection, Artist)

enum SSBrowse {
    static let forYouTitle = "For You"
    static let exploreTitle = "Explore"
    /// Page side margin for titles and kickers.
    static let sideMargin: CGFloat = 20

    /// Number of photo tiles in a loaded feed.
    static func photoCount(in views: [CommonView]) -> Int {
        views.reduce(0) { $0 + ($1.viewState is WallpaperPreviewViewState ? 1 : 0) }
    }

    /// "FROM ORBIT · 46 PHOTOS". Either half may be missing; nil when both are.
    static func kicker(collectionName: String?, photoCount: Int) -> String? {
        var parts: [String] = []
        if let name = collectionName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            parts.append(name)
        }
        if photoCount > 0 {
            parts.append(photoCount == 1 ? "1 photo" : "\(photoCount) photos")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ").uppercased()
    }

    /// Tab labels from a Kotlin tabs state (header labels are `MenuItemLabel`s).
    static func tabTitles(_ tabs: TabsViewState) -> [String] {
        tabs.tabs.map { tab in
            (tab.headerSelected as? MenuItem.MenuItemLabel)?.text.string
                ?? (tab.headerUnselected as? MenuItem.MenuItemLabel)?.text.string
                ?? ""
        }
    }
}

/// Catalog name for kickers, read from the (already running) Explore view model:
/// the first collection in the Explore feed, else the first highlight's label.
/// Uses whatever name the loaded catalog has.
final class CatalogKicker: ObservableObject {
    static let shared = CatalogKicker()

    @Published private(set) var collectionName: String?

    private var task: Task<Void, Never>?

    private init() {
        task = Task { @MainActor [weak self] in
            let vm = InteropModulesIos.shared.appViewModelFactory.createExploreViewModel()
            for await viewState in vm.viewState {
                guard let success = viewState as? ExploreViewState.Success else { continue }
                let name = CatalogKicker.collectionName(from: success)
                if let name, name != self?.collectionName {
                    self?.collectionName = name
                }
            }
        }
    }

    func kicker(photoCount: Int) -> String? {
        SSBrowse.kicker(collectionName: collectionName, photoCount: photoCount)
    }

    static func collectionName(from success: ExploreViewState.Success) -> String? {
        for view in success.feedViewState.views {
            if let collection = view.viewState as? CollectionPreviewViewState, !collection.title.isEmpty {
                return collection.title
            }
        }
        if let page = success.highlightCarouselViewState?.carouselViewState.pages.first,
           let label = page.exhibitViewState.label?.string, !label.isEmpty {
            return label
        }
        return nil
    }
}

/// Kicker + serif page title, left aligned.
struct SSPageTitle: View {
    let kicker: String?
    let title: String
    var titleSize: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let kicker {
                KickerText(kicker)
                    .lineLimit(1)
                    .transition(.opacity)
            }
            Text(title)
                .font(SS.Typo.display(titleSize))
                .foregroundStyle(SS.Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, SSBrowse.sideMargin)
        .padding(.bottom, 6)
        .animation(SS.Motion.fade, value: kicker)
    }
}

/// Quiet text tabs: active = primary ink with a short underline, inactive = tertiary ink.
struct SSTabStrip: View {
    let titles: [String]
    @Binding var selectedTab: Int

    var body: some View {
        HStack(spacing: 24) {
            ForEach(titles.indices, id: \.self) { index in
                let isSelected = index == selectedTab
                Button {
                    withAnimation(SS.Motion.springOrFade) {
                        selectedTab = index
                    }
                } label: {
                    VStack(spacing: 7) {
                        Text(titles[index])
                            .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? SS.Palette.ink : SS.Palette.ink3)
                        Capsule()
                            .fill(isSelected ? SS.Palette.ink : Color.clear)
                            .frame(height: 2)
                    }
                    .fixedSize()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SSBrowse.sideMargin)
        .frame(maxHeight: .infinity, alignment: .center)
    }
}
