//
//  ProfileScreenView.swift
//  WallApp
//
//  Account tab (redesign fix B): serif "Account" title, a sign-in card (or the
//  signed-in profile), the app icon row, and the About list. Everything is
//  drawn from the shared feed view states, restyled with the StillScenes kit.
//

import Foundation
import SwiftUI
import WallApp

struct ProfileScreenView: View {
    let viewModel: ProfileViewModel
    @State var theme: Theme = InteropModulesIos.shared.themeManager.theme.value
    let render: RenderIos
    let navBarOffsetController: ScrollOffsetController
    var systemTheme: SystemThemeIos { return InteropModulesIos.shared.systemTheme }
    @State var viewState: ProfileViewState? = nil
    @Environment(\.colorScheme) var colorScheme
    
    @EnvironmentObject var router: Router
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            SS.Palette.bg
            if let viewState {
                AppScreenView(
                    viewState: viewState,
                    theme: theme,
                    render: render,
                    backgroundColor: SS.Palette.bg
                )
                .frame(maxHeight: .infinity)
            } else {
                EmptyView()
            }
        }
        .ignoresSafeArea(.all, edges: .all)
        .task {
            for await viewState in viewModel.viewState {
                self.viewState = viewState
            }
        }.task {
            let themeManager = InteropModulesIos.shared.themeManager
            for await theme in themeManager.theme {
                self.theme = theme
            }
        }
        .onAppear {
            router.screenAppeared(ScreenArgument.ProfileScreenArgument())
        }
        
    }
}

struct ProfileTabView: View {
    let viewState: ProfileViewState
    let theme: Theme
    let render: RenderIos
    
    var body: some View {
        switch onEnum(of: viewState) {
        case .data(let data):
            AccountTabContent(
                viewState: data.feedViewState,
                theme: theme,
                render: render
            )
            .frame(maxHeight: .infinity)
        default: EmptyView()
        }
    }
}

// MARK: - Account tab

/// What the Account tab shows, sorted out of the shared feed's views.
private struct AccountTabModel {
    var overview: AccountOverviewViewState?
    var appIconRows: [SettingViewState.ItemPreviewRowViewState] = []
    /// Other preview rows (e.g. a theme picker, if one ever arrives): drawn with the old row view.
    var otherRows: [SettingViewState] = []
    var aboutExtras: [SettingViewState.Detail] = []
    var footerMessages: [String] = []

    init(feed: FeedViewState) {
        for view in feed.views {
            if let overview = view.viewState as? AccountOverviewViewState {
                self.overview = overview
            } else if let group = view.viewState as? SettingGroupViewState {
                for setting in group.settingViewStates { add(setting) }
            } else if let setting = view.viewState as? SettingViewState {
                add(setting)
            }
        }
    }

    private mutating func add(_ setting: SettingViewState) {
        switch onEnum(of: setting) {
        case .itemPreviewRowViewState(let row):
            let isAppIcon = row.itemPreviews.contains { $0.item is SettingAppIconViewState }
            if isAppIcon { appIconRows.append(row) } else { otherRows.append(setting) }
        case .detail(let detail):
            let title = detail.title.string.lowercased()
            // The About list below has its own Privacy / Terms rows with fixed stillscenes.app
            // links, and the version is shown at the bottom, so skip the shared copies.
            let isVersion = detail.onClick == nil && detail.summary != nil
            if isVersion || title.contains("privacy") || title.contains("terms") { return }
            #if !DEBUG
            // App Store builds never show Debug Settings, even for an account flagged as developer.
            if title.contains("debug") { return }
            #endif
            aboutExtras.append(detail)
        case .footer(let footer):
            footerMessages.append(contentsOf: footer.messages.map { $0.string })
        case .switch, .switchMutable, .viewStateWrapper:
            otherRows.append(setting)
        case .heading, .divider, .spacer:
            break // the screen supplies its own kickers and spacing
        }
    }
}

struct AccountTabContent: View {
    let viewState: FeedViewState
    let theme: Theme
    let render: RenderIos
    
    @State var offset: CGFloat = 0
    @State var maxY: CGFloat = 0
    @State var showHowTo = false
    
    @EnvironmentObject var navBarOffsetController: ScrollOffsetController
    /// `render.windowFrame.statusBarHeight` can read 0 here; the window inset is the real status bar height.
    @Environment(\.safeAreaInsets) private var windowSafeArea
    
