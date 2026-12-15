//
// Copyright (c) Nathan Tannar
//

#if os(iOS)

import UIKit
import SwiftUI
import Engine

@available(iOS 14.0, *)
open class ViewControllerTransition: UIPercentDrivenInteractiveTransition, UIViewControllerAnimatedTransitioning {

    public let isPresenting: Bool
    public var animation: Animation?
    private var animator: UIViewPropertyAnimator?

    open var isInterruptible: Bool {
        wantsInteractiveStart || (animation?.delay ?? 0) == 0
    }

    public init(
        isPresenting: Bool,
        animation: Animation?
    ) {
        self.isPresenting = isPresenting
        self.animation = animation
        super.init()
    }

    // MARK: - UIViewControllerAnimatedTransitioning

    open override func startInteractiveTransition(
        _ transitionContext: UIViewControllerContextTransitioning
    ) {
        super.startInteractiveTransition(transitionContext)
        if let presenting = transitionContext.viewController(forKey: isPresenting ? .to : .from) {
            presenting.transitionReaderAnimation = animation
        }
    }

    open func transitionDuration(
        using transitionContext: UIViewControllerContextTransitioning?
    ) -> TimeInterval {
        guard transitionContext?.isAnimated == true else { return 0 }
        return animation?.duration(defaultDuration: 0.35) ?? 0.35
    }

    public func animateTransition(
        using transitionContext: UIViewControllerContextTransitioning
    ) {
        let animator = makeTransitionAnimatorIfNeeded(using: transitionContext)

        if transitionContext.isAnimated {
            if let delay = animation?.delay, delay > 0 {
                animator.startAnimation(afterDelay: delay)
            } else {
                animator.startAnimation()
            }
        } else {
            complete(true)
        }
    }

    open func animatedStarted(
        transitionContext: UIViewControllerContextTransitioning
    ) {
    }

    open func animationEnded(
        _ transitionCompleted: Bool
    ) {
        animator = nil
    }

    public func interruptibleAnimator(
        using transitionContext: UIViewControllerContextTransitioning
    ) -> UIViewImplicitlyAnimating {
        let animator = makeTransitionAnimatorIfNeeded(using: transitionContext)
        return animator
    }

    open override func pause() {
        let fractionComplete = animator?.isRunning == true ? animator?.fractionComplete : nil
        super.pause()
        if isInterruptible, animator?.isRunning == true {
            animator?.pauseAnimation()
        }
        if let fractionComplete, fractionComplete != percentComplete {
            update(fractionComplete)
        }
    }

    open override func update(_ percentComplete: CGFloat) {
        super.update(percentComplete)
        if isInterruptible, animator?.fractionComplete != percentComplete {
            animator?.fractionComplete = percentComplete
        }
    }

    open override func finish() {
        super.finish()
        if isInterruptible, animator?.isRunning == false {
            if animator?.fractionComplete == 1, animator?.state == .active {
                animator?.stopAnimation(false)
                animator?.finishAnimation(at: .end)
            } else {
                animator?.continueAnimation(withTimingParameters: timingCurve, durationFactor: completionSpeed)
            }
        }
    }

    open override func cancel() {
        super.cancel()
        if isInterruptible, animator?.isRunning == false {
            if animator?.fractionComplete == 0, animator?.state == .active {
                animator?.stopAnimation(false)
                animator?.finishAnimation(at: .start)
            } else {
                animator?.isReversed = true
                animator?.continueAnimation(withTimingParameters: timingCurve, durationFactor: completionSpeed)
            }
        }
    }

    open func complete() {
        guard let animator else { return }
        // UIKit throws if a non-interruptible animator is paused or stopped,
        // so let it run to its natural end instead.
        guard animator.isInterruptible else {
            if animator.state == .inactive {
                animator.startAnimation()
            }
            return
        }
        animator.pauseAnimation()
        animator.continueAnimation(withTimingParameters: timingCurve, durationFactor: 1 - animator.fractionComplete)
    }

    open func complete(_ didComplete: Bool) {
        guard let animator else { return }
        // UIKit throws if a non-interruptible animator is paused or stopped. It can only
        // be made interruptible while inactive; once running it must finish on its own.
        if !animator.isInterruptible {
            guard animator.state == .inactive else { return }
            animator.isInterruptible = true
        }
        // `finishAnimation` requires a stopped animator, and `stopAnimation` is a no-op when inactive
        if animator.state == .inactive {
            animator.pauseAnimation()
        }
        if animator.state == .active {
            animator.stopAnimation(false)
        }
        animator.finishAnimation(at: didComplete ? .end : .start)
    }

