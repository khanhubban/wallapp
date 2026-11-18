//
//  FeedCollectionView.swift
//  WallApp
//

import WallApp
import Kingfisher
import UIKit

class FeedCollectionView: UICollectionViewController {
    var render: RenderIos!
    var theme: Theme! {
        didSet {
            updateThemeChanges()
        }
    }
    var feedViews: [CommonView] = []
    var prevFeedViews: [CommonView] = []
    var pagingViewEventSink: ((PagingViewEvent) -> Void)?
    var feedScrollPositionUpdate: ((FeedScrollPosition) -> Void)?
    var dataSource: UICollectionViewDiffableDataSource<Section, CommonView>!
    var scrollOffsetControllers: [ScrollOffsetController]!
    var viewsVisibleListener: ViewsVisibleListener?
    var highlightCarouselViewState: HighlightCarouselViewState?
    
    private var sectionHeaderRegistered = false
    
    private var previousScrollToTopCounter = 0
    
    
    private var paddingHeaderViewState: PaddingHeaderViewState?
    
    init(
        collectionViewLayout layout: UICollectionViewLayout,
        feedViews: [CommonView],
        render: RenderIos,
        theme: Theme,
        pagingViewEventSink: ((PagingViewEvent) -> Void)? = nil,
        feedScrollPositionUpdate: ((FeedScrollPosition) -> Void)? = nil,
        scrollOffsetControllers: [ScrollOffsetController] = [],
        viewsVisibleListener: ViewsVisibleListener? = nil,
        highlightCarouselViewState: HighlightCarouselViewState? = nil,
        paddingHeaderViewState: PaddingHeaderViewState? = nil,
        reservesExploreHeader: Bool = false
    ) {
        super.init(collectionViewLayout: layout)
        self.reservesExploreHeader = reservesExploreHeader
        self.feedViews = feedViews
        self.render = render
        self.theme = theme
        self.pagingViewEventSink = pagingViewEventSink
        self.feedScrollPositionUpdate = feedScrollPositionUpdate
        self.scrollOffsetControllers = scrollOffsetControllers
        self.viewsVisibleListener = viewsVisibleListener
        self.highlightCarouselViewState = highlightCarouselViewState
        self.paddingHeaderViewState = paddingHeaderViewState
        if let layout = collectionViewLayout as? StaggeredGridLayout {
            layout.theme = theme
        }
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    enum Section {
        case main
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        if let layout = collectionViewLayout as? StaggeredGridLayout {
            layout.delegate = self
            if highlightCarouselViewState != nil || reservesExploreHeader {
                // Explore reserves its header from the first frame, even before the "This week"
                // picks load, so the grid never jumps down when they arrive.
                layout.headerHeight = exploreHeaderHeight(highlightCarouselViewState)
                layout.headerType = .highlights
            } else if let paddingHeaderViewState {
                layout.headerHeight = paddingHeaderViewState.height
                layout.headerType = .padding
            }
        }
        
        // Register cell class
        collectionView?.register(FeedPreviewPreviewCell.self, forCellWithReuseIdentifier: "FeedPreviewPreviewCell")
        collectionView?.register(WallpaperFeedPreviewCell.self, forCellWithReuseIdentifier: "WallpaperFeedPreviewCell")
        collectionView?.register(CollectionPreviewCell.self, forCellWithReuseIdentifier: "CollectionPreviewCell")
        collectionView?.register(CollectionWallpaperFeedPreviewCell.self, forCellWithReuseIdentifier: "CollectionWallpaperFeedPreviewCell")
        collectionView?.register(SpacerViewCell.self, forCellWithReuseIdentifier: "SpacerViewCell")
        collectionView?.register(CarouselViewCell.self, forCellWithReuseIdentifier: "CarouselViewCell")
        collectionView?.register(PresetAdViewCell.self, forCellWithReuseIdentifier: "PresetAdViewCell")
        collectionView?.register(ArtistPreviewCell.self, forCellWithReuseIdentifier: "ArtistPreviewCell")
        collectionView?.register(ProfileCuratorCell.self, forCellWithReuseIdentifier: "ProfileCuratorCell")
        collectionView?.register(EmptyFavoritesCell.self, forCellWithReuseIdentifier: EmptyFavoritesCell.identifier)
        
        if let paddingHeaderViewState {
            collectionView?.register(PaddingHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: PaddingHeaderView.identifier)
        } else {
            collectionView?.register(ExploreHighlightsHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: ExploreHighlightsHeaderView.identifier)
        }
        
        if let layout = collectionViewLayout as? StaggeredGridLayout {
            layout.register(BackgroundDecorationView.self, forDecorationViewOfKind: BackgroundDecorationView.identifier)
        }
        
        collectionView?.backgroundColor = .clear
        collectionView?.delegate = self
        
        collectionView?.showsHorizontalScrollIndicator = false
        collectionView?.showsVerticalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        
        configureDataSource()
    }
    
    func updateContentEdgeInset(top: CGFloat = 0, bottom: CGFloat = 0) {
        collectionView.contentInset = UIEdgeInsets(top: top, left: 0, bottom: bottom, right: 0)
    }
    
    var previousBounds = CGRect.zero

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        // The safe-area inset is often 0 on the first pass, so re-measure Explore's header once
        // the view is in a window.
        if let layout = collectionViewLayout as? StaggeredGridLayout,
           layout.headerType == .highlights, collectionView.bounds.width > 0 {
            let height = exploreHeaderHeight(highlightCarouselViewState)
            if layout.headerHeight != height {
                layout.headerHeight = height
                layout.clearCache()
                collectionView.collectionViewLayout.invalidateLayout()
            }
        }
        if collectionView.bounds != previousBounds && collectionView.bounds.width > 0 && collectionView.bounds.height > 0 {
            collectionView.collectionViewLayout.invalidateLayout()
            previousBounds = collectionView.bounds
        }
        
        updateFeedScrollPosition(collectionView)
    }
    