    var body: some View {
        let model = AccountTabModel(feed: viewState)
        let header = viewState.toolbar as? ProfileHeaderViewState
        let statusBarHeight = render.windowFrame.statusBarHeight.toCGFloat()
        
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Account")
                        .font(SS.Typo.display(34))
                        .foregroundStyle(SS.Palette.ink)
                        .padding(.top, statusBarHeight + 16)
                        .accessibilityAddTraits(.isHeader)
                    
                    if let messageBar = header?.messageBar {
                        MessageBarView(render: render, theme: theme, viewState: messageBar)
                            .padding(.top, 12)
                    }
                    
                    if let overview = model.overview {
                        AccountCard(overview: overview, theme: theme, render: render)
                            .padding(.top, 18)
                    }
                    
                    ForEach(model.appIconRows.indices, id: \.self) { index in
                        KickerText("App icon").padding(.top, 28).padding(.bottom, 12)
                        SSAppIconRow(viewState: model.appIconRows[index], theme: theme)
                    }
                    ForEach(model.otherRows.indices, id: \.self) { index in
                        SSSettingItemView(setting: model.otherRows[index], theme: theme, render: render)
                            .padding(.top, 20)
                    }
                    
                    KickerText("About").padding(.top, 28).padding(.bottom, 12)
                    SSListCard {
                        SSLinkRow(title: "Photo credits", url: "https://stillscenes.app/")
                        SSLinkRow(title: "Privacy", url: "https://stillscenes.app/privacy/")
                        SSLinkRow(title: "Terms", url: "https://stillscenes.app/terms/")
                        SSRow(title: "How to set a wallpaper", chevron: true) { showHowTo = true }
                        ForEach(model.aboutExtras.indices, id: \.self) { index in
                            let detail = model.aboutExtras[index]
                            SSRow(title: detail.title.string, subtitle: detail.summary?.string, chevron: detail.onClick != nil) {
                                detail.onClick?.invoke()
                            }
                        }
                    }
                    
                    SSVersionFooter(messages: model.footerMessages)
                        .padding(.top, 28)
                    
                    // Clear the floating tab bar.
                    Spacer().frame(height: 120)
                }
                .padding(.horizontal, 20)
                .modifier(OffsetModifier(offset: $offset, maxY: $maxY))
            }
            .scrollIndicators(.hidden)
            .coordinateSpace(name: "scroll")
            // Status-bar scrim: content fades out under the clock instead of colliding with it.
            .overlay(alignment: .top) {
                LinearGradient(
                    stops: [
                        .init(color: SS.Palette.bg, location: 0),
                        .init(color: SS.Palette.bg, location: 0.6),
                        .init(color: SS.Palette.bg.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: max(statusBarHeight, windowSafeArea.top) + 20)
                .ignoresSafeArea(edges: .top) // overlays sit inside the safe area by default; pin to the screen top
                .allowsHitTesting(false)
            }
            .onChange(of: offset) { offset in
                navBarOffsetController.onScroll(offset: -offset, upperBound: maxY - proxy.size.height, autoScrollEnd: true)
            }
        }
        .sheet(isPresented: $showHowTo) {
            HowToSetSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }
}

/// Sign-in card (signed out) or the signed-in profile (taps through to the Account details).
struct AccountCard: View {
    let overview: AccountOverviewViewState
    let theme: Theme
    let render: RenderIos
    
    var body: some View {
        switch onEnum(of: overview) {
        case .signedOut(let state):
            SignInCard(state: state)
        case .signedIn(let state):
            SignedInCard(state: state, theme: theme, render: render)
        case .loading:
            EmptyView()
        }
    }
}

private struct SignInCard: View {
    let state: AccountOverviewViewState.SignedOut
    
    var body: some View {
        let apple = state.signInButtons.compactMap { $0 as? SignInButtonViewStateApple }.first
        let google = state.signInButtons.compactMap { $0 as? SignInButtonViewStateGoogle }.first
        VStack(alignment: .leading, spacing: 14) {
            Text("Sign in only to keep your favourites on all your devices. Everything else works without an account.")
                .font(SS.Typo.body(14))
                .foregroundStyle(SS.Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if let apple {
                Button("Continue with Apple") { apple.viewEventHandler.invoke() }
                    .buttonStyle(PillButtonStyle(kind: .primary, fullWidth: true))
            }
            if let google {
                Button("Continue with Google") { google.viewEventHandler.invoke() }
                    .buttonStyle(PillButtonStyle(kind: .glass, fullWidth: true))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SS.Palette.sheet, in: RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous).strokeBorder(SS.Palette.hairline, lineWidth: 1))
    }
}

private struct SignedInCard: View {
    let state: AccountOverviewViewState.SignedIn
    let theme: Theme
    let render: RenderIos
    
