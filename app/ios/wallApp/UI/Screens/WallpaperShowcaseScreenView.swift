//
//  WallpaperShowcaseView.swift
//  WallApp
//

import WallApp
import SwiftUI

struct WallpaperShowcaseScreenView: View {
    private let viewState: WallpaperShowcaseViewState
    private let theme: Theme
    private let render: RenderIos
    
    private var showSuccessView: Bool
    
    init(viewState: WallpaperShowcaseViewState, theme: Theme, render: RenderIos) {
        self.viewState = viewState
        self.theme = theme
        self.render = render
        showSuccessView = viewState is WallpaperShowcaseViewState.Success
    }
    
    var body: some View {
        ZStack {
            if showSuccessView && viewState is WallpaperShowcaseViewState.Success {
                WallpaperShowcaseSuccessView(
                    viewState: viewState as! WallpaperShowcaseViewState.Success,
                    theme: theme,
                    render: render
                )
                .transition(.fade)
            } else if viewState is WallpaperShowcaseViewState.Loading {
                LoadingView(theme: theme, render: render)
                    .transition(.fade)
            }
        }
        .ignoresSafeArea(.all, edges: .all)
        .animation(.easeInOut, value: showSuccessView)
    }
}

struct WallpaperShowcasePreviewView: UIViewControllerRepresentable {
    let viewState: WallpaperShowcaseViewState.Success
    let theme: Theme
    let render: RenderIos
    var onPhotoTap: () -> Void = {}
    
    func makeUIViewController(context: Context) -> WallpaperShowcaseViewController {
        let controller = WallpaperShowcaseViewController(
            viewState: viewState,
            theme: theme,
            render: render
        )
        controller.onPhotoTap = onPhotoTap
        return controller
    }
    
    func updateUIViewController(_ uiViewController: WallpaperShowcaseViewController, context: Context) {
        uiViewController.onPhotoTap = onPhotoTap
        uiViewController.viewState = viewState
    }
}

/// Full-screen viewer: the photo fills the screen; glass ✕ and ♡ on top; title, credit, ⓘ,
/// Save and Preview at the bottom over a soft gradient.
struct WallpaperShowcaseSuccessView: View {
    let viewState: WallpaperShowcaseViewState.Success
    let theme: Theme
    let render: RenderIos
    
    @ObservedObject private var toastCenter = SavedToastCenter.shared
    @State private var chromeVisible = true
    @State private var previewing = false
    @State private var showInfo = false
    @State private var savingId: String? = nil
    @State private var favoriteOverrides: [String: Bool] = [:]
    
    /// A save with no result after this long stops showing the spinner.
    private static let saveSpinnerTimeout: TimeInterval = 30
    
    private var currentIndex: Int {
        let index = (viewState.currentPreviewIndex as? Int) ?? 0
        return min(max(index, 0), max(viewState.wallpaperPreviews.count - 1, 0))
    }
    
    private var currentPreview: WallpaperPreviewViewState? {
        viewState.wallpaperPreviews.indices.contains(currentIndex) ? viewState.wallpaperPreviews[currentIndex] : nil
    }
    
    private var currentId: String? {
        currentPreview.map { WallpaperShowcaseViewController.wallpaperId(of: $0) }
    }
    
    private var titleText: String {
        ShowcaseMenuItems.firstLabel(in: viewState.title) ?? currentPreview?.title?.string ?? ""
    }
    
    private var creditText: String? {
        switch onEnum(of: viewState.wallpaperArtist) {
        case .data(let artist):
            let name = artist.name.string
            return name.isEmpty ? nil : name
        case .loading:
            return nil
        }
    }
    
    private var resolutionText: String? {
        for item in viewState.detail.detailItems ?? [] {
            if let resolution = WallpaperInfoSheet.resolution(fromLabel: item.label.string) {
                return resolution
            }
        }
        return nil
    }
    
    private var isFavorite: Bool {
        guard let preview = currentPreview else { return false }
        return favoriteOverrides[WallpaperShowcaseViewController.wallpaperId(of: preview)] ?? preview.favorite.isFavorite
    }
    
    /// The viewer is presented full screen and ignores the safe area, so the GeometryReader can report
    /// zero insets; the window's insets keep ✕ / ♡ clear of the status bar and Save clear of the home bar.
    @Environment(\.safeAreaInsets) private var windowSafeArea

