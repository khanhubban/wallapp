//
//  LoadingViewController.swift
//  WallApp
//
//  UIKit host for the loading state: the StillScenes mark (LaunchMarkView) fading in on the
//  page background, instead of the placeholder diamond Lottie.
//

import WallApp
import SwiftUI
import UIKit

class LoadingViewController: UIViewController {
    let theme: Theme
    let render: RenderIos
    let imageSize: CGFloat = 72

    init(theme: Theme, render: RenderIos) {
        self.theme = theme
        self.render = render
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        Log.d("[LoadingInvestigate] LoadingViewController: viewDidLoad")
        super.viewDidLoad()
        setupViews()
    }

    private func setupViews() {
        view.backgroundColor = UIColor.ss.bg

        let host = UIHostingController(rootView: LaunchMarkView(size: imageSize))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
    }
}