    override func collectionView(_ collectionView: UICollectionView,
                        willDisplay cell: UICollectionViewCell,
                        forItemAt indexPath: IndexPath) {
        guard let pagingViewEventSink = pagingViewEventSink else { return }
        if indexPath.row == feedViews.count - 10 {
            pagingViewEventSink(PagingViewEvent.LoadMore())
        }
    }
    
    func configureDataSource() {
        dataSource = UICollectionViewDiffableDataSource<Section, CommonView>(collectionView: collectionView) { (collectionView, indexPath, view) -> UICollectionViewCell? in
            
            let model = view
            let viewState = model.viewState
            let viewSpec = model.viewSpec
            
            if let viewState = viewState as? WallpaperPreviewViewState, viewState.isSingle == true {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "WallpaperFeedPreviewCell", for: indexPath) as? WallpaperFeedPreviewCell
                cell?.configureCell(wallpaperPreview: viewState, theme: self.theme, render: self.render)
                return cell
            }
            
            if let viewState = viewState as? WallpaperPreviewViewState, viewState.isSingle == false {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "CollectionWallpaperFeedPreviewCell", for: indexPath) as? CollectionWallpaperFeedPreviewCell
                cell?.configureCell(wallpaperPreview: viewState, viewSpec: viewSpec! as! FeedContentPreviewViewSpec, theme: self.theme, render: self.render)
                return cell
            }

