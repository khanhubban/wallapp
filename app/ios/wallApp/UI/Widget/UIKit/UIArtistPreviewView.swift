//
//  UIArtistPreviewView.swift
//  WallApp
//

import WallApp
import UIKit

class UIArtistPreviewView: UIView {
    
    private var render: RenderIos!
    private var theme: Theme!
    private var viewState: ArtistPreviewViewState!
    private var viewSpec: FeedViewViewSpec!
    
    var leftImageView: CustomImageView?
    var rightImageView: CustomImageView?
    /// One photo across the whole tile, used when the artist has fewer than two preview photos.
    var fullImageView: CustomImageView?
    
    var profileImageView: CustomImageView?
    var shadowImageView: CustomImageView?
    
    var followIndicatorView: UILottieAnimationView?
    
    private let horizontalStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .fillEqually
        return stackView
    }()
    
    init(render: RenderIos, theme: Theme, viewState: ArtistPreviewViewState, viewSpec: FeedViewViewSpec) {
        self.render = render
        self.theme = theme
        self.viewState = viewState
        self.viewSpec = viewSpec
        super.init(frame: .zero)
        setupViews()
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }
    
    private func setupViews() {
        guard let viewSpec = viewSpec as? ArtistPreviewViewSpecOnboarding else {
            return
        }
        // Two side-by-side preview photos when the artist has two; otherwise one photo fills the tile
        // (the artist's own photo when there are no previews). Live catalog artists can have 0 or 1.
        let backgroundImages = viewState.backgroundImages
        if backgroundImages.count >= 2 {
            leftImageView = CustomImageView(theme: theme, imageViewState: backgroundImages[0])
            rightImageView = CustomImageView(theme: theme, imageViewState: backgroundImages[1])
            self.horizontalStackView.addArrangedSubview(leftImageView!)
            self.horizontalStackView.addArrangedSubview(rightImageView!)
            leftImageView?.setup()
            rightImageView?.setup()
        }
        // No fixed width/height here: CustomImageView would add size constraints in setup(), and the
        // view is pinned to the tile's edges instead (the URL is then sized by the default rules).
        let fullImageView = CustomImageView(theme: theme, image: singleBackgroundImage(viewState))
        fullImageView.translatesAutoresizingMaskIntoConstraints = false
        fullImageView.clipsToBounds = true
        fullImageView.isHidden = backgroundImages.count >= 2
        addSubview(fullImageView)
        NSLayoutConstraint.activate([
            fullImageView.topAnchor.constraint(equalTo: self.topAnchor),
            fullImageView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            fullImageView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            fullImageView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
        ])
        fullImageView.setup()
        self.fullImageView = fullImageView
        
        self.addSubview(self.horizontalStackView)
        horizontalStackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            self.horizontalStackView.topAnchor.constraint(equalTo: self.topAnchor),
            self.horizontalStackView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.horizontalStackView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.horizontalStackView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
        ])
        
        if let profileImageItem = viewState.profileImage.image as? MenuItem.MenuItemImage {
            let imageViewSpec = profileImageItem.imageViewState.viewSpec
            profileImageView = CustomImageView(theme: theme, imageViewState: profileImageItem.imageViewState)
            profileImageView?.layer.cornerRadius = imageViewSpec.size.toCGFloat() / 2
            profileImageView?.layer.masksToBounds = true
            profileImageView?.layer.borderColor = theme.themeColors.tertiary?.color.uiColor.cgColor ?? UIColor.white.cgColor
            profileImageView?.layer.borderWidth = viewState.profileImage.borderSize.toCGFloat()
            addSubview(profileImageView!)
            
            profileImageView?.translatesAutoresizingMaskIntoConstraints = false
            
            let circularImageSize: CGFloat = viewState.profileImage.imageViewSpec.size.toCGFloat()
            
            guard let profileImageView = self.profileImageView else { return }
            
            NSLayoutConstraint.activate([
                profileImageView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
                profileImageView.centerXAnchor.constraint(equalTo: self.centerXAnchor),
                profileImageView.heightAnchor.constraint(equalToConstant: circularImageSize),
                profileImageView.widthAnchor.constraint(equalToConstant: circularImageSize),
            ])
            
            profileImageView.setup()
        }
        
        if let shadowImage = viewState.profileShadowImage {
            shadowImageView = CustomImageView(theme: theme, image: shadowImage)
            shadowImageView?.translatesAutoresizingMaskIntoConstraints = false
            
            guard let shadowImageView = self.shadowImageView else { return }
            self.insertSubview(shadowImageView, belowSubview: self.profileImageView!)
            
            let shadowImageSize: CGFloat = viewSpec.profileShadowImageSize.toCGFloat()
            NSLayoutConstraint.activate([
                shadowImageView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
                shadowImageView.centerXAnchor.constraint(equalTo: self.centerXAnchor),
                shadowImageView.heightAnchor.constraint(equalToConstant: shadowImageSize),
                shadowImageView.widthAnchor.constraint(equalToConstant: shadowImageSize),
            ])
            
            shadowImageView.setup()
        }
        
        if let followIndicator = viewState.followIndicator, let image = followIndicator.background as? ImageUIImageResource, let animatedImage = image.resource as? ResourceAnimatedImage {
            followIndicatorView = UILottieAnimationView(
                animatedImageSpec: animatedImage.animatedImageSpec,
                width: viewSpec.width.toCGFloat(),
                height: viewSpec.height.toCGFloat()
            )
            addSubview(followIndicatorView!)
            followIndicatorView?.isHidden = !followIndicator.visible
            
            guard let followIndicatorView = self.followIndicatorView else { return }
            followIndicatorView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                followIndicatorView.topAnchor.constraint(equalTo: self.topAnchor),
                followIndicatorView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
                followIndicatorView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
                followIndicatorView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
            ])
        }
        
        self.addTapGesture {
            self.viewState.eventHandler.invoke()
        }
        
        leftImageView?.clipsToBounds = true
        rightImageView?.clipsToBounds = true
    }
    
    func updateWith(viewState: ArtistPreviewViewState, updateFollowIndicator: Bool) {
        self.viewState = viewState
        let backgroundImages = viewState.backgroundImages
        let hasPair = backgroundImages.count >= 2 && leftImageView != nil && rightImageView != nil
        if hasPair {
            leftImageView?.imageViewState = backgroundImages[0]
            rightImageView?.imageViewState = backgroundImages[1]
        }
        horizontalStackView.isHidden = !hasPair
        fullImageView?.isHidden = hasPair
        if !hasPair {
            fullImageView?.imageUI = singleBackgroundImage(viewState)
            fullImageView?.setup()
        }
        if let profileImageItem = viewState.profileImage.image as? MenuItem.MenuItemImage {
            profileImageView?.imageViewState = profileImageItem.imageViewState
        }
        shadowImageView?.imageUI = viewState.profileShadowImage
        if hasPair {
            leftImageView?.setup()
            rightImageView?.setup()
        }
        profileImageView?.setup()
        shadowImageView?.setup()
        
        if let followIndicator = viewState.followIndicator {
            followIndicatorView?.isHidden = !followIndicator.visible
            if updateFollowIndicator {
                followIndicatorView?.startAnimation()
            }
        }
    }

    private func singleBackgroundImage(_ viewState: ArtistPreviewViewState) -> ImageUI? {
        if let first = viewState.backgroundImages.first {
            return first.image
        }
        return (viewState.profileImage.image as? MenuItem.MenuItemImage)?.imageViewState.image
    }
}
