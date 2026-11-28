//
//  ExploreHighlightsHeaderView.swift
//  WallApp
//
//  Top of Explore: serif "Explore" title, a search field, and a "This week" row of highlight
//  cards (Wallpaper of the Week, Collection of the Week, Just Added). Everything here scrolls 1:1
//  with the grid below; nothing floats or moves at its own speed.
//

import WallApp
import UIKit

class ExploreHighlightsHeaderView: UICollectionReusableView {

    static let identifier = "ExploreHighlightsHeaderView"

    // MARK: - Metrics

    private enum M {
        static let side: CGFloat = SSBrowse.sideMargin
        static let titleTopGap: CGFloat = 12
        static let titleHeight: CGFloat = 42
        static let searchTopGap: CGFloat = 14
        static let searchHeight: CGFloat = 46
        static let kickerTopGap: CGFloat = 28
        static let kickerHeight: CGFloat = 14
        static let cardsTopGap: CGFloat = 12
        static let cardSpacing: CGFloat = 12
        /// How much of the third card shows, so the row reads as scrollable.
        static let peek: CGFloat = 44
        static let cardAspect: CGFloat = 1.42
        static let gridKickerTopGap: CGFloat = 30
        static let gridKickerBottomGap: CGFloat = 4
    }

    static func cardSize(width: CGFloat) -> CGSize {
        let w = floor((width - M.side - M.cardSpacing - M.peek) / 2)
        return CGSize(width: w, height: floor(w * M.cardAspect))
    }

    /// Full header height for a screen [width] with [topInset] (status bar / Dynamic Island).
    static func height(width: CGFloat, topInset: CGFloat, hasCards: Bool) -> CGFloat {
        var h = topInset + M.titleTopGap + M.titleHeight + M.searchTopGap + M.searchHeight
        if hasCards {
            h += M.kickerTopGap + M.kickerHeight + M.cardsTopGap + cardSize(width: width).height
        }
        h += M.gridKickerTopGap + M.kickerHeight + M.gridKickerBottomGap
        return h
    }

    // MARK: - State

    private var theme: Theme!
    private var render: RenderIos!
    private var pages: [CarouselPageViewState] = []
    /// True until the "This week" picks arrive; the row shows two placeholder cards meanwhile.
    private var isLoading = true
    var onSearch: (() -> Void)?

    private let titleLabel = UILabel()
    private let searchField = UIControl()
    private let weekKicker = UILabel()
    private let gridKicker = UILabel()
    private var titleTop: NSLayoutConstraint?
    private var cardsHeight: NSLayoutConstraint?
    private var built = false

    private lazy var cardsView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = M.cardSpacing
        layout.sectionInset = UIEdgeInsets(top: 0, left: M.side, bottom: 0, right: M.side)
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.showsHorizontalScrollIndicator = false
        cv.decelerationRate = .fast
        cv.dataSource = self
        cv.delegate = self
        cv.register(ExploreHighlightCardCell.self, forCellWithReuseIdentifier: ExploreHighlightCardCell.identifier)
        cv.accessibilityIdentifier = "explore-this-week"
        return cv
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.ss.bg
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - API used by FeedCollectionView

    func configureCell(render: RenderIos, theme: Theme, highlightCarouselViewState: HighlightCarouselViewState?) {
        self.render = render
        self.theme = theme
        buildIfNeeded()
        let loading = highlightCarouselViewState == nil
        let newPages = highlightCarouselViewState?.carouselViewState.pages ?? []
        if newPages != pages || loading != isLoading {
            let wasLoading = isLoading
            pages = newPages
            isLoading = loading
            if wasLoading && !loading && window != nil {
                // Placeholders -> real cards: cross-fade in place, nothing moves.
                UIView.transition(with: cardsView, duration: 0.35, options: .transitionCrossDissolve) {
                    self.cardsView.reloadData()
                }
            } else {
                cardsView.reloadData()
            }
        }
        let hasCards = isLoading || !pages.isEmpty
        weekKicker.isHidden = !hasCards
        cardsView.isHidden = !hasCards
        cardsHeight?.constant = hasCards ? Self.cardSize(width: bounds.width > 0 ? bounds.width : UIScreen.main.bounds.width).height : 0
    }