            if let state = viewState as? CollectionPreviewViewState, let viewSpec = viewSpec as? CollectionPreviewViewSpec {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "CollectionPreviewCell", for: indexPath) as? CollectionPreviewCell
                cell?.configureCell(collectionPreview: state, viewSpec: viewSpec, theme: self.theme, render: self.render)
                return cell
            }
            
            if let spacerViewState = viewState as? SpacerViewState {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "SpacerViewCell", for: indexPath) as? SpacerViewCell
                cell?.configureCell(viewState: spacerViewState)
                return cell
            }
            
            if let state = viewState as? CarouselViewState, let viewSpec = viewSpec as? CarouselViewSpec {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "CarouselViewCell", for: indexPath) as? CarouselViewCell
                cell?.configureCell(render: self.render, theme: self.theme, viewState: state, viewSpec: viewSpec)
                return cell
            }
            
            if let state = viewState as? FeedAdViewState {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "PresetAdViewCell", for: indexPath) as? PresetAdViewCell
                cell?.configureCell(render: self.render, theme: self.theme, adViewState: state.fallbackAdViewState)
                return cell
            }
            
            if let state = viewState as? AdViewState {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "PresetAdViewCell", for: indexPath) as? PresetAdViewCell
                cell?.configureCell(render: self.render, theme: self.theme, adViewState: state)
                return cell
            }
            
            if let viewState = viewState as? ArtistPreviewViewState, let viewSpec = viewSpec as? ArtistPreviewViewSpecOnboarding {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ArtistPreviewCell", for: indexPath) as? ArtistPreviewCell
                let prevViewState = self.prevFeedViews.filter { $0.viewState is ArtistPreviewViewState }.first { ($0.viewState as! ArtistPreviewViewState).name.string == viewState.name.string }?.viewState as? ArtistPreviewViewState
                let updateFollowIndicator = viewState.followIndicator?.visible != prevViewState?.followIndicator?.visible
                cell?.configureCell(render: self.render, theme: self.theme, viewState: viewState, viewSpec: viewSpec, updateFollowIndicator: updateFollowIndicator)
                return cell
            }
            
            if let state = viewState as? NoDataViewState, EmptyFavoritesCell.isFavoritesEmptyState(state) {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmptyFavoritesCell.identifier, for: indexPath) as? EmptyFavoritesCell
                cell?.configure()
                return cell
            }

            if let viewState = viewState as? ProfileCuratorViewState {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ProfileCuratorCell", for: indexPath) as? ProfileCuratorCell
                cell?.configureCell(render: self.render, theme: self.theme, viewState: viewState)
                return cell
            }

            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "FeedPreviewPreviewCell", for: indexPath) as? FeedPreviewPreviewCell
            cell?.render = self.render
            cell?.theme = self.theme
            cell?.view = view
            return cell
        }
        
        if let paddingHeaderViewState {
            dataSource.supplementaryViewProvider = { collectionView, kind, indexPath in
                let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: PaddingHeaderView.identifier, for: indexPath) as? PaddingHeaderView
                header?.configureCell(theme: self.theme)
                return header
            }
        } else {
            dataSource.supplementaryViewProvider = { collectionView, kind, indexPath in
                let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: ExploreHighlightsHeaderView.identifier, for: indexPath) as? ExploreHighlightsHeaderView
                header?.configureCell(render: self.render, theme: self.theme, highlightCarouselViewState: self.highlightCarouselViewState)
                header?.onSearch = { [weak self] in self?.exploreSearchAction?() }
                return header
            }
        }
        
        var snapshot = NSDiffableDataSourceSnapshot<Section, CommonView>()
        snapshot.appendSections([.main])
        snapshot.appendItems(feedViews, toSection: .main)
        dataSource.apply(snapshot, animatingDifferences: false)
    }
    
    func updateFeedViewList(with feedViews: [CommonView], and highlightCarouselViewState: HighlightCarouselViewState? = nil) {
        self.prevFeedViews = self.feedViews
        self.feedViews = feedViews
        self.highlightCarouselViewState = highlightCarouselViewState
        
        (collectionViewLayout as? StaggeredGridLayout)?.clearCache()
        
        if highlightCarouselViewState != nil || reservesExploreHeader, let layout = collectionViewLayout as? StaggeredGridLayout {
            getHeaderView()?.configureCell(render: render, theme: theme, highlightCarouselViewState: highlightCarouselViewState)
            layout.headerHeight = exploreHeaderHeight(highlightCarouselViewState)
            layout.headerType = .highlights
        }
        
        // Create a new snapshot
        var snapshot = NSDiffableDataSourceSnapshot<Section, CommonView>()
        snapshot.appendSections([.main])
        snapshot.appendItems(self.feedViews, toSection: .main)
        
        // Apply the snapshot to the data source to update the UI
        dataSource.apply(snapshot, animatingDifferences: false)
    }
    
    private func updateThemeChanges() {
        guard let layout = collectionViewLayout as? StaggeredGridLayout else { return }
        layout.theme = theme
        
        var snapshot = dataSource.snapshot()
        snapshot.reloadItems(feedViews.filter { $0.viewState is NoDataViewState || $0.viewState is MenuItemViewState })
        dataSource.apply(snapshot, animatingDifferences: false)
    }
    
    /// Mark: - Scroll events
    
    override func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let contentOffsetY = scrollView.contentOffset.y
        for scrollOffsetController in scrollOffsetControllers {
            scrollOffsetController.onScroll(offset: contentOffsetY, upperBound: scrollView.maxContentOffset.y)
        }
        onScrollOffset?(contentOffsetY)
        
        guard let viewsVisibleListener = viewsVisibleListener else { return }
        if (scrollView.panGestureRecognizer.translation(in: scrollView.superview).y > 0) {
            viewsVisibleListener.onScrollDirectionChanged(scrollDirection: .ascending)
        } else {
            viewsVisibleListener.onScrollDirectionChanged(scrollDirection: .descending)
        }
        let visibleStates = collectionView?.indexPathsForVisibleItems.map { indexPath in
            ViewVisibleState(visibleIndex: Int32(indexPath.item), viewId: feedViews[indexPath.item].viewState.viewId)
        }
        if let visibleStates {
            viewsVisibleListener.onVisibleViewsChanged(visibleViews: visibleStates)
        }
        
        scrollView.contentOffset = CGPoint(x: scrollView.contentOffset.x, y: max(scrollView.contentOffset.y, -100))
    }
    
    override func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            performScrollEndActions(scrollView)
        }
    }
    
    override func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        performScrollEndActions(scrollView)
    }
    
    override func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        performScrollEndActions(scrollView)
    }
    
    func scrollToTop() {
        collectionView.setContentOffset(.zero, animated: true)
    }
    
    private func performScrollEndActions(_ scrollView: UIScrollView) {
        updateFeedScrollPosition(scrollView)
        updateScrollOffsetControllersOnDragEnd()
        updateVisibleViewsSettled()
    }
    
    private func updateVisibleViewsSettled() {
        let visibleStates = collectionView?.indexPathsForVisibleItems.map { indexPath in
            ViewVisibleState(visibleIndex: Int32(indexPath.item), viewId: feedViews[indexPath.item].viewState.viewId)
        }
        if let visibleStates {
            viewsVisibleListener?.onVisibleViewsSettled(visibleViews: visibleStates)
        }
    }
    
    private func updateScrollOffsetControllersOnDragEnd() {
        for scrollOffsetController in scrollOffsetControllers {
            scrollOffsetController.onScrollEnd()
        }
    }
    
    private func updateFeedScrollPosition(_ scrollView: UIScrollView) {
        if let feedScrollPositionUpdate {
            let contentOffset = scrollView.contentOffset
            if contentOffset.y <= 0 {
                feedScrollPositionUpdate(.top)
            } else if contentOffset.y > scrollView.contentSize.height - scrollView.bounds.height {
                feedScrollPositionUpdate(.bottom)
            } else {
                feedScrollPositionUpdate(.middle)
            }
        }
    }
    
    func scrollToTopIfNeeded(scrollToTopCounter: Int) {
        if scrollToTopCounter > previousScrollToTopCounter {
            scrollToTop()
            previousScrollToTopCounter = scrollToTopCounter
        }
    }
    
    func updatePaddingHeaderViewState(_ paddingHeaderViewState: PaddingHeaderViewState) {
        self.paddingHeaderViewState = paddingHeaderViewState
        if let layout = collectionViewLayout as? StaggeredGridLayout {
            layout.headerHeight = paddingHeaderViewState.height
        }
    }
    
    /// Explore's search field lives in the header; FeedGridViewController supplies the action.
    var exploreSearchAction: (() -> Void)?
    /// Raw vertical offset on every scroll (Explore fades its status-bar backdrop with it).
    var onScrollOffset: ((CGFloat) -> Void)?

    /// True on Explore: the header (title, search, "This week") exists before the picks load.
    private var reservesExploreHeader = false

    /// [state] nil means the picks are still loading: keep room for the cards so nothing moves.
    private func exploreHeaderHeight(_ state: HighlightCarouselViewState?) -> CGFloat {
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let windowTop = view.window?.safeAreaInsets.top ?? 0
        let top = max(windowTop, render.windowFrame.statusBarHeight.toCGFloat())
        return ExploreHighlightsHeaderView.height(width: width, topInset: top, hasCards: state.map { !$0.carouselViewState.pages.isEmpty } ?? true)
    }

    private func getHeaderView() -> ExploreHighlightsHeaderView? {
        return collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: 0)) as? ExploreHighlightsHeaderView
    }
}

