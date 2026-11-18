//
//  SearchBar.swift
//  WallApp
//

import WallApp
import SwiftUI
import Kingfisher

struct SearchInputView: View {
    
    let render: RenderIos
    let theme: Theme
    let viewState: SearchInputViewState.Data
    @Binding var isShowSheet: Float
    let onSheetToggled: (Bool) -> Void
    let sheetVisibilityProgress: (Float) -> Void
    
    private var sheetSizeMinimized: CGFloat {
        (viewState.viewSpec.searchBarHeight + render.windowFrame.statusBarHeight + render.defaultViewSpec.paddingDefault).toCGFloat()
    }
    @State var sheetSizeExpanded : CGFloat = 0
    @State var visibilityProgress: Float = 0
    @State private var draggedOffset: CGSize = .zero
    @State private var showOverlappingSearchBar: Bool = false
    
    var body: some View {
        let transitionEnabled = viewState.searchBar.transitionEnabled
        
        ZStack(alignment: .top) {
            Color.black.opacity(isShowSheet == 1 ? 0.3 : 0)
                .onTapGesture {
                    dismissSearchBar()
                }
            
            let paddingDefault = render.defaultViewSpec.paddingDefault.toCGFloat()
            let searchBarViewState = viewState.searchBar
            let viewSpec = viewState.viewSpec
            let searchFiltersTopPadding = viewSpec.searchFiltersTopPadding.toCGFloat()
            let searchBarHeight = viewSpec.searchBarHeight.toCGFloat()
            let topPadding = viewSpec.topPadding.toCGFloat()
            let deviceWidth = render.windowFrame.deviceWidth.toCGFloat()
            let searchBarHorizontalPadding = viewSpec.searchBarHorizontalPadding.toCGFloat()
            let statusBarHeight = render.windowFrame.statusBarHeight.toCGFloat()
            let sheetExpanded = viewState.searchSheetExpanded
            
            if isShowSheet > 0 {
                VStack {
                    ZStack(alignment: .top) {
                        let dropShadowHeight = viewState.sheetDropShadow.viewSpec.height.toCGFloat()
                        let searchFiltersTopPadding = viewState.viewSpec.searchFiltersTopPadding.toCGFloat()
                        let spacerHeight = sheetExpanded && sheetSizeExpanded > 0 ? (sheetSizeExpanded - dropShadowHeight/3) : (searchFiltersTopPadding - dropShadowHeight/3)
                        VStack(spacing: 0) {
                            Spacer()
                                .frame(height: spacerHeight)
                            SwiftUIImage(render: render, theme: theme, imageViewState: viewState.sheetDropShadow, scaledToFill: true)
                                .onTapGesture {
                                    dismissSearchBar()
                                }
                        }
                        .animation(.easeInOut, value: sheetExpanded)
                        SearchInputContentView(
                            render: render,
                            theme: theme,
                            viewState: viewState,
                            showSearchBar: !transitionEnabled
                        )
                        .background {
                            GeometryReader { proxy in
                                Color.clear
                                    .onAppear {
                                        sheetSizeExpanded = proxy.size.height
                                    }
                            }
                        }
                    }
                    .offset(
                        CGSize(width: 0, height: draggedOffset.height)
                    )
                    .gesture(
                        DragGesture(coordinateSpace: .global)
                            .onChanged { value in
                                if value.translation.height <= 0 {
                                    self.draggedOffset = value.translation
                                }
                            }
                            .onEnded { value in
                                // only call action if the drag was majority in the y axis to
                                // avoid accidental dismissals when scrolling recipe bin
                                let yDisplacement = value.location.y - value.startLocation.y
                                let xDisplacement = value.location.x - value.startLocation.x
                                let isMajorityY = abs(yDisplacement) > abs(xDisplacement)
                                if isMajorityY && value.predictedEndLocation.y < sheetSizeExpanded/3 {
                                    // calculate the time it would take to dismiss the sheet
                                    let endPoint = min(0, value.predictedEndLocation.y) // dismissed means it should be either at the top (0) or above that (negative)
                                    let distanceToTravel = value.location.y - endPoint // distance to travel is the distance from the current position to the top
                                    let timeToDismiss = distanceToTravel / abs(value.velocity.height)
                                    let timeToDismissConstrained = max(0.1, min(0.3, timeToDismiss))
                                    dismissSearchBar(animation: .easeOut(duration: timeToDismissConstrained), duration: timeToDismissConstrained)
                                } else {
                                    withAnimation {
                                        draggedOffset = .zero
                                    }
                                }
                            }
                    )
                    Spacer()
                }
                .transition(.move(edge: .top))
                .animation(.easeIn, value: isShowSheet == 1)
                
                TransparentBlurView()
                    .frame(height: searchFiltersTopPadding)
                    .blur(radius: 8, opaque: false)
                    .background(.clear)
                    .zIndex(1.0)
                    .offset(y: -statusBarHeight)
                    .opacity(transitionEnabled ? 1 : 0)
            }
            
            // Note on how this cheat works: The overlapping search bar is the one that does not animate with the entire sheet.
            // It only shows once the sheet is fully expanded. And disappears as soon as the sheet starts minimising whether via
            // drag or tapping on the background. The other instance where it shows is when viewState says that transition is enabled
            // and the sheet is showing even slightly because during transition the overlapping search bar serves as the sticky bar.
            if showOverlappingSearchBar || (transitionEnabled && visibilityProgress > 0) {
                SearchBarContainerView(
                    render: render,
                    theme: theme,
                    searchBarViewState: searchBarViewState,
                    searchBarHeight: searchBarHeight,
                    paddingDefault: paddingDefault,
                    searchBarTopPadding: topPadding,
                    searchBarPaddingHorizontal: searchBarHorizontalPadding,
                    visibilityProgress: visibilityProgress,
                    canFocus: true
                )
                .frame(width: deviceWidth, height: searchFiltersTopPadding)
                .padding(.top, topPadding)
                .zIndex(3.0)
            }
        }
        .allowsHitTesting(isShowSheet == 1)
        .onChange(of: isShowSheet) { newValue in
            if newValue == 1 {
                draggedOffset = .zero
            }
            onSheetToggled(newValue == 1)
        }
        .animationObserver(for: isShowSheet) { progress in
            if draggedOffset.height != 0 {
                let progress = CGFloat(progress)
                visibilityProgress = Float((progress * (sheetSizeExpanded + draggedOffset.height)) / sheetSizeExpanded)
            } else {
                visibilityProgress = progress
            }
        }
        .animationObserver(for: draggedOffset.height) { offset in
            let progress = 1 + (offset / sheetSizeExpanded)
            visibilityProgress = Float(progress)
        }
        .onChange(of: visibilityProgress) { progress in
            sheetVisibilityProgress(progress)
            showOverlappingSearchBar = visibilityProgress == 1
        }
        .onAppear {
            sheetVisibilityProgress(0)
        }
    }
    
