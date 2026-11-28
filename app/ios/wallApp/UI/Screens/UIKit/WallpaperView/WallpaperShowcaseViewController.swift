//
//  WallpaperViewController.swift
//  WallApp
//
//  Full-screen photo pager of the wallpaper viewer. The SwiftUI chrome (✕, ♡, title, Save,
//  Preview) is drawn on top by `WallpaperShowcaseSuccessView`.
//

import Foundation
import WallApp
import UIKit

class WallpaperShowcaseViewController: UIViewController {

    var theme: Theme
    var render: RenderIos
    var viewState: WallpaperShowcaseViewState.Success {
        didSet {
            updateViewState()
        }
    }
    /// Tap on the photo (the viewer toggles its chrome).
    var onPhotoTap: (() -> Void)?

    lazy var photoCollectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        let collectionView = UICollectionView(frame: CGRect.zero, collectionViewLayout: layout)
        collectionView.isPagingEnabled = true
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.backgroundColor = UIColor.ss.bg
        return collectionView
    }()

    /// Pages are identified by id strings: hashing the Kotlin page objects themselves walked each
    /// page's whole object graph, ~45 ms per update for a 3,004-photo collection, several updates
    /// per swipe.
    var dataSource: UICollectionViewDiffableDataSource<Int, String>!
    private var pageIds: [String] = []

    private var currentIndex: Int = 0
    private var registeredHeroId: String?

    init(viewState: WallpaperShowcaseViewState.Success, theme: Theme, render: RenderIos) {
        self.viewState = viewState
        self.theme = theme
        self.render = render
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Wallpaper id for a pager item ("<id>-wp" view id → "<id>"); matches the grid's hero ids.
    static func wallpaperId(of item: WallpaperPreviewViewState) -> String {
        // Same id the grid tiles register with (FeedContentView uses favoriteViewState.id).
        item.favorite.id
    }

    override func viewDidLoad() {
        Log.d("[WallpaperShowcaseViewModel] [Lifecycle] viewDidLoad()")
        super.viewDidLoad()
        self.navigationItem.hidesBackButton = true
        view.backgroundColor = UIColor.ss.bg

        photoCollectionView.register(WallpaperPhotoViewCell.self, forCellWithReuseIdentifier: "WallpaperPhotoViewCell")
        photoCollectionView.delegate = self
        configureDataSource()

        view.addSubview(photoCollectionView)
        photoCollectionView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            photoCollectionView.topAnchor.constraint(equalTo: view.topAnchor),
            photoCollectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            photoCollectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            photoCollectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(photoTapped))
        photoCollectionView.addGestureRecognizer(tap)

        updateViewState()
    }

    @objc private func photoTapped() {
        onPhotoTap?()
    }

    // Handling ViewState Changes
    private func updateViewState() {
        guard isViewLoaded else { return }
        let data = viewState
        let kotlinIndex = (data.currentPreviewIndex as? Int) ?? 0
        applySnapShot(images: data.wallpaperPreviews, initialPreviewIndex: kotlinIndex)
        followKotlinIndex(kotlinIndex)
        registerHeroDestination()
    }

    /// The page Kotlin last asked for; nil until the first view state.
    private var lastKotlinIndex: Int?

    /// Scrolls to Kotlin's page when it moves on its own (not because the user swiped), e.g. when the
    /// first view state named another page than the opened photo. Without this the pager stayed on
    /// that first page while the counter and title showed the tapped photo.
    private func followKotlinIndex(_ index: Int) {
        defer { lastKotlinIndex = index }
        guard let last = lastKotlinIndex, index != last, index != currentIndex,
              index >= 0, index < viewState.wallpaperPreviews.count,
              !photoCollectionView.isTracking, !photoCollectionView.isDecelerating else { return }
        currentIndex = index
        pendingScrollToIndex = index
        view.setNeedsLayout()
    }

    func configureDataSource() {
        dataSource = UICollectionViewDiffableDataSource<Int, String>(collectionView: photoCollectionView) { [unowned self] (collectionView, indexPath, _) -> UICollectionViewCell? in
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "WallpaperPhotoViewCell", for: indexPath) as? WallpaperPhotoViewCell
            let previews = self.viewState.wallpaperPreviews
            if indexPath.item < previews.count {
                cell?.configureCell(render: self.render, theme: self.theme, imageViewState: previews[indexPath.item].imageViewState, size: self.pageSize)
            }
            return cell
        }
    }

    /// One id per page (the photo's view id; made unique if a photo appears twice).
    static func pageIds(of previews: [WallpaperPreviewViewState]) -> [String] {
        var seen = Set<String>()
        return previews.enumerated().map { index, preview in
            let id = preview.viewId.id
            return seen.insert(id).inserted ? id : "\(id)#\(index)"
        }
    }

    /// Redraws the pages on screen whose photo changed; off-screen pages pick up the latest state
    /// when they are dequeued.
    private func refreshVisiblePages(_ previews: [WallpaperPreviewViewState]) {
        for indexPath in photoCollectionView.indexPathsForVisibleItems where indexPath.item < previews.count {
            guard let cell = photoCollectionView.cellForItem(at: indexPath) as? WallpaperPhotoViewCell else { continue }
            let imageViewState = previews[indexPath.item].imageViewState
            if let current = cell.imageViewState, current === imageViewState || current == imageViewState { continue }
            cell.configureCell(render: render, theme: theme, imageViewState: imageViewState, size: pageSize)
        }
    }

    private var pageSize: CGSize {
        let size = photoCollectionView.bounds.size
        if size.width > 0 && size.height > 0 { return size }
        return view.window?.bounds.size ?? UIScreen.main.bounds.size
    }

    private var isFirstApplySnapShot = true
    private var pendingScrollToIndex: Int? = nil
    func applySnapShot(images: [WallpaperPreviewViewState], initialPreviewIndex: Int = 0) {
        let ids = Self.pageIds(of: images)
        if ids != pageIds {
            pageIds = ids
            var snapshot = NSDiffableDataSourceSnapshot<Int, String>()
            snapshot.appendSections([0])
            snapshot.appendItems(ids, toSection: 0)
            dataSource.apply(snapshot, animatingDifferences: false)
        }
        refreshVisiblePages(images)
        if isFirstApplySnapShot {
            isFirstApplySnapShot = false
            currentIndex = initialPreviewIndex
            if initialPreviewIndex != 0 {
                pendingScrollToIndex = initialPreviewIndex
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let layout = photoCollectionView.collectionViewLayout as? UICollectionViewFlowLayout,
           layout.itemSize != photoCollectionView.bounds.size, photoCollectionView.bounds.size.width > 0 {
            layout.invalidateLayout()
        }
        if let index = pendingScrollToIndex, photoCollectionView.bounds.width > 0,
           index < photoCollectionView.numberOfItems(inSection: 0) {
            photoCollectionView.layoutIfNeeded()
            photoCollectionView.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: false)
            pendingScrollToIndex = nil
        }
        registerHeroDestination()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.isNavigationBarHidden = true
        self.navigationItem.hidesBackButton = true
        Log.d("[WallpaperShowcaseViewController] [Lifecycle] viewWillAppear()")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        registerHeroDestination()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateUIUserInterfaceStyle(traitCollection.userInterfaceStyle, "traitCollectionDidChange()")
    }

    // MARK: Hero

    /// Registers the visible page's photo as the hero destination (re-run on every page change).
    private func registerHeroDestination() {
        guard isViewLoaded, currentIndex < viewState.wallpaperPreviews.count else { return }
        let item = viewState.wallpaperPreviews[currentIndex]
        let id = Self.wallpaperId(of: item)
        guard let cell = photoCollectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? WallpaperPhotoViewCell,
              let imageView = cell.photoImageView else { return }
        if let previous = registeredHeroId, previous != id {
            HeroRegistry.shared.unregisterDestination(id: previous)
        }
        HeroRegistry.shared.registerDestination(id: id, view: imageView)
        registeredHeroId = id
    }
}

extension WallpaperShowcaseViewController: UICollectionViewDelegateFlowLayout, UIScrollViewDelegate {

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        return pageSize
    }

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        if indexPath.item == currentIndex {
            DispatchQueue.main.async { [weak self] in self?.registerHeroDestination() }
        }
    }

    /// Reports the page once a swipe has settled. (Reporting it mid-drag from scrollViewDidScroll made
    /// Kotlin rebuild the whole viewer while the finger was still moving.)
    func scrollViewDidEndScrolling(_ scrollView: UIScrollView) {
        let width = photoCollectionView.bounds.width
        // Ignore offsets until the initial page has been scrolled to.
        guard width > 0, pendingScrollToIndex == nil else { return }
        let index = Int((photoCollectionView.contentOffset.x / width).rounded())
        guard index >= 0, index < viewState.wallpaperPreviews.count, index != currentIndex else { return }
        currentIndex = index
        viewState.onPageChangedWallpaperPreview(KotlinInt(int: Int32(index)))
        registerHeroDestination()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        self.scrollViewDidEndScrolling(scrollView)
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            self.scrollViewDidEndScrolling(scrollView)
        }
    }
}