    var body: some View {
        let size = state.profileImage.imageViewSpec.size.toCGFloat()
        Button { state.onClick.invoke() } label: {
            HStack(spacing: 14) {
                ProfileImageView(
                    render: render,
                    theme: theme,
                    profileImage: state.profileImage,
                    imageSize: size,
                    eventHandler: nil,
                    outlineColor: SS.Palette.hairline
                )
                VStack(alignment: .leading, spacing: 3) {
                    if let name = state.displayName?.string {
                        Text(name).font(SS.Typo.display(20)).foregroundStyle(SS.Palette.ink)
                    }
                    if let email = state.email?.string {
                        Text(email).font(SS.Typo.body(14)).foregroundStyle(SS.Palette.ink2)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SS.Palette.ink3)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SS.Palette.sheet, in: RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous).strokeBorder(SS.Palette.hairline, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared Account-screen components (also used by AccountScreenView)

/// Rounded card that stacks rows with hairline dividers between them.
struct SSListCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    
    var body: some View {
        // Each row draws its own top hairline; the first coincides with the card border.
        VStack(spacing: 0) {
            content()
        }
        .background(SS.Palette.sheet, in: RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous).strokeBorder(SS.Palette.hairline, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: SS.Radius.card, style: .continuous))
    }
}

/// A tappable row: title (+ optional subtitle) on the left, chevron on the right.
struct SSRow: View {
    let title: String
    var subtitle: String? = nil
    var chevron: Bool = true
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(SS.Typo.body(15)).foregroundStyle(SS.Palette.ink)
                    if let subtitle {
                        Text(subtitle).font(SS.Typo.body(13)).foregroundStyle(SS.Palette.ink3)
                    }
                }
                Spacer(minLength: 8)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SS.Palette.ink3)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) {
            Rectangle().fill(SS.Palette.hairline).frame(height: 1)
        }
    }
}

/// A row that opens a web page in the system browser.
struct SSLinkRow: View {
    let title: String
    let url: String
    @Environment(\.openURL) private var openURL
    
    var body: some View {
        SSRow(title: title, chevron: true) {
            if let link = URL(string: url) { openURL(link) }
        }
    }
}

/// Toggle row for shared Switch settings.
struct SSSwitchRow: View {
    let viewState: SettingViewState.Switch
    
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(viewState.title.string).font(SS.Typo.body(15)).foregroundStyle(SS.Palette.ink)
                if let summary = viewState.summary?.string {
                    Text(summary).font(SS.Typo.body(13)).foregroundStyle(SS.Palette.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: Binding(
                get: { viewState.checked },
                set: { viewState.onCheckedChange(KotlinBoolean(bool: $0)) }
            ))
            .labelsHidden()
            .tint(SS.Palette.sky)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .overlay(alignment: .top) {
            Rectangle().fill(SS.Palette.hairline).frame(height: 1)
        }
    }
}

/// Renders any shared SettingViewState, restyled. Used for items that arrive from Kotlin
/// and have no dedicated design (so nothing silently disappears).
struct SSSettingItemView: View {
    let setting: SettingViewState
    let theme: Theme
    let render: RenderIos
    
    var body: some View {
        switch onEnum(of: setting) {
        case .switch(let item):
            SSListCard { SSSwitchRow(viewState: item) }
        case .detail(let item):
            SSListCard {
                SSRow(title: item.title.string, subtitle: item.summary?.string, chevron: item.onClick != nil) {
                    item.onClick?.invoke()
                }
            }
        case .itemPreviewRowViewState(let row):
            if row.itemPreviews.contains(where: { $0.item is SettingAppIconViewState }) {
                SSAppIconRow(viewState: row, theme: theme)
            } else {
                SettingItemPreviewRowView(
                    render: render, theme: theme, viewState: row,
                    padding: EdgeInsets()
                )
            }
        case .viewStateWrapper(let wrapper):
            RenderedView(render: render, theme: theme, view: CommonView(viewState: wrapper.viewState))
        case .heading(let item):
            KickerText(item.title.string)
        case .footer(let item):
            VStack(spacing: 4) {
                ForEach(item.messages.indices, id: \.self) { index in
                    Text(item.messages[index].string).font(SS.Typo.body(12)).foregroundStyle(SS.Palette.ink3)
                }
            }
            .frame(maxWidth: .infinity)
        case .divider, .spacer, .switchMutable:
            EmptyView()
        }
    }
}

/// Horizontal row of app icons; the selected one gets an accent ring.
struct SSAppIconRow: View {
    let viewState: SettingViewState.ItemPreviewRowViewState
    let theme: Theme
    
    private let iconSize: CGFloat = 56
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(viewState.itemPreviews.indices, id: \.self) { index in
                    let preview = viewState.itemPreviews[index]
                    if let icon = preview.item as? SettingAppIconViewState {
                        let selected = index == Int(viewState.currentIndex)
                        Button {
                            viewState.onSelectedChanged(KotlinInt(integerLiteral: index))
                        } label: {
                            SwiftUIImage(theme: theme, image: icon.wallAppIcon, width: iconSize, height: iconSize)
                                .frame(width: iconSize, height: iconSize)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .padding(4)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                                        .strokeBorder(selected ? SS.Palette.sky : Color.clear, lineWidth: 2)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .padding(.horizontal, -4)
    }
}

/// Version (and copyright) at the bottom of the screen.
struct SSVersionFooter: View {
    var messages: [String] = []
    
    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? "Version \(short)" : "Version \(short) (\(build))"
    }
    
    var body: some View {
        VStack(spacing: 4) {
            Text(versionText)
            ForEach(messages.indices, id: \.self) { index in
                Text(messages[index])
            }
        }
        .font(SS.Typo.body(12))
        .foregroundStyle(SS.Palette.ink3)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}