    private func dismissSearchBar(animation: Animation = .easeInOut(duration: 0.3), duration: Double = 0.3) {
        withAnimation(animation) {
            isShowSheet = 0
        }
    }
}

struct SearchInputContentView: View {
    let render: RenderIos
    let theme: Theme
    let viewState: SearchInputViewState.Data
    let showSearchBar: Bool
    var visibilityProgress: Float? = nil

    var body: some View {
        let paddingDefault = render.defaultViewSpec.paddingDefault.toCGFloat()
        let paddingSmall = render.defaultViewSpec.paddingSmall.toCGFloat()
        let deviceWidth = render.windowFrame.deviceWidth.toCGFloat()
        let searchBarViewState = viewState.searchBar
        let viewSpec = viewState.viewSpec
        let searchFiltersTopPadding = viewSpec.searchFiltersTopPadding.toCGFloat()
        let searchBarHeight = viewSpec.searchBarHeight.toCGFloat()
        let footerContainerColor = theme.themeColors.background.toColor()
        let sheetExpanded = viewState.searchSheetExpanded
        let backgroundColor = theme.themeColors.surface.toColor()
        let shape = ShapeSpec(shapeStyle: .roundedCornersBottom, shapeSize: .large)
        let topPadding = viewSpec.topPadding.toCGFloat()
        let searchBarHorizontalPadding = viewSpec.searchBarHorizontalPadding.toCGFloat()

        VStack(spacing: 0) {
            Spacer()
                .frame(height: topPadding)
            
            SearchBarContainerView(
                render: render,
                theme: theme,
                searchBarViewState: searchBarViewState,
                searchBarHeight: searchBarHeight,
                paddingDefault: paddingDefault,
                searchBarTopPadding: topPadding,
                searchBarPaddingHorizontal: searchBarHorizontalPadding,
                visibilityProgress: visibilityProgress,
                canFocus: false
            )
            .frame(width: deviceWidth, height: searchFiltersTopPadding)
            .opacity(showSearchBar ? 1 : 0)
            
            Spacer()
                .frame(height: paddingSmall)

            if sheetExpanded {
                SearchFiltersView(
                    render: render,
                    theme: theme,
                    viewState: viewState,
                    footerContainerColor: footerContainerColor
                )
                .padding(.horizontal, paddingDefault)
                .frame(width: deviceWidth)
                
                SearchBottomSwipeIndicator(render: render, footerContainerColor: footerContainerColor)
                    .background(Color.blue.opacity(0.4))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .background(backgroundColor)
        .applyClipShapes(shape)
        .animation(.easeInOut, value: sheetExpanded)
    }
}

struct SearchBarContainerView: View {
    let render: RenderIos
    let theme: Theme
    let searchBarViewState: SearchBarViewState
    let searchBarHeight: CGFloat
    let paddingDefault: CGFloat
    let searchBarTopPadding: CGFloat
    let searchBarPaddingHorizontal: CGFloat
    let visibilityProgress: Float?
    let canFocus: Bool

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: render.windowFrame.statusBarHeight.toCGFloat())

            SearchBarView(
                render: render,
                theme: theme,
                viewState: searchBarViewState,
                height: searchBarHeight,
                paddingHorizontal: searchBarPaddingHorizontal,
                visibilityProgress: visibilityProgress,
                canFocus: canFocus
            )
        }
        
    }
}