    // MARK: - Build

    private func buildIfNeeded() {
        guard !built else { return }
        built = true

        titleLabel.text = SSBrowse.exploreTitle
        titleLabel.font = SS.Typo.uiDisplay(34)
        titleLabel.textColor = UIColor.ss.ink
        titleLabel.accessibilityTraits = .header

        buildSearchField()

        weekKicker.ssSetKicker("This week")
        gridKicker.ssSetKicker("All wallpapers")

        for v in [titleLabel, searchField, weekKicker, cardsView, gridKicker] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }

        let top = titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: topInset + M.titleTopGap)
        titleTop = top
        let cards = cardsView.heightAnchor.constraint(equalToConstant: 0)
        cardsHeight = cards

        NSLayoutConstraint.activate([
            top,
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: M.side),
            titleLabel.heightAnchor.constraint(equalToConstant: M.titleHeight),

            searchField.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: M.searchTopGap),
            searchField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: M.side),
            searchField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -M.side),
            searchField.heightAnchor.constraint(equalToConstant: M.searchHeight),

            weekKicker.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: M.kickerTopGap),
            weekKicker.leadingAnchor.constraint(equalTo: leadingAnchor, constant: M.side),
            weekKicker.heightAnchor.constraint(equalToConstant: M.kickerHeight),

            cardsView.topAnchor.constraint(equalTo: weekKicker.bottomAnchor, constant: M.cardsTopGap),
            cardsView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardsView.trailingAnchor.constraint(equalTo: trailingAnchor),
            cards,

            gridKicker.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -M.gridKickerBottomGap),
            gridKicker.leadingAnchor.constraint(equalTo: leadingAnchor, constant: M.side),
            gridKicker.heightAnchor.constraint(equalToConstant: M.kickerHeight),
        ])
    }

    private func buildSearchField() {
        searchField.backgroundColor = UIColor.ss.raised
        searchField.layer.cornerRadius = M.searchHeight / 2
        searchField.layer.borderWidth = 1
        searchField.layer.borderColor = UIColor.ss.hairline.cgColor
        searchField.accessibilityLabel = "Search wallpapers"
        searchField.accessibilityTraits = .searchField
        searchField.isAccessibilityElement = true

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        icon.tintColor = UIColor.ss.ink3
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        let label = UILabel()
        label.text = "Search wallpapers"
        label.font = .systemFont(ofSize: 16)
        label.textColor = UIColor.ss.ink3
        for v in [icon, label] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isUserInteractionEnabled = false
            searchField.addSubview(v)
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: searchField.leadingAnchor, constant: 16),
            icon.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            label.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
        ])
        searchField.addTarget(self, action: #selector(searchTapped), for: .touchUpInside)
        searchField.addTarget(self, action: #selector(searchDown), for: [.touchDown, .touchDragEnter])
        searchField.addTarget(self, action: #selector(searchUp), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    @objc private func searchTapped() { onSearch?() }
    @objc private func searchDown() { UIView.animate(withDuration: 0.12) { self.searchField.alpha = 0.7 } }
    @objc private func searchUp() { UIView.animate(withDuration: 0.2) { self.searchField.alpha = 1 } }

    /// Clears the status bar / Dynamic Island. `statusBarHeight` can be 0 on the first layout
    /// pass, so prefer the window's safe-area inset once attached.
    private var topInset: CGFloat {
        let windowTop = window?.safeAreaInsets.top ?? 0
        return max(windowTop, render?.windowFrame.statusBarHeight.toCGFloat() ?? 0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let wanted = topInset + M.titleTopGap
        if let titleTop, titleTop.constant != wanted { titleTop.constant = wanted }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }
}

extension ExploreHighlightsHeaderView: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        isLoading ? 2 : pages.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ExploreHighlightCardCell.identifier, for: indexPath) as! ExploreHighlightCardCell
        if isLoading {
            cell.configurePlaceholder()
            return cell
        }
        cell.configure(theme: theme, page: pages[indexPath.item], size: Self.cardSize(width: collectionView.bounds.width))
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        Self.cardSize(width: collectionView.bounds.width)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard !isLoading, indexPath.item < pages.count else { return }
        pages[indexPath.item].onClick?.invoke()
    }

    /// Cards settle with their left edge on the page margin, one card per swipe.
    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        let stride = Self.cardSize(width: scrollView.bounds.width).width + M.cardSpacing
        guard stride > 0 else { return }
        var index = (targetContentOffset.pointee.x / stride).rounded()
        if velocity.x > 0.3 { index = ceil(scrollView.contentOffset.x / stride) }
        if velocity.x < -0.3 { index = floor(scrollView.contentOffset.x / stride) }
        let maxX = max(0, scrollView.contentSize.width - scrollView.bounds.width)
        targetContentOffset.pointee.x = min(max(0, index * stride), maxX)
    }
}

