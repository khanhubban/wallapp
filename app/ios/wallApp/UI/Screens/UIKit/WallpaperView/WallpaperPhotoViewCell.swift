//
//  WallpaperPhotoViewCell.swift
//  WallApp
//
//  One full-screen page of the viewer pager.
//

import UIKit
import WallApp

class WallpaperPhotoViewCell: UICollectionViewCell {

    var customImageView: CustomImageView!
    var imageViewState: ImageViewState!
    var render: RenderIos!
    var theme: Theme!

    /// The UIImageView showing the photo (hero destination).
    var photoImageView: UIImageView? { customImageView?.imgPreview }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        contentView.backgroundColor = UIColor.ss.bg
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `size` is the page size (the whole screen); the photo is loaded and drawn at that size.
    func configureCell(render: RenderIos, theme: Theme, imageViewState: ImageViewState, size: CGSize) {
        self.imageViewState = imageViewState
        self.theme = theme
        self.render = render
        if customImageView == nil {
            let customImageView = CustomImageView(theme: theme, imageViewState: imageViewState)
            self.customImageView = customImageView
            contentView.addSubview(customImageView)
            customImageView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                customImageView.topAnchor.constraint(equalTo: contentView.topAnchor),
                customImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            ])
        } else {
            customImageView.theme = theme
            customImageView.imageViewState = imageViewState
        }
        // Override the Kotlin preview size so the photo fills the screen.
        customImageView.width = Float(size.width)
        customImageView.height = Float(size.height)
        customImageView.setup()
        customImageView.imgPreview.clipsToBounds = true
    }
}