struct SearchBottomSwipeIndicator: View {
    let render: RenderIos
    let footerContainerColor: Color

    var body: some View {
        ZStack {
            footerContainerColor
                .frame(height: 24)

            RoundedRectangle(cornerRadius: 4)
                .fill(Color.gray.opacity(0.4))
                .frame(width: 120, height: 4)
        }
        .frame(width: render.windowFrame.deviceWidth.toCGFloat())
    }
}

// MARK: - New search page (2026-11-19). The drop-down sheet above is no longer shown.

struct SSSearchPage: View {
    let render: RenderIos
    let viewState: SearchInputViewState.Data
    @Binding var isShown: Float
    let onShownChanged: (Bool) -> Void
    let visibilityProgress: (Float) -> Void

    var body: some View {
        ZStack {
            if isShown > 0 {
                SSSearchPageContent(
                    render: render,
                    viewState: viewState,
                    dismiss: dismiss
                )
                .transition(.opacity.combined(with: .offset(y: 16)))
            }
        }
        .animation(.easeOut(duration: 0.22), value: isShown)
        .allowsHitTesting(isShown == 1)
        .onChange(of: isShown) { value in
            onShownChanged(value == 1)
            visibilityProgress(value)
        }
        .onAppear { visibilityProgress(0) }
    }

    private func dismiss() {
        withAnimation(.easeOut(duration: 0.2)) { isShown = 0 }
    }
}

/// Words that match about 100 photos each in the current catalog (tags), so every chip returns a
/// full page of results.
enum SSSearchSuggestions {
    static let words = [
        "Space", "Mountains", "Ocean", "Sunset", "Forest", "Snow",
        "Neon", "Desert", "Flowers", "Clouds", "Minimal", "Cats",
    ]
}

private struct SSSearchPageContent: View {
    let render: RenderIos
    let viewState: SearchInputViewState.Data
    let dismiss: () -> Void

    @State private var text: String = ""
    @FocusState private var focused: Bool
    @State private var suggestions: [SearchSuggestionViewState] = []

    private var sink: (SearchViewEvent) -> Void { viewState.searchBar.eventSink }
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !trimmed.isEmpty {
                        searchForRow.padding(.top, 8)
                        ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                            SSSuggestionRow(suggestion: suggestion, typed: trimmed) { open(suggestion) }
                        }
                    } else {
                        KickerText("Try").padding(.top, 24).padding(.bottom, 12)
                        SSFlowLayout(spacing: 8, lineSpacing: 10) {
                            ForEach(SSSearchSuggestions.words, id: \.self) { word in
                                Button { submit(word) } label: {
                                    Text(word)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(SS.Palette.ink)
                                        .padding(.horizontal, 16)
                                        .frame(height: 38)
                                        .background(Capsule().fill(SS.Palette.raised))
                                        .overlay(Capsule().strokeBorder(SS.Palette.hairline))
                                }
                                .buttonStyle(SSPressStyle())
                            }
                        }
                        if !viewState.browseTiles.isEmpty {
                            KickerText("Browse").padding(.top, 32).padding(.bottom, 12)
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                ForEach(viewState.browseTiles, id: \.id) { tile in
                                    SSBrowseTile(tile: tile) {
                                        focused = false
                                        tile.onToggle.invoke()
                                        sink(SearchViewEvent.CloseSearch())
                                        dismiss()
                                    }
                                }
                            }
                        }
                    }
                    // Clear the floating tab bar / keyboard.
                    Color.clear.frame(height: 140)
                }
                .padding(.horizontal, SSBrowse.sideMargin)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(SS.Palette.bg.ignoresSafeArea())
        .onAppear {
            text = viewState.searchBar.query ?? ""
            sink(SearchViewEvent.QueryFocused(focused: true))
            // Let the page settle before the keyboard comes up, so both don't animate at once.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focused = true }
        }
    }

    private var header: some View {
        let top = max(render.windowFrame.statusBarHeight.toCGFloat(), 44)
        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(SS.Palette.ink3)
                TextField("", text: $text, prompt: Text("Search wallpapers").foregroundColor(SS.Palette.ink3))
                    .font(.system(size: 16))
                    .foregroundStyle(SS.Palette.ink)
                    .tint(SS.Palette.ink)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit { submit(trimmed) }
                    .onChange(of: text) { newText in
                        // Suggestions only (in-memory, ~0.01 ms); the photo search runs on submit.
                        suggestions = viewState.suggester.suggest(query: newText)
                    }
                    // No QueryChange per keystroke: every change ran a full catalog search and
                    // typing lagged by seconds. The query goes over once, on submit.
                    .accessibilityIdentifier("search-field")
                if !text.isEmpty {
                    Button {
                        text = ""
                        focused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(SS.Palette.ink3)
                    }
                    .accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 46)
            .background(Capsule().fill(SS.Palette.raised))
            .overlay(Capsule().strokeBorder(SS.Palette.hairline))

            Button("Cancel") {
                focused = false
                sink(SearchViewEvent.CloseSearch())
                dismiss()
            }
            .font(.system(size: 16))
            .foregroundStyle(SS.Palette.ink)
        }
        .padding(.horizontal, SSBrowse.sideMargin)
        .padding(.top, top + 8)
        .padding(.bottom, 8)
    }

    private var searchForRow: some View {
        Button { submit(trimmed) } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(SS.Palette.ink3)
                Text("Search for “\(trimmed)”")
                    .font(.system(size: 16))
                    .foregroundStyle(SS.Palette.ink)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "arrow.up.left")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SS.Palette.ink3)
            }
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func open(_ suggestion: SearchSuggestionViewState) {
        if let query = suggestion.searchQuery {
            submit(query)
        } else if let onOpen = suggestion.onOpen {
            focused = false
            onOpen.invoke()
            sink(SearchViewEvent.CloseSearch())
            dismiss()
        }
    }

    private func submit(_ query: String) {
        guard !query.isEmpty else { return }
        focused = false
        if text != query { text = query }
        sink(SearchViewEvent.QueryChange(query: query))
        sink(SearchViewEvent.QuerySubmit(query: query))
    }
}