// MARK: - Card

final class ExploreHighlightCardCell: UICollectionViewCell {
    static let identifier = "ExploreHighlightCardCell"

    private var imageView: CustomImageView?
    private let gradient = CAGradientLayer()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = SS.Radius.card
        contentView.layer.cornerCurve = .continuous
        contentView.clipsToBounds = true
        contentView.backgroundColor = UIColor.ss.raised

        gradient.colors = [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.65).cgColor]
        gradient.locations = [0.45, 1]

        titleLabel.font = SS.Typo.uiDisplay(21)
        titleLabel.textColor = UIColor.ss.white
        titleLabel.numberOfLines = 2
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        subtitleLabel.textColor = UIColor.ss.onPhoto
        subtitleLabel.numberOfLines = 1

        let stack = UIStackView(arrangedSubviews: [subtitleLabel, titleLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Empty card shown while the "This week" picks load.
    func configurePlaceholder() {
        imageView?.isHidden = true
        gradient.isHidden = true
        titleLabel.text = nil
        subtitleLabel.text = nil
        isUserInteractionEnabled = false
        accessibilityLabel = "Loading"
    }

    func configure(theme: Theme, page: CarouselPageViewState, size: CGSize) {
        imageView?.isHidden = false
        gradient.isHidden = false
        isUserInteractionEnabled = true
        let exhibit = page.exhibitViewState
        let image = exhibit.imageViewState.image
        if let imageView {
            imageView.theme = theme
            imageView.imageUI = image
            imageView.width = Float(size.width)
            imageView.height = Float(size.height)
            imageView.contentScale = nil
        } else {
            let iv = CustomImageView(
                theme: theme,
                image: image,
                width: Float(size.width),
                height: Float(size.height),
                contentScale: nil // nil = aspect fill; the hero's "fill width" would letterbox a card
            )
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.layer.masksToBounds = true
            contentView.insertSubview(iv, at: 0)
            NSLayoutConstraint.activate([
                iv.topAnchor.constraint(equalTo: contentView.topAnchor),
                iv.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            ])
            contentView.layer.insertSublayer(gradient, above: iv.layer)
            imageView = iv
        }
        imageView?.setup()

        // Labels arrive pre-split for the old full-width hero ("Wallpaper\nof the Week").
        let title = (exhibit.label?.string ?? "").replacingOccurrences(of: "\n", with: " ")
        let subtitle = exhibit.additionalLabel?.string.replacingOccurrences(of: "\n", with: " ")
        titleLabel.text = title
        subtitleLabel.text = subtitle
        subtitleLabel.isHidden = (subtitle ?? "").isEmpty
        accessibilityLabel = [title, subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = contentView.bounds
        CATransaction.commit()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        titleLabel.text = nil
        subtitleLabel.text = nil
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: isHighlighted ? 0.12 : 0.25) {
                self.contentView.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
            }
        }
    }
}

extension CarouselPageViewState {
    var exhibitViewState: ExhibitViewState {
        return view.viewState as! ExhibitViewState
    }
}