    open override func responds(to aSelector: Selector!) -> Bool {
        let responds = super.responds(to: aSelector)
        if responds, aSelector == #selector(interruptibleAnimator(using:)) {
            return MainActor.assumeIsolated { isInterruptible }
        }
        return responds
    }

    private func makeTransitionAnimatorIfNeeded(
        using transitionContext: UIViewControllerContextTransitioning
    ) -> UIViewPropertyAnimator {
        if let animator = animator {
            return animator
        }
        let animator = UIViewPropertyAnimator(
            animation: animation,
            defaultCompletionCurve: completionCurve
        )
        animator.isManualHitTestingEnabled = true
        animator.isInterruptible = isInterruptible
        // This must be set before configuring, as view layout can sometimes trigger re-entry
        self.animator = animator
        // Prevent any implicit animations when configuring starting configuration
        UIView.performWithoutAnimation {
            _configureTransitionAnimator(using: transitionContext, animator: animator)
        }
        animatedStarted(transitionContext: transitionContext)
        return animator
    }

    open func _configureTransitionAnimator(
        using transitionContext: UIViewControllerContextTransitioning,
        animator: UIViewPropertyAnimator
    ) {
        configureTransitionAnimator(using: transitionContext, animator: animator)
    }

    public func configureTransitionReaderCoordinator(
        presented: UIViewController,
        presentedView: UIView,
        presentedFrame: inout CGRect
    ) {
        guard isPresenting, let presentationController = presented.presentationController else { return }
        (presented as? AnyHostingController)?.render()

        guard
            let transitionReaderCoordinator = presented.transitionReaderCoordinator
        else {
            return
        }

        transitionReaderCoordinator.update(isPresented: true)

        if presentationController.presentedViewController.preferredContentSize != .zero {
            presentationController.presentedViewController.preferredContentSize = .zero
        }

        presentedView.setNeedsLayout()
        presentedView.layoutIfNeeded()

        presentedFrame = presentationController.frameOfPresentedViewInContainerView

        transitionReaderCoordinator.update(isPresented: false)
        presentedView.setNeedsLayout()
        presentedView.layoutIfNeeded()
    }

    open func configureTransitionAnimator(
        using transitionContext: UIViewControllerContextTransitioning,
        animator: UIViewPropertyAnimator
    ) {

        guard
            let presented = transitionContext.viewController(forKey: isPresenting ? .to : .from),
            let presenting = transitionContext.viewController(forKey: isPresenting ? .from : .to),
            let presentedView = transitionContext.view(forKey: isPresenting ? .to : .from) ?? presented.view,
            let presentingView = transitionContext.view(forKey: isPresenting ? .from : .to) ?? presenting.view
        else {
            transitionContext.completeTransition(false)
            return
        }

        let isPresenting = isPresenting
        if isPresenting {
            var presentedFrame = transitionContext.finalFrame(for: presented)
            if presentedView.superview == nil {
                transitionContext.containerView.addSubview(presentedView)
            }
            presentedView.frame = presentedFrame
            presentedView.layoutIfNeeded()
            presentedFrame = presentedView.frame

            configureTransitionReaderCoordinator(
                presented: presented,
                presentedView: presentedView,
                presentedFrame: &presentedFrame
            )
        } else {
            if presentingView.superview == nil {
                transitionContext.containerView.insertSubview(presentingView, at: 0)
                presentingView.frame = transitionContext.finalFrame(for: presenting)
                presentingView.layoutIfNeeded()
            }
            presentedView.layoutIfNeeded()
        }
        if isPresenting {
            presentedView.alpha = 0
        }
        animator.addAnimations {
            presentedView.alpha = isPresenting ? 1 : 0
        }
        animator.addCompletion { animatingPosition in
            presentedView.alpha = 1
            switch animatingPosition {
            case .end:
                transitionContext.completeTransition(true)
            default:
                transitionContext.completeTransition(false)
            }
        }
    }
}

extension UIPercentDrivenInteractiveTransition {

    public func endInteractiveTransition() {
        completionSpeed = 1
        timingCurve = nil
        completionCurve = .linear
    }
}

extension UIViewControllerContextTransitioning {

    func presentationController(isPresenting: Bool) -> UIPresentationController? {
        viewController(forKey: isPresenting ? .to : .from)?._presentationController
    }
}

#endif