/// A suggestion: small photo, label with the typed part plain and the rest bold (as on
/// Pinterest), and "101 photos" / "Collection" / "Category" under it.
private struct SSSuggestionRow: View {
    let suggestion: SearchSuggestionViewState
    let typed: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                thumb
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    label.lineLimit(1)
                    Text(suggestion.detail)
                        .font(.system(size: 13))
                        .foregroundStyle(SS.Palette.ink3)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.left")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SS.Palette.ink3)
            }
            .frame(height: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(suggestion.label), \(suggestion.detail)")
    }

    private var label: Text {
        let full = suggestion.label.prefix(1).uppercased() + suggestion.label.dropFirst()
        let plain = Font.system(size: 16)
        let bold = Font.system(size: 16, weight: .semibold)
        guard !typed.isEmpty, full.lowercased().hasPrefix(typed.lowercased()) else {
            return Text(full).font(bold).foregroundColor(SS.Palette.ink)
        }
        let head = String(full.prefix(typed.count))
        let tail = String(full.dropFirst(typed.count))
        return Text(head).font(plain).foregroundColor(SS.Palette.ink2)
            + Text(tail).font(bold).foregroundColor(SS.Palette.ink)
    }

    @ViewBuilder
    private var thumb: some View {
        if let state = suggestion.image, let url = SSCategoryCovers.url(for: state) {
            KFImage(url)
                .setProcessor(DownsamplingImageProcessor(size: CGSize(width: 44, height: 44)))
                .scaleFactor(UIScreen.main.scale)
                .cacheOriginalImage()
                .placeholder { SSCoverPlaceholder() }
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                SS.Palette.raised
                Image(systemName: "magnifyingglass").foregroundStyle(SS.Palette.ink3)
            }
        }
    }
}

/// One category: cover photo, dark fade, serif name. Same cover loader as "Pick what you love".
private struct SSBrowseTile: View {
    let tile: CategoryTileViewState
    let onTap: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous)
        Button(action: onTap) {
            Color.clear
                .aspectRatio(1.15, contentMode: .fit)
                .overlay(SSCategoryCovers.cover(for: tile))
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 80)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(tile.label)
                        .font(SS.Typo.display(19))
                        .foregroundStyle(SS.Palette.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }
                .clipShape(shape)
                .overlay(shape.strokeBorder(SS.Palette.hairline))
                .contentShape(shape)
        }
        .buttonStyle(SSPressStyle())
        .accessibilityLabel(tile.label)
    }
}

/// Slight shrink while pressed.
struct SSPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !SS.Motion.reduceMotion ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Left-aligned wrapping row (chips).
struct SSFlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0; y += lineHeight + lineSpacing; lineHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? maxX, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX; y += lineHeight + lineSpacing; lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