extension FeedCollectionView : StaggerGridLayoutDelegate {
    
    func collectionView(_ collectionView: UICollectionView, sizeForViewAtIndexPath indexPath: IndexPath) -> CGSize {
        let view = feedViews[indexPath.item]
        var height: CGFloat = 0
        var width: CGFloat = 0
        if let viewSpec = view.viewSpec as? CarouselViewSpec {
            height = viewSpec.height.toCGFloat()
        } else if let viewSpec = view.viewSpec as? CollectionPreviewViewSpec {
            height = viewSpec.height.toCGFloat()
            width = viewSpec.width.toCGFloat()
        } else if let viewSpec = view.viewSpec as? FeedContentPreviewViewSpec {
            height = viewSpec.height.toCGFloat()
            width = viewSpec.width.toCGFloat()
        } else if let viewState = view.viewState as? SpacerViewState {
            height = viewState.height?.toCGFloat() ?? 100
            // Explore's leading spacer made room for the old floating search bar. The search field
            // now sits in the header, so the grid starts right under "All wallpapers".
            if indexPath.item == 0, (collectionViewLayout as? StaggeredGridLayout)?.headerType == .highlights {
                height = 0
            }
            width = viewState.width?.toCGFloat() ?? 0
        } else if let viewSpec = view.viewSpec as? AdViewSpec {
            height = viewSpec.height.toCGFloat()
        } else if view.viewState is FeedAdViewState {
            height = FeedAdViewState.nativeAdHeight
        } else if let viewState = view.viewState as? ProfileCuratorViewState {
            let viewSpec = viewState.viewSpec
            width = viewSpec.width.toCGFloat()
            height = viewSpec.height.toCGFloat()
        } else if let viewSpec = view.viewSpec as? ArtistPreviewViewSpecOnboarding {
            height = viewSpec.height.toCGFloat()
            width = viewSpec.width.toCGFloat()
        } else if let state = view.viewState as? NoDataViewState, EmptyFavoritesCell.isFavoritesEmptyState(state) {
            height = EmptyFavoritesCell.height
        } else if view.viewState is NoDataViewState {
            height = 240
        }
        return CGSize(width: width, height: height)
    }
    
