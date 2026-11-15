// Owner: S3
//
//  SavedToast.swift
//  "✓ Saved to Photos · How to set it" / "Couldn't save. Try again." toast.
//
//  - `SavedToastCenter` listens to `ActiveWallpaperDownloadManager.saveResults` (Kotlin) once for
//    the whole app and turns results into toasts. Saves that arrive within 1.5 s of each other
//    (Download All) collapse into one "Saved N photos" toast. `PermissionDenied` is not toasted:
//    the app already shows its own permission screen for it.
//  - `SavedToastHost` is the app-level mount point. It puts the toast in its own pass-through
//    window above everything (pushes, sheets), so it shows from the viewer and from Download All
//    on the collection screen alike. Mounting it more than once is harmless.
//  - `SavedToast` is the glass capsule itself.
//

import Combine
import SwiftUI
import UIKit
import WallApp

// MARK: - Model

struct SavedToastModel: Equatable {
    enum Kind: Equatable {
        /// `count` photos saved in one burst.
        case saved(count: Int)
        case failed
    }

    let kind: Kind
    /// Bumped on every new result so a repeat of the same text still restarts the timer.
    let serial: Int

    var message: String {
        switch kind {
        case .saved(let count):
            return count > 1 ? "Saved \(count) photos" : "Saved to Photos"
        case .failed:
            return "Couldn't save. Try again."
        }
    }

    var showsHowTo: Bool {
        if case .saved = kind { return true }
        return false
    }
}

// MARK: - Center (subscription + burst collapsing)

@MainActor
final class SavedToastCenter: ObservableObject {

    static let shared = SavedToastCenter()

    /// Saves closer together than this collapse into one toast.
    static let burstWindow: TimeInterval = 1.5
    /// How long a toast stays up.
    static let visibleDuration: TimeInterval = 4

    @Published private(set) var toast: SavedToastModel?
    /// Last result's wallpaper id (any kind, including PermissionDenied), for "saving…" UI.
    @Published private(set) var lastResultId: (id: String, serial: Int)?

    private var started = false
    private var serial = 0
    private var burstCount = 0
    private var lastSavedAt: Date?
    private var hideWork: DispatchWorkItem?

    private init() {}

    /// Starts listening (idempotent). Must run before a save starts: `saveResults` has no replay.
    func start() {
        guard !started else { return }
        guard let manager = Self.resolveManager() else {
            Log.e("[SavedToast] ActiveWallpaperDownloadManager not found in DI; toast disabled")
            return
        }
        started = true
        Task { @MainActor [weak self] in
            for await result in manager.saveResults {
                self?.handle(result)
            }
        }
    }

    func handle(_ result: SaveResult) {
        serial += 1
        lastResultId = (result.wallpaperId, serial)
        switch onEnum(of: result) {
        case .saved:
            let now = Date()
            if let last = lastSavedAt, now.timeIntervalSince(last) <= Self.burstWindow,
               case .saved = toast?.kind {
                burstCount += 1
            } else {
                burstCount = 1
            }
            lastSavedAt = now
            show(SavedToastModel(kind: .saved(count: burstCount), serial: serial))
        case .failed:
            burstCount = 0
            lastSavedAt = nil
            show(SavedToastModel(kind: .failed, serial: serial))
        case .permissionDenied:
            // The app's own "Allow Photos access" screen handles this (ruling R9).
            break
        }
    }

    func dismiss() {
        hideWork?.cancel()
        hideWork = nil
        toast = nil
    }

    private func show(_ model: SavedToastModel) {
        toast = model
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.toast = nil }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.visibleDuration, execute: work)
    }

    /// The app-wide `ActiveWallpaperDownloadManager` singleton from Koin.
    /// (`InteropModulesIos` has no accessor for it; this looks it up in the Koin registry.)
    private static func resolveManager() -> ActiveWallpaperDownloadManager? {
        let typeName = "wallapp.wallpaper.download.ActiveWallpaperDownloadManager"
        let koin = InteropModulesIos.shared.getKoin()
        let context = Koin_coreInstanceContext(
            logger: koin.logger,
            scope: koin.scopeRegistry.rootScope,
            parameters: nil
        )
        for (key, factory) in koin.instanceRegistry.instances {
            let primary = factory.beanDefinition.primaryType.qualifiedName
            guard key.hasPrefix(typeName + ":") || primary == typeName else { continue }
            if let manager = factory.get(context: context) as? ActiveWallpaperDownloadManager {
                return manager
            }
        }
        return nil
    }
}

// MARK: - Toast view

