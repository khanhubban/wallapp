//
//  HomeOnboardingViewController.swift
//  WallApp
//

import WallApp
import UIKit
import SwiftUI
import Kingfisher

class HomeOnboardingViewController: UIViewController {
    var theme: Theme {
        didSet {
            updateTheme()
        }
    }
    var render: RenderIos
    private var viewState: HomeOnboardingViewState? {
        didSet {
            updateViewState()
        }
    }
    
    var toolbarOffsetController = ScrollOffsetController()
    var navBarOffsetController: ScrollOffsetController
    
    private var feedGridViewController: FeedGridViewController?
    private var loadingViewController: LoadingViewController?
    /// "Pick what you love" grid (catalog v2); the feed grid above is the old artist picker.
    private var categoryPickerController: UIHostingController<SSCategoryPickerView>?
    private let categoryPickerModel = SSCategoryPickerModel()
    
    private var viewStateObserveTask: Task<Void, Never>?
    private var themeObserverTask: Task<Void, Never>?
    
    init(theme: Theme, render: RenderIos, navBarOffsetController: ScrollOffsetController) {
        self.theme = theme
        self.render = render
        self.navBarOffsetController = navBarOffsetController
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        updateBackground()
        observeStates()
    }
    
    private func updateBackground() {
        view.backgroundColor = UIColor.ss.bg
    }
    
    private func observeStates() {
        viewStateObserveTask?.cancel()
        viewStateObserveTask = Task {
            guard let vm = InteropModulesIos.shared.appViewModelFactory.createViewModelFor(
                argument: ScreenArgument.HomeOnboardingScreenArgument()
            ) as? HomeOnboardingViewModel else { return }
            for await viewState in vm.viewState {
                Log.d("[ExploreViewUIKit] Received view state")
                self.viewState = viewState
            }
        }
        themeObserverTask?.cancel()
        themeObserverTask = Task {
            for await theme in interopModules.themeManager.theme {
                self.theme = theme
            }
        }
    }
    
    private func updateTheme() {
        updateBackground()
        feedGridViewController?.update(theme: theme)
    }
    
    private func updateViewState() {
        switch onEnum(of: viewState) {
        case .success(let data):
            removeCategoryPicker()
            displayFeedGrid(data: data)
        case .categories(let data):
            displayCategoryPicker(data: data)
        default:
            removeCategoryPicker()
            displayLoadingView()
        }
    }
    
    private func displayFeedGrid(data: HomeOnboardingViewState.Success) {
        // Remove loading view if present
        if let loadingVC = loadingViewController {
            // Prepare for removal with animation
            UIView.animate(withDuration: 0.3, animations: {
                loadingVC.view.alpha = 0
            }) { _ in
                loadingVC.willMove(toParent: nil)
                loadingVC.view.removeFromSuperview()
                loadingVC.removeFromParent()
                self.loadingViewController = nil
            }
        }
        
        if feedGridViewController == nil {
            let feedVC = FeedGridViewController(
                render: render,
                theme: theme,
                feedViewState: data.feedViewState,
                pagingViewEventSink: nil,
                scrollOffsetControllers: [toolbarOffsetController, navBarOffsetController]
            )
            addChild(feedVC)
            feedVC.view.alpha = 0 // Start transparent for fade in
            view.addSubview(feedVC.view)
            feedVC.didMove(toParent: self)
            feedVC.view.frame = self.view.bounds
            
            // Animate fade in
            UIView.animate(withDuration: 0.3) {
                feedVC.view.alpha = 1
            }
            
            feedGridViewController = feedVC
        } else {
            // If already present, just update the state
            feedGridViewController!.update(viewState: data.feedViewState)
        }
    }
    