    func collectionView(_ collectionView: UICollectionView, spanForViewAtIndexPath indexPath: IndexPath) -> StaggeredGridSpan {
        let view = feedViews[indexPath.item]
        if let viewSpec = view.viewSpec as? FeedViewViewSpec {
            if viewSpec.useMaxItemSpan == true {
                if viewSpec.useZeroFeedPadding == true {
                    return .maxNoPadding
                } else {
                    return .max
                }
            } else {
                return .single
            }
        }
        return .single
    }
    
    override func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        guard let cell = cell as? FeedPreviewPreviewCell else { return }
        cell.hostConfiguration = nil
        cell.view = nil
    }
    
    override func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: ExploreHighlightsHeaderView.identifier, for: indexPath)
        return header
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize {
        return .init(width: view.frame.width, height: 340)
    }
    
}


// MARK: - Empty Favourites

/// Hosts `EmptyFavoritesView` wherever a feed shows the "no favourites" state
/// (For You › Liked, profile favourites). Replaces the old big heart + "No favorites found".
class EmptyFavoritesCell: UICollectionViewCell {
    static let identifier = "EmptyFavoritesCell"
    static let height: CGFloat = 260

    static func isFavoritesEmptyState(_ state: NoDataViewState) -> Bool {
        state.title.string == InteropModulesIos.shared.stringRepository.noFavoritesFoundTitle
    }

    func configure() {
        let isSignedIn = InteropModulesIos.shared.accountManager.signedInUserId.value != nil
        contentConfiguration = UIHostingConfiguration {
            EmptyFavoritesView(showsSyncHint: !isSignedIn) {
                // Sign-in choices (Apple / Google) live on the Account tab.
                InteropModulesIos.shared.appViewModelFactory.createAppViewModel()
                    .indexViewModel.setCurrentTab(indexTab: IndexTab.account)
            }
        }
        .margins(.all, 0)
        backgroundColor = .clear
    }
}
