// Owner: S5
//
//  AnimationUINavigationControllerDelegate.swift
//  Soft fades for UIKit navigation, and swipe-down-to-close for the full-screen viewer.
//

import UIKit
import ObjectiveC

class AnimationUINavigationControllerDelegate: NSObject, UINavigationControllerDelegate {

    private static var retainKey: UInt8 = 0

    /// Makes pushes / pops on `navigationController` cross-fade instead of slide.
    /// `UINavigationController.delegate` is weak, so the controller keeps this object alive
    /// (callers create it as a local and drop it — before, the fade never actually ran).
    func setFadeAnimation(_ navigationController: UINavigationController) {
        navigationController.delegate = self
        objc_setAssociatedObject(
            navigationController,
            &Self.retainKey,
            self,
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )
    }
}

extension AnimationUINavigationControllerDelegate {

    func navigationController(_ navigationController: UINavigationController,
                              animationControllerFor operation: UINavigationController.Operation,
                              from fromVC: UIViewController,
                              to toVC: UIViewController) -> UIViewControllerAnimatedTransitioning? {
        return FadeAnimator()
    }
}

/// Cross-fade between two screens (globals: fades 0.35–0.45 s). A fade is already
/// Reduce Motion-friendly, so it is used as is in both modes.
class FadeAnimator: NSObject, UIViewControllerAnimatedTransitioning {

    static let duration: TimeInterval = 0.35

    func transitionDuration(using transitionContext: UIViewControllerContextTransitioning?) -> TimeInterval {
        return Self.duration
    }

    func animateTransition(using transitionContext: UIViewControllerContextTransitioning) {
        guard
            let toViewController = transitionContext.viewController(forKey: .to)
        else {
            transitionContext.completeTransition(false)
            return
        }
        let fromView = transitionContext.view(forKey: .from)
        let toView = toViewController.view!
        toView.frame = transitionContext.finalFrame(for: toViewController)
        transitionContext.containerView.addSubview(toView)
        toView.alpha = 0

        let duration = self.transitionDuration(using: transitionContext)
        UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseOut], animations: {
            toView.alpha = 1
            fromView?.alpha = 0
        }, completion: { _ in
            let cancelled = transitionContext.transitionWasCancelled
            fromView?.alpha = 1
            if cancelled {
                toView.removeFromSuperview()
            }
            transitionContext.completeTransition(!cancelled)
        })
    }
}

/// Swipe down on the full-screen viewer to close it (replaces the page-sheet pull-down the
/// viewer had before it went full screen). Fires `onClose` once per gesture, as soon as the
/// drag is clearly downward; the close itself (shrink or fade) is `HeroTransition`'s job.
/// Horizontal paging inside the viewer keeps working: the pan only begins for downward drags.
final class SwipeDownToCloseGesture: NSObject, UIGestureRecognizerDelegate {

    /// Distance (pt) a slow drag must cover before closing.
    static let distanceThreshold: CGFloat = 60
    /// Speed (pt/s) that closes on release even if the drag was short.
    static let velocityThreshold: CGFloat = 700

    private let onClose: () -> Void
    private var hasFired = false
    private(set) var recognizer: UIPanGestureRecognizer!

    init(view: UIView, onClose: @escaping () -> Void) {
        self.onClose = onClose
        super.init()
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        recognizer = pan
    }

    @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
        let translation = pan.translation(in: pan.view)
        let velocity = pan.velocity(in: pan.view)
        switch pan.state {
        case .began:
            hasFired = false
        case .changed:
            if translation.y > Self.distanceThreshold && translation.y > abs(translation.x) * 1.5 {
                fire()
            }
        case .ended:
            if velocity.y > Self.velocityThreshold && translation.y > 10 && velocity.y > abs(velocity.x) * 1.5 {
                fire()
            }
        default:
            break
        }
    }

    private func fire() {
        guard !hasFired else { return }
        hasFired = true
        onClose()
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: pan.view)
        return velocity.y > 0 && velocity.y > abs(velocity.x)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
}