    private func displayCategoryPicker(data: HomeOnboardingViewState.Categories) {
        categoryPickerModel.state = data
        removeFeedViews()
        guard categoryPickerController == nil else { return }

        let tabBarClearance = NavigationTabBarView.barHeight + IndexNavigationTabBarView.bottomMargin(render: render)
        let picker = UIHostingController(rootView: SSCategoryPickerView(
            model: categoryPickerModel,
            topInset: render.windowFrame.statusBarHeight.toCGFloat(),
            bottomInset: tabBarClearance
        ))
        picker.view.backgroundColor = UIColor.ss.bg
        addChild(picker)
        picker.view.alpha = 0
        view.addSubview(picker.view)
        picker.view.frame = view.bounds
        picker.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        picker.didMove(toParent: self)
        UIView.animate(withDuration: SS.Motion.fadeDuration) { picker.view.alpha = 1 }
        categoryPickerController = picker
    }

    private func removeCategoryPicker() {
        guard let picker = categoryPickerController else { return }
        categoryPickerController = nil
        picker.willMove(toParent: nil)
        picker.view.removeFromSuperview()
        picker.removeFromParent()
    }

    /// Drops the artist grid and the spinner (the category picker replaces both).
    private func removeFeedViews() {
        for child in [feedGridViewController as UIViewController?, loadingViewController] {
            guard let child else { continue }
            child.willMove(toParent: nil)
            child.view.removeFromSuperview()
            child.removeFromParent()
        }
        feedGridViewController = nil
        loadingViewController = nil
    }

    private func displayLoadingView() {
        // Remove feed grid view if present
        if let feedVC = feedGridViewController {
            // Prepare for removal with animation
            UIView.animate(withDuration: 0.3, animations: {
                feedVC.view.alpha = 0
            }) { _ in
                feedVC.willMove(toParent: nil)
                feedVC.view.removeFromSuperview()
                feedVC.removeFromParent()
                self.feedGridViewController = nil
            }
        }
        
        // Check if loadingViewController is already added
        if loadingViewController == nil {
            let loadingVC = LoadingViewController(theme: theme, render: render)
            addChild(loadingVC)
            loadingVC.view.alpha = 0 // Start transparent for fade in
            view.addSubview(loadingVC.view)
            loadingVC.didMove(toParent: self)
            loadingVC.view.frame = self.view.bounds
            
            // Animate fade in
            UIView.animate(withDuration: 0.3) {
                loadingVC.view.alpha = 1
            }
            
            loadingViewController = loadingVC
        }
    }
    
    deinit {
        viewStateObserveTask?.cancel()
        themeObserverTask?.cancel()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        Log.d("[Lifecycle] viewDidAppear(), screen: HomeOnboardingViewController")
        Router.shared.screenAppeared(ScreenArgument.HomeOnboardingScreenArgument())
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateUIUserInterfaceStyle(traitCollection.userInterfaceStyle, "traitCollectionDidChange()")
    }
}


// MARK: - "Pick what you love" (catalog v2 categories)

final class SSCategoryPickerModel: ObservableObject {
    @Published var state: HomeOnboardingViewState.Categories?
}

/// Onboarding grid of the catalog's categories: cover photo + serif label, tap to pick
/// (at least two), then Continue. Dark, serif title, pill button, like the rest of the redesign.
struct SSCategoryPickerView: View {
    @ObservedObject var model: SSCategoryPickerModel
    let topInset: CGFloat
    let bottomInset: CGFloat

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            SS.Palette.bg.ignoresSafeArea()

