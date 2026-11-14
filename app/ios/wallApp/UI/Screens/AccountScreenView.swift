//
//  AccountScreenView.swift
//  WallApp
//
//  Account details (pushed from the Account tab): serif title, signed-in profile,
//  notification / privacy / newsletter settings, then Sign out and Delete account.
//

import WallApp
import SwiftUI

struct AccountScreenView: View {
    let viewState: AccountViewState
    let theme: Theme
    let render: RenderIos
    
    /// A block of settings that sit together in one card.
    private enum Block {
        case card([SettingViewState])
        case single(SettingViewState)
    }
    
    var body: some View {
        let statusBarHeight = render.windowFrame.statusBarHeight.toCGFloat()
        let (blocks, signOut, deleteAccount) = split(viewState.settings)
        
        ZStack(alignment: .topLeading) {
            SS.Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: statusBarHeight + 8)
                    if let back = viewState.toolbarViewState.navigationIcon as? MenuItem.MenuItemIcon {
                        Button { back.onClick?.invoke() } label: {
                            Image(systemName: "chevron.backward")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(SS.Palette.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark))
                                .overlay(Circle().fill(SS.Palette.glass))
                                .overlay(Circle().strokeBorder(SS.Palette.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Back")
                    }
                    
                    Text("Account")
                        .font(SS.Typo.display(34))
                        .foregroundStyle(SS.Palette.ink)
                        .padding(.top, 16)
                        .accessibilityAddTraits(.isHeader)
                    
                    if let profileImage = viewState.profileImage {
                        AccountHeaderView(
                            render: render,
                            theme: theme,
                            profileImage: profileImage,
                            email: viewState.email,
                            displayName: viewState.displayName
                        )
                        .padding(.top, 20)
                    }
                    
                    ForEach(blocks.indices, id: \.self) { index in
                        switch blocks[index] {
                        case .card(let items):
                            SSListCard {
                                ForEach(items.indices, id: \.self) { i in
                                    settingRow(items[i])
                                }
                            }
                            .padding(.top, 20)
                        case .single(let item):
                            SSSettingItemView(setting: item, theme: theme, render: render)
                                .padding(.top, 20)
                        }
                    }
                    
                    if signOut != nil || deleteAccount != nil {
                        VStack(spacing: 8) {
                            if let signOut {
                                Button(signOut.title.string) { signOut.onClick?.invoke() }
                                    .buttonStyle(PillButtonStyle(kind: .glass, fullWidth: true))
                            }
                            if let deleteAccount {
                                Button(deleteAccount.title.string) { deleteAccount.onClick?.invoke() }
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color(uiColor: .systemRed))
                                    .padding(.vertical, 12)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.top, 28)
                    }
                    
                    SSVersionFooter()
                        .padding(.top, 28)
                    Spacer().frame(height: 48)
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
    }
    
    @ViewBuilder
    private func settingRow(_ setting: SettingViewState) -> some View {
        switch onEnum(of: setting) {
        case .switch(let item):
            SSSwitchRow(viewState: item)
        case .detail(let item):
            SSRow(title: item.title.string, subtitle: item.summary?.string, chevron: item.onClick != nil) {
                item.onClick?.invoke()
            }
        default:
            EmptyView()
        }
    }
    
    /// Groups the shared settings into cards, and pulls Sign out / Delete account out as buttons.
    private func split(_ settings: [SettingViewState]) -> ([Block], SettingViewState.Detail?, SettingViewState.Detail?) {
        var blocks: [Block] = []
        var current: [SettingViewState] = []
        var signOut: SettingViewState.Detail?
        var deleteAccount: SettingViewState.Detail?
        
        func flush() {
            if !current.isEmpty { blocks.append(.card(current)) }
            current = []
        }
        
        for setting in settings {
            switch onEnum(of: setting) {
            case .switch:
                current.append(setting)
            case .detail(let detail):
                // Matched by title: both come from the shared account view state.
                let title = detail.title.string.lowercased()
                if title.contains("delete") {
                    deleteAccount = detail
                } else if title.contains("sign out") {
                    signOut = detail
                } else {
                    current.append(setting)
                }
            case .spacer, .divider:
                flush()
            case .heading, .footer, .itemPreviewRowViewState, .viewStateWrapper, .switchMutable:
                flush()
                blocks.append(.single(setting))
            }
        }
        flush()
        return (blocks, signOut, deleteAccount)
    }
}

struct AccountHeaderView: View {
    let render: RenderIos
    let theme: Theme
    let profileImage: ProfileImageViewState
    let email: StyledText?
    let displayName: StyledText?
    
    var body: some View {
        HStack(spacing: 14) {
            ProfileImageView(
                render: render,
                theme: theme,
                profileImage: profileImage,
                imageSize: profileImage.imageViewSpec.size.toCGFloat(),
                eventHandler: profileImage.eventHandler,
                outlineColor: SS.Palette.hairline
            )
            VStack(alignment: .leading, spacing: 3) {
                if let displayName {
                    Text(displayName.string).font(SS.Typo.display(20)).foregroundStyle(SS.Palette.ink)
                }
                if let email {
                    Text(email.string).font(SS.Typo.body(14)).foregroundStyle(SS.Palette.ink2)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