    private static func merged(_ a: EdgeInsets, _ b: EdgeInsets) -> EdgeInsets {
        EdgeInsets(top: max(a.top, b.top), leading: max(a.leading, b.leading),
                   bottom: max(a.bottom, b.bottom), trailing: max(a.trailing, b.trailing))
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                WallpaperShowcasePreviewView(
                    viewState: viewState,
                    theme: theme,
                    render: render,
                    onPhotoTap: {
                        guard !previewing else { return }
                        withAnimation(SS.Motion.fade) { chromeVisible.toggle() }
                    }
                )
                .ignoresSafeArea()
                
                if chromeVisible && !previewing {
                    chrome(safeArea: Self.merged(geometry.safeAreaInsets, windowSafeArea), width: geometry.size.width)
                        .transition(.opacity)
                }
                
                if previewing {
                    LockPreviewOverlay {
                        withAnimation(SS.Motion.fade) { previewing = false }
                    }
                    .transition(.opacity)
                }
            }
        }
        .background(SS.Palette.bg.ignoresSafeArea())
        // App-level toast host (idempotent). Also mounted here so the viewer works on its own.
        .background(SavedToastHost())
        .sheet(isPresented: $showInfo) {
            WallpaperInfoSheet(
                title: titleText,
                credit: creditText,
                resolution: resolutionText,
                photoId: currentId.flatMap { WallpaperInfoSheet.nasaPhotoId(fromWallpaperId: $0) },
                onShare: ShowcaseMenuItems.shareHandler(in: viewState.actionItems).map { handler in { handler.invoke() } }
            )
        }
        .onReceive(toastCenter.$lastResultId) { result in
            if let result, result.id == savingId {
                savingId = nil
            }
        }
        .onChange(of: currentId) { _ in
            savingId = nil
        }
        .environment(\.colorScheme, .dark)
    }
    
    // MARK: Chrome
    
    @ViewBuilder
    private func chrome(safeArea: EdgeInsets, width: CGFloat) -> some View {
        let horizontal: CGFloat = 20
        ZStack {
            // Soft shade so white text and buttons read on any photo.
            VStack(spacing: 0) {
                LinearGradient(colors: [SwiftUI.Color.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: safeArea.top + 110)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, SwiftUI.Color.black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                    .frame(height: safeArea.bottom + 300)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    GlassCircleButton(systemName: "xmark", label: "Close") {
                        ShowcaseMenuItems.firstButtonHandler(in: viewState.close)?.invoke()
                    }
                    Spacer()
                    if viewState.wallpaperPreviews.count > 1 {
                        SwiftUI.Text("\(currentIndex + 1) / \(viewState.wallpaperPreviews.count)")
                            .font(.system(size: 13, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(SS.Palette.onPhoto)
                            .accessibilityLabel("Photo \(currentIndex + 1) of \(viewState.wallpaperPreviews.count)")
                        Spacer()
                    }
                    GlassCircleButton(
                        systemName: isFavorite ? "heart.fill" : "heart",
                        label: isFavorite ? "Remove from favourites" : "Add to favourites"
                    ) {
                        toggleFavorite()
                    }
                }
                .padding(.top, max(safeArea.top, 12) + 8)
                
                Spacer(minLength: 0)
                
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        SwiftUI.Text(titleText)
                            .font(SS.Typo.display(30))
                            .foregroundStyle(SS.Palette.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .shadow(color: SwiftUI.Color.black.opacity(0.35), radius: 8, y: 1)
                            .accessibilityAddTraits(.isHeader)
                        if let creditText {
                            SwiftUI.Text(creditText)
                                .font(SS.Typo.body(14))
                                .foregroundStyle(SS.Palette.onPhoto)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    GlassCircleButton(systemName: "info", label: "Photo info", size: 36) {
                        showInfo = true
                    }
                }
                .padding(.bottom, 18)
                
                let pillsWidth = max(width - horizontal * 2 - 10, 0)
                HStack(spacing: 10) {
                    Button(action: save) {
                        ZStack {
                            SwiftUI.Text("Save").opacity(savingId == nil ? 1 : 0)
                            if savingId != nil {
                                ProgressView().tint(SS.Palette.pillInk)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .frame(width: pillsWidth * 1.4 / 2.4)
                    .disabled(savingId != nil)
                    .accessibilityLabel(savingId == nil ? "Save" : "Saving")
                    
                    Button {
                        withAnimation(SS.Motion.fade) { previewing = true }
                    } label: {
                        SwiftUI.Text("Preview").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PillButtonStyle(kind: .glass))
                    .frame(width: pillsWidth * 1.0 / 2.4)
                    .accessibilityHint("Shows the photo with a lock-screen clock")
                }
                .padding(.bottom, max(safeArea.bottom, 16) + 8)
            }
            .padding(.horizontal, horizontal)
            .ignoresSafeArea(edges: [.top, .bottom])
        }
    }
    
    // MARK: Actions
    
    private func save() {
        if let onSaveTap = viewState.onSaveTap {
            savingId = currentId
            let started = currentId
            onSaveTap.invoke()
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.saveSpinnerTimeout) {
                if savingId == started { savingId = nil }
            }
        } else {
            // FreeLaunch off: the primary action opens the action sheet.
            ShowcaseMenuItems.firstButtonHandler(in: viewState.actionButton)?.invoke()
        }
    }
    
    private func toggleFavorite() {
        guard let preview = currentPreview else { return }
        let id = WallpaperShowcaseViewController.wallpaperId(of: preview)
        let newValue = !isFavorite
        preview.favorite.onClick.invoke()
        favoriteOverrides[id] = newValue
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

/// Round glass icon button for the viewer (✕, ♡, ⓘ).
private struct GlassCircleButton: View {
    let systemName: String
    let label: String
    var size: CGFloat = 44
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(SS.Palette.white)
                .frame(width: size, height: size)
                .glassBackground(cornerRadius: size / 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Reads handlers and labels out of the Kotlin `MenuItem` trees the view state still provides.
enum ShowcaseMenuItems {
    static func buttonHandlers(in item: MenuItem) -> [ViewEventHandler] {
        if let button = item as? MenuItem.MenuItemButton {
            return button.button.eventHandler.map { [$0] } ?? []
        }
        if let group = item as? MenuItem.MenuItemGroup {
            return group.menuItems.flatMap { buttonHandlers(in: $0) }
        }
        return []
    }
    
    static func firstButtonHandler(in item: MenuItem) -> ViewEventHandler? {
        buttonHandlers(in: item).first
    }
    
    /// The viewer's action items are [favourite, share]; nil if that shape changes.
    static func shareHandler(in item: MenuItem) -> ViewEventHandler? {
        let handlers = buttonHandlers(in: item)
        return handlers.count == 2 ? handlers[1] : nil
    }
    
    static func firstLabel(in item: MenuItem) -> String? {
        if let label = item as? MenuItem.MenuItemLabel {
            let string = label.text.string
            return string.isEmpty ? nil : string
        }
        if let group = item as? MenuItem.MenuItemGroup {
            for child in group.menuItems {
                if let found = firstLabel(in: child) { return found }
            }
        }
        return nil
    }
}