            if let state = model.state {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        header(state)
                            .padding(.top, topInset + 28)
                            .padding(.bottom, 22)

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(state.tiles, id: \.id) { tile in
                                SSCategoryTile(tile: tile)
                            }
                        }
                        .padding(.horizontal, 16)
                        .onAppear { SSCoverTiming.pickerShown(tileCount: state.tiles.count) }
                    }
                    // Room for the Continue button and the tab bar under the last row.
                    .padding(.bottom, bottomInset + 110)
                }

                continueBar(state)
            }
        }
        // Tiles scroll under the status bar: keep the clock readable.
        .overlay(alignment: .top) {
            SS.Palette.bg.opacity(0.94)
                .frame(height: topInset)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }

    private func header(_ state: HomeOnboardingViewState.Categories) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(state.title)
                .font(SS.Typo.display(34))
                .foregroundStyle(SS.Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Text(state.summary)
                .font(SS.Typo.body(15))
                .foregroundStyle(SS.Palette.ink2)
                .animation(SS.Motion.fade, value: state.summary)
        }
        .padding(.horizontal, SSBrowse.sideMargin)
    }

    private func continueBar(_ state: HomeOnboardingViewState.Categories) -> some View {
        Button {
            state.onContinue.invoke()
        } label: {
            Text(state.continueLabel)
        }
        .buttonStyle(PillButtonStyle(kind: state.canContinue ? .primary : .glass, fullWidth: true))
        .disabled(!state.canContinue)
        .opacity(state.canContinue ? 1 : 0.6)
        .animation(SS.Motion.fade, value: state.canContinue)
        .padding(.horizontal, SSBrowse.sideMargin)
        .padding(.top, 28)
        .padding(.bottom, bottomInset + 14)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [SS.Palette.bg.opacity(0), SS.Palette.bg.opacity(0.92), SS.Palette.bg],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }
}