struct SavedToast: View {
    let model: SavedToastModel
    var onHowTo: () -> Void = {}
    var onDismiss: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            if model.showsHowTo {
                SwiftUI.Text("✓")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(SS.Palette.success)
                    .accessibilityHidden(true)
            }
            SwiftUI.Text(model.message)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(SS.Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            if model.showsHowTo {
                Button(action: onHowTo) {
                    SwiftUI.Text("How to set it")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(SS.Palette.sky)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows how to set the photo as your wallpaper")
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, model.showsHowTo ? 16 : 18)
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .glassBackground(cornerRadius: 24, tint: SS.Palette.toast)
        .contentShape(Capsule())
        .onTapGesture(perform: onDismiss)
        .accessibilityElement(children: .contain)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Host (app-level mount)

/// Mount once near the app root (e.g. `.background(SavedToastHost())`). Zero-size; it starts the
/// listener and installs the overlay window that shows the toast above every screen and sheet.
struct SavedToastHost: View {
    init() {}

    var body: some View {
        SwiftUI.Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onAppear {
                SavedToastCenter.shared.start()
                SavedToastOverlay.shared.install()
            }
    }
}

// MARK: - Overlay window

/// Owns the pass-through window and slides the toast in and out.
@MainActor
final class SavedToastOverlay {

    static let shared = SavedToastOverlay()

    private var window: SavedToastWindow?
    private var hosting: UIHostingController<SavedToastContainer>?
    private var subscription: Any?

    private init() {}

    func install() {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) ??
                UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }

        let window = SavedToastWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        let root = SavedToastRootViewController()
        window.rootViewController = root

        let hosting = UIHostingController(rootView: SavedToastContainer(center: .shared))
        hosting.view.backgroundColor = .clear
        hosting.sizingOptions = [.intrinsicContentSize]
        root.addChild(hosting)
        root.view.addSubview(hosting.view)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: root.view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            hosting.view.trailingAnchor.constraint(equalTo: root.view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            hosting.view.topAnchor.constraint(equalTo: root.view.safeAreaLayoutGuide.topAnchor, constant: 6),
        ])
        hosting.didMove(toParent: root)
        hosting.view.alpha = 0
        window.toastView = hosting.view
        window.isHidden = true

        self.window = window
        self.hosting = hosting

        subscription = SavedToastCenter.shared.$toast
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] model in self?.update(model) }
    }

    private var isShowing = false

    private func update(_ model: SavedToastModel?) {
        guard let window, let view = hosting?.view else { return }
        let reduceMotion = SS.Motion.reduceMotion
        let offscreen = CGAffineTransform(translationX: 0, y: -(view.bounds.height + 80))

        if model != nil {
            guard !isShowing else { return } // content already updated in place (newest replaces)
            isShowing = true
            window.isHidden = false
            view.layoutIfNeeded()
            view.transform = reduceMotion ? .identity : CGAffineTransform(translationX: 0, y: -(view.bounds.height + 80))
            view.alpha = 0
            UIView.animate(
                withDuration: reduceMotion ? SS.Motion.fadeDuration : SS.Motion.springResponse,
                delay: 0,
                usingSpringWithDamping: reduceMotion ? 1 : SS.Motion.springDamping,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction, .beginFromCurrentState]
            ) {
                view.transform = .identity
                view.alpha = 1
            }
            UIAccessibility.post(notification: .announcement, argument: model?.message)
        } else {
            guard isShowing else { return }
            isShowing = false
            UIView.animate(
                withDuration: reduceMotion ? SS.Motion.fadeDuration : SS.Motion.springResponse,
                delay: 0,
                usingSpringWithDamping: 1,
                initialSpringVelocity: 0,
                options: [.beginFromCurrentState]
            ) {
                if !reduceMotion { view.transform = offscreen }
                view.alpha = 0
            } completion: { [weak self] _ in
                guard let self, !self.isShowing else { return }
                window.isHidden = true
            }
        }
    }
}

/// Hosting root: keeps the last shown toast while it slides out.
struct SavedToastContainer: View {
    @ObservedObject var center: SavedToastCenter
    @State private var lastModel: SavedToastModel?

    var body: some View {
        Group {
            if let model = center.toast ?? lastModel {
                SavedToast(
                    model: model,
                    onHowTo: {
                        center.dismiss()
                        HowToSetSheet.present()
                    },
                    onDismiss: { center.dismiss() }
                )
                .animation(SS.Motion.fade, value: model.message)
            } else {
                SwiftUI.Color.clear.frame(height: 48)
            }
        }
        .onChange(of: center.toast) { model in
            if let model { lastModel = model }
        }
    }
}

/// Window that only takes touches on the toast itself; everything else falls through.
final class SavedToastWindow: UIWindow {
    weak var toastView: UIView?

    /// Never take key-window status: a tap on the toast would otherwise make this window key, and
    /// `topViewController()` (which starts from the key window) would then present the
    /// How-to-set sheet inside this overlay, which hides itself as the toast slides away.
    override var canBecomeKey: Bool { false }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let toastView, toastView.alpha > 0.01, !toastView.isHidden else { return nil }
        let local = toastView.convert(point, from: self)
        guard toastView.bounds.contains(local) else { return nil }
        return super.hitTest(point, with: event)
    }
}

/// Clear root that leaves status-bar decisions to the app's own window.
final class SavedToastRootViewController: UIViewController {
    private var appTopController: UIViewController? {
        UIApplication.shared.topViewController()
    }

    override func loadView() {
        let view = UIView()
        view.backgroundColor = .clear
        self.view = view
    }

    override var prefersStatusBarHidden: Bool {
        appTopController?.prefersStatusBarHidden ?? false
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        appTopController?.preferredStatusBarStyle ?? .lightContent
    }
}
