//
//  WallpaperFeedPreviewCell.swift
//  StillScenes
//
//  Photo tile: rounded 12 pt image, no footer, small glass heart top-right.
//  The title is not drawn (it moves to the viewer) but is kept for VoiceOver.
//

import UIKit
import WallApp
import SwiftUI


class WallpaperFeedPreviewCell: UICollectionViewCell {
    
    //MARK: Variables
    var wallpaperPreview: WallpaperPreviewViewState!
    var theme: Theme!
    var render: RenderIos!
    
    var feedContentView: FeedContentView!
    
    var isInitialized = false
    
    var scrimImage: ImageUI { self.wallpaperPreview.scrimImage }
    
    var favorite: FavoriteViewState { self.wallpaperPreview.favorite }
    
    var title: StyledText? { wallpaperPreview.title }
    
    var imageViewState: ImageViewState { wallpaperPreview.imageViewState }
    
    override func awakeFromNib() {
        super.awakeFromNib()
    }

    //MARK: Configure & Setup Method
    func configureCell(wallpaperPreview: WallpaperPreviewViewState, theme: Theme, render: RenderIos) {
        self.wallpaperPreview = wallpaperPreview
        self.theme = theme
        self.render = render
        
        if !isInitialized {
            feedContentView = FeedContentView(
                title: title,
                imageViewState: imageViewState,
                favoriteViewState: favorite,
                scrimImage: scrimImage,
                viewSpec: wallpaperPreview.viewSpec as! WallpaperPreviewViewSpec.WithFooter,
                theme: theme,
                render: render,
                plusIndicator: wallpaperPreview.plusIndicator
            )
            
            self.feedContentView.translatesAutoresizingMaskIntoConstraints = false
            
            self.addSubview(feedContentView)
            
            NSLayoutConstraint.activate([
                feedContentView.topAnchor.constraint(equalTo: self.topAnchor),
                feedContentView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
                feedContentView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
                feedContentView.leadingAnchor.constraint(equalTo: self.leadingAnchor)
            ])
            
            isInitialized = true
        }
        
        self.setup()
    }
    
    func setup() {
        let onClick = wallpaperPreview.onClick
        
        feedContentView.title = title
        feedContentView.imageViewState = imageViewState
        feedContentView.favoriteViewState = favorite
        feedContentView.scrimImage = scrimImage
        feedContentView.theme = theme
        feedContentView.render = render
        feedContentView.setup()
        
        self.addTapGesture { [weak self] in
            guard let _ = self else { return }
            onClick.invoke()
        }
    }
}


class FeedContentView: UIView {
    var title: StyledText?
    var imageViewState: ImageViewState
    var favoriteViewState: FavoriteViewState
    var scrimImage: ImageUI?
    var viewSpec: WallpaperPreviewViewSpec
    var theme: Theme
    var render: RenderIos
    var imageView: CustomImageView!
    var heartView: TileHeartView!
    var plusIndicator: PlusIndicatorViewState?
    var indicator: UICollectionPlusIndicatorView?

    /// Side of the glass heart circle and its inset from the tile's top-right corner.
    static let heartSize: CGFloat = 32
    static let heartInset: CGFloat = 8

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    init(title: StyledText?, imageViewState: ImageViewState, favoriteViewState: FavoriteViewState, scrimImage: ImageUI?, viewSpec: WallpaperPreviewViewSpec, theme: Theme, render: RenderIos, plusIndicator: PlusIndicatorViewState?) {
        self.title = title
        self.imageViewState = imageViewState
        self.favoriteViewState = favoriteViewState
        self.scrimImage = scrimImage
        self.viewSpec = viewSpec
        self.theme = theme
        self.render = render
        self.plusIndicator = plusIndicator
        super.init(frame: .zero)

        backgroundColor = UIColor.ss.raised
        layer.cornerRadius = SS.Radius.tile
        layer.cornerCurve = .continuous
        layer.masksToBounds = true

        imageView = CustomImageView(theme: theme, imageViewState: imageViewState, imageHashDecoder: render.imageHashDecoder)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = [.image, .button]
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor)
        ])

        heartView = TileHeartView(theme: theme, favoriteViewState: favoriteViewState, size: Self.heartSize)
        heartView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(heartView)
        NSLayoutConstraint.activate([
            heartView.topAnchor.constraint(equalTo: topAnchor, constant: Self.heartInset),
            heartView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.heartInset),
            heartView.widthAnchor.constraint(equalToConstant: Self.heartSize),
            heartView.heightAnchor.constraint(equalToConstant: Self.heartSize)
        ])

        if let plusIndicator = self.plusIndicator {
            let indicator = UICollectionPlusIndicatorView(theme: theme, plusIndicator: plusIndicator, render: render)
            self.indicator = indicator
            indicator.translatesAutoresizingMaskIntoConstraints = false
            indicator.backgroundColor = .clear
            indicator.setContentHuggingPriority(UILayoutPriority(rawValue: 999), for: .horizontal)
            indicator.clipsToBounds = true
            addSubview(indicator)
            NSLayoutConstraint.activate([
                indicator.bottomAnchor.constraint(equalTo: bottomAnchor),
                indicator.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
        }
    }

    //MARK: Setup Method
    func setup() {
        imageView.theme = theme
        imageView.imageViewState = self.imageViewState
        imageView.setup()
        imageView.accessibilityLabel = title?.string

        heartView.update(theme: theme, favoriteViewState: favoriteViewState)

        // Hero source for the grow-into-viewer transition. The id is the wallpaper id
        // string (FavoriteViewState.id == Wallpaper.id.name).
        HeroRegistry.shared.registerSource(id: favoriteViewState.id, view: imageView.imgPreview)

        if let plusIndicator = self.plusIndicator {
            self.indicator?.update(theme: self.theme, plusIndicator: plusIndicator, render: self.render)
        }
    }
}


/// Small glass circle (blur + white 12 % + hairline) holding the animated heart.
class TileHeartView: UIView {

    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let tintView = UIView()
    private var favButton: UIFavoriteAnimatedButton
    private let size: CGFloat

    init(theme: Theme, favoriteViewState: FavoriteViewState, size: CGFloat) {
        self.size = size
        self.favButton = UIFavoriteAnimatedButton(theme: theme, viewState: favoriteViewState, contentColor: Color.white)
        super.init(frame: .zero)

        layer.cornerRadius = size / 2
        layer.masksToBounds = true
        layer.borderWidth = 1
        layer.borderColor = UIColor.ss.hairline.cgColor

        for view in [blurView, tintView] as [UIView] {
            view.isUserInteractionEnabled = false
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: topAnchor),
                view.bottomAnchor.constraint(equalTo: bottomAnchor),
                view.leadingAnchor.constraint(equalTo: leadingAnchor),
                view.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
        }
        tintView.backgroundColor = UIColor.ss.glass

        favButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(favButton)
        NSLayoutConstraint.activate([
            favButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            favButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            favButton.widthAnchor.constraint(equalToConstant: size),
            favButton.heightAnchor.constraint(equalToConstant: size)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(theme: Theme, favoriteViewState: FavoriteViewState) {
        favButton.theme = theme
        favButton.viewState = favoriteViewState
        favButton.contentColor = Color.white
        favButton.setup()
        accessibilityLabel = favoriteViewState.favoriteContentDescription
        accessibilityValue = favoriteViewState.isFavorite ? "On" : "Off"
    }

    override func accessibilityActivate() -> Bool {
        favButton.viewState.onClick.invoke()
        return true
    }
}