private struct SSCategoryTile: View {
    let tile: CategoryTileViewState

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous)
        Button {
            tile.onToggle.invoke()
        } label: {
            Color.clear
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay(cover)
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        colors: [.black.opacity(0), .black.opacity(0.65)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 90)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(tile.label)
                        .font(SS.Typo.display(21))
                        .foregroundStyle(SS.Palette.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                }
                .overlay(alignment: .topTrailing) {
                    checkmark.padding(10)
                }
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(
                        tile.isPicked ? SS.Palette.white : SS.Palette.hairline,
                        lineWidth: tile.isPicked ? 2 : 1
                    )
                )
                .scaleEffect(tile.isPicked && !SS.Motion.reduceMotion ? 0.97 : 1)
                .animation(SS.Motion.springOrFade, value: tile.isPicked)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tile.label)
        .accessibilityAddTraits(tile.isPicked ? [.isSelected] : [])
    }

    /// Same URL, size and cache key as the early prefetch ([SSCategoryCovers]), so a prefetched
    /// cover comes straight from memory; one that is still downloading fades in over a soft pulse.
    @ViewBuilder
    private var cover: some View {
        if let url = SSCategoryCovers.url(for: tile) {
            KFImage(url)
                .setProcessor(SSCategoryCovers.processor)
                .scaleFactor(UIScreen.main.scale)
                .cacheOriginalImage()
                .backgroundDecode()
                .placeholder { SSCoverPlaceholder() }
                .fade(duration: SS.Motion.reduceMotion ? 0 : 0.35)
                .onSuccess { result in SSCoverTiming.coverShown(id: tile.id, cacheType: result.cacheType) }
                .resizable()
                .scaledToFill()
        } else {
            SSCoverPlaceholder()
        }
    }

    private var checkmark: some View {
        ZStack {
            if tile.isPicked {
                Circle().fill(SS.Palette.pill)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(SS.Palette.pillInk)
            } else {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(SS.Palette.glass))
                    .overlay(Circle().strokeBorder(SS.Palette.white.opacity(0.6), lineWidth: 1.5))
                    .environment(\.colorScheme, .dark)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

/// Empty-tile look while a cover downloads: the card colour with a slow, soft pulse
/// (still under Reduce Motion).
private struct SSCoverPlaceholder: View {
    @State private var lit = false

    var body: some View {
        SS.Palette.sheet
            .overlay(SS.Palette.raised.opacity(lit ? 0.9 : 0))
            .onAppear {
                guard !SS.Motion.reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { lit = true }
            }
    }
}

/// Cover photos for "Pick what you love". The grid and the early prefetch share one URL, one
/// downsampled size and so one cache key: covers prefetched while the user is on the welcome and
/// consent screens are memory-cache hits when the grid opens.
enum SSCategoryCovers {
    /// Tile size in points on the largest iPhone (2 columns, 3:4); smaller phones scale down.
    /// Covers are 1440 x 1920, so decoding at tile size saves memory and decode time.
    private static let tilePointSize = CGSize(width: 210, height: 280)

    static let processor: ImageProcessor = DownsamplingImageProcessor(size: tilePointSize)

    private static var options: KingfisherOptionsInfo {
        [.processor(processor), .scaleFactor(UIScreen.main.scale), .cacheOriginalImage, .backgroundDecode]
    }

    /// Cover URL whether or not the image carries a blur-hash placeholder (`toUrl()` only reads
    /// the placeholder form; category covers usually have none). The catalog has one rendition
    /// per cover (preview.webp); there is no smaller one to ask for.
    static func url(for tile: CategoryTileViewState) -> URL? {
        guard let state = tile.coverImage else { return nil }
        if let url = state.toUrl() { return url }
        guard let resource = state.image as? ImageUIImageResource,
              let raw = (resource.resource as? ResourceUrlImage)?.url else { return nil }
        return URL(string: CustomImageView.process(imageUrl: raw, width: state.viewSpec.width, height: state.viewSpec.height))
    }

    private static var started = false
    private static var prefetcher: ImagePrefetcher?

    /// Call on the first-run welcome screen. Waits for the catalog's categories (the onboarding
    /// view model publishes them as soon as the catalog has loaded), then downloads every cover in
    /// the background. Runs once per launch; does nothing for catalogs without categories.
    static func prefetchEarly() {
        guard !started else { return }
        started = true
        Task { @MainActor in
            guard let vm = InteropModulesIos.shared.appViewModelFactory.createViewModelFor(
                argument: ScreenArgument.HomeOnboardingScreenArgument()
            ) as? HomeOnboardingViewModel else { return }
            for await state in vm.viewState {
                guard case .categories(let categories) = onEnum(of: state) else { continue }
                // The categories can arrive before the media map: wait until every cover has a URL.
                let urls = categories.tiles.compactMap { url(for: $0) }
                guard !urls.isEmpty, urls.count == categories.tiles.count else { continue }
                prefetch(urls: urls)
                break
            }
        }
    }

    private static func prefetch(urls: [URL]) {
        NSLog("[CoverTiming] prefetch started, %d covers", urls.count)
        let started = Date()
        let prefetcher = ImagePrefetcher(urls: urls, options: options) { skipped, failed, completed in
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            NSLog("[CoverTiming] prefetch done after %d ms: %d downloaded, %d cached, %d failed",
                  ms, completed.count, skipped.count, failed.count)
        }
        prefetcher.maxConcurrentDownloads = urls.count
        self.prefetcher = prefetcher
        prefetcher.start()
    }
}

/// Measures how long "Pick what you love" takes to show its cover photos: logs (NSLog, tag
/// `[CoverTiming]`) each cover's time since the grid appeared and whether it came from the
/// network, memory or disk. Read with `log show --predicate 'eventMessage CONTAINS "CoverTiming"'`.
enum SSCoverTiming {
    private static var start: Date?
    private static var expected = 0
    private static var shown = Set<String>()

    static func pickerShown(tileCount: Int) {
        guard start == nil else { return }
        start = Date()
        expected = tileCount
        NSLog("[CoverTiming] picker shown, %d tiles", tileCount)
    }

    static func coverShown(id: String, cacheType: CacheType) {
        guard let start, !shown.contains(id) else { return }
        shown.insert(id)
        let ms = Int(Date().timeIntervalSince(start) * 1000)
        let source: String
        switch cacheType {
        case .none: source = "network"
        case .memory: source = "memory"
        case .disk: source = "disk"
        }
        NSLog("[CoverTiming] cover %d/%d %@ after %d ms (%@)", shown.count, expected, id, ms, source)
    }
}
