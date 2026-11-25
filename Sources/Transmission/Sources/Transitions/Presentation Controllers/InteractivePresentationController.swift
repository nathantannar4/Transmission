//
// Copyright (c) Nathan Tannar
//

#if os(iOS)

import SwiftUI
import UIKit

public class InteractivePresentationPanGestureRecognizer: UIPanGestureRecognizer {

    public var edges: Edge.Set = .bottom
}

/// An interactive based presentation controller base class
@available(iOS 14.0, *)
open class InteractivePresentationController: PresentationController, UIGestureRecognizerDelegate {

    /// The edges the presented view can be interactively dismissed towards.
    open var edges: Edge.Set {
        get { panGesture.edges }
        set { panGesture.edges = newValue }
    }

    open var isInteractive: Bool = true

    public private(set) lazy var panGesture = InteractivePresentationPanGestureRecognizer(target: self, action: #selector(onPanGesture(_:)))
    private weak var trackingScrollView: UIScrollView?

    private var translationOffset: CGPoint = .zero
    private var lastTranslation: CGPoint = .zero
    var keyboardOffset: CGFloat = 0

    private weak var resignedFirstResponder: UIResponder?

    open var dismissalHapticsStyle: UIImpactFeedbackGenerator.FeedbackStyle?
    private var feedbackGenerator: UIImpactFeedbackGenerator?
    private var isDismissReady = false

    /// When true, custom view controller presentation animators should be set to want an interactive start
    open override var wantsInteractiveTransition: Bool {
        panGesture.isInteracting || (trackingScrollView?.panGestureRecognizer.isInteracting ?? false)
    }

    /// When true, dismissal of the presented view controller will be deferred until the pan gesture ends
    open var wantsInteractiveDismissal: Bool {
        if keyboardOffset > 0 {
            return panGesture.isEnabled
        }
        if prefersInteractiveDismissal {
            return panGesture.isEnabled
        }
        return false
    }

    public var prefersInteractiveDismissal: Bool = false

    public private(set) var isInteractivlyDismissing: Bool = false {
        didSet {
            layoutMargins = isInteractivlyDismissing ? presentedView?.directionalLayoutMargins : nil
            presentedView?.insetsLayoutMarginsFromSafeArea = !isInteractivlyDismissing
            presentedViewController.viewRespectsSystemMinimumLayoutMargins = !isInteractivlyDismissing
            presentedView?.directionalLayoutMargins = layoutMargins ?? .zero
        }
    }

    private var layoutMargins: NSDirectionalEdgeInsets?

    public var isKeyboardSessionActive: Bool {
        keyboardHeight > 0 || keyboardOffset > 0
    }

    open override var shouldAutoLayoutPresentedView: Bool {
        !isInteractivlyDismissing && super.shouldAutoLayoutPresentedView
    }

    public override init(
        presentedViewController: UIViewController,
        presenting presentingViewController: UIViewController?
    ) {
        super.init(presentedViewController: presentedViewController, presenting: presentingViewController)
    }

    open override func preferredDefaultAnimation() -> Animation? {
        guard panGesture.state == .ended else { return super.preferredDefaultAnimation() }
        let velocity = panGesture.velocity(in: panGesture.view)
        let frame = frameOfPresentedViewInContainerView
        let initialVelocityVector = CGVector(
            dx: abs(velocity.y) / max(frame.height, 1),
            dy: abs(velocity.x) / max(frame.width, 1)
        )
        let progressVector = CGVector(
            dx: presentedViewController.view.frame.width / frame.width,
            dy: presentedViewController.view.frame.height / frame.height
        )
        let initialVelocity = sqrt(pow(initialVelocityVector.dx, 2) + pow(initialVelocityVector.dy, 2))
        let progress = min(progressVector.dx, progressVector.dy)
        return Animation.interpolatingSpring(
            duration: 0.35 * progress,
            bounce: min(0.05 * initialVelocity, 0.15),
            initialVelocity: initialVelocity
        )
    }

    open override func attach(to transition: UIPercentDrivenInteractiveTransition) {
        super.attach(to: transition)
        if let transition = transition as? ViewControllerTransition {
            panGesture.isEnabled = transition.isInterruptible
        }
    }

    open override func presentationTransitionWillBegin() {
        super.presentationTransitionWillBegin()

        updatePresentedViewAdditionalSafeAreaInsets()

        if transition == nil {
            panGesture.isEnabled = false
        }
        panGesture.delegate = self
        panGesture.allowedScrollTypesMask = .all
        presentedView?.addGestureRecognizer(panGesture)
    }

    open override func presentationTransitionDidEnd(_ completed: Bool) {
        super.presentationTransitionDidEnd(completed)

        if #available(iOS 18.0, *), presentedViewController.preferredTransition != nil {
            panGesture.isEnabled = false
        } else {
            panGesture.isEnabled = completed
        }
    }

    open override func dismissalTransitionWillBegin() {
        super.dismissalTransitionWillBegin()

        updatePresentedViewAdditionalSafeAreaInsets()
    }

    open override func dismissalTransitionDidEnd(_ completed: Bool) {
        super.dismissalTransitionDidEnd(completed)
        dismissalDidEnd()
        isInteractivlyDismissing = false
    }

    open func dismissalTransitionShouldBegin(
        translation: CGPoint,
        delta: CGPoint,
        velocity: CGPoint
    ) -> Bool {
        if edges.contains(.bottom), translation.y > 0 || (translation.y == 0 && velocity.y > 0) {
            return abs(delta.y) >= abs(delta.x)
        }
        if edges.contains(.top), translation.y < 0 || (translation.y == 0 && velocity.y < 0) {
            return abs(delta.y) >= abs(delta.x)
        }
        if edges.contains(.leading), translation.x < 0 || (translation.x == 0 && velocity.x < 0) {
            return abs(delta.x) >= abs(delta.y)
        }
        if edges.contains(.trailing), translation.x > 0 || (translation.x == 0 && velocity.x > 0) {
            return abs(delta.x) >= abs(delta.y)
        }
        return false
    }

    open func dismissalTransitionShouldCancel(
        translation: CGPoint,
        delta: CGPoint
    ) -> Bool {
        if edges.contains(.bottom), translation.y >= 0 {
            return false
        }
        if edges.contains(.top), translation.y <= 0 {
            return false
        }
        if edges.contains(.leading), translation.x <= 0 {
            return false
        }
        if edges.contains(.trailing), translation.x >= 0 {
            return false
        }
        return true
    }

    open func dismissalTransitionDidCancel() {

    }

    open func presentedViewTransform(for translation: CGPoint) -> CGAffineTransform {
        let dy = frictionCurve(translation.y)
        return CGAffineTransform(translationX: 0, y: dy)
    }

    open func transformPresentedView(transform: CGAffineTransform) {
        let scale = traitCollection.displayScale
        var frame = frameOfPresentedViewInContainerView.applying(transform)
        frame.origin.x = frame.origin.x.rounded(scale: scale)
        frame.origin.y = frame.origin.y.rounded(scale: scale)
        frame.size.width = frame.size.width.rounded(scale: scale)
        frame.size.height = frame.size.height.rounded(scale: scale)
        layoutPresentedView(frame: frame)
    }

    open func presentedViewAdditionalSafeAreaInsets() -> UIEdgeInsets {
        // SwiftUI automatically reduces safe area during a view transform,
        // which causes layout changes. Add back the difference so it stays
        // consistent.
        guard let presentedView, presentedView.frame != .zero, panGesture.isInteracting else { return .zero }
        let frameOfPresentedViewInContainerView = frameOfPresentedViewInContainerView
        let frame = presentedViewController.view.frame
        let safeAreaInsets = containerView?.safeAreaInsets ?? .zero
        let scale = traitCollection.displayScale
        let dyTop = (frame.origin.y - frameOfPresentedViewInContainerView.origin.y)
            .rounded(scale: scale)
        let dyBottom = (-dyTop + frameOfPresentedViewInContainerView.size.height - frame.size.height)
            .rounded(scale: scale)
        let overlapsTopSafeArea = frameOfPresentedViewInContainerView.origin.y <= safeAreaInsets.top
        let overlapsBottomSafeArea = (containerView?.frame.height ?? 0) - frameOfPresentedViewInContainerView.maxY <= safeAreaInsets.bottom
        let additionalSafeAreaInsets = UIEdgeInsets(
            top: overlapsTopSafeArea ? max(0, min(dyTop, safeAreaInsets.top)) : 0,
            left: 0,
            bottom: overlapsBottomSafeArea ? max(0, min(dyBottom, safeAreaInsets.bottom)) : 0,
            right: 0
        )
        return additionalSafeAreaInsets
    }

    open func updatePresentedViewAdditionalSafeAreaInsets() {
        let additionalSafeAreaInsets = presentedViewAdditionalSafeAreaInsets()
        if presentedViewController.additionalSafeAreaInsets != additionalSafeAreaInsets {
            presentedViewController.additionalSafeAreaInsets = additionalSafeAreaInsets
        }
    }

    open override func layoutPresentedView(frame: CGRect) {
        super.layoutPresentedView(frame: frame)
        updatePresentedViewAdditionalSafeAreaInsets()
    }

    open override func keyboardHeightDidChange() {
        super.keyboardHeightDidChange()
        if keyboardHeight == 0, transition == nil {
            keyboardOffset = 0
        }
    }

    @objc
    private func didTapBackground() {
        let shouldDismiss = delegate?.presentationControllerShouldDismiss?(self) ?? true
        if shouldDismiss {
            presentedViewController.dismiss(animated: true)
        }
    }

    @objc
    private func onPanGesture(_ gestureRecognizer: UIPanGestureRecognizer) {
        guard let presentedView else { return }
        let scrollView = gestureRecognizer.view as? UIScrollView ?? trackingScrollView

        if gestureRecognizer.state == .began,
            presentedViewController.isBeingPresented || presentedViewController.isBeingDismissed,
            let frame = presentedView.layer.presentation()?.frame
        {
            let frameOfPresentedView = frameOfPresentedViewInContainerView
            var origin = frame.origin
            origin.y -= frameOfPresentedView.minY
            origin.x -= frameOfPresentedView.minX
            gestureRecognizer.setTranslation(origin, in: containerView)

            if let resignedFirstResponder {
                resignedFirstResponder.resignFirstResponder()
            }
        }

        let gestureTranslation = gestureRecognizer.translation(in: presentedView)
        let delta = CGPoint(
            x: gestureTranslation.x - lastTranslation.x,
            y: gestureTranslation.y - lastTranslation.y
        )
        lastTranslation = gestureTranslation
        var translation = CGPoint(
            x: gestureTranslation.x - translationOffset.x,
            y: gestureTranslation.y - translationOffset.y
        )

        func shouldDismiss() -> Bool {
            let shouldDismiss = delegate?.presentationControllerShouldDismiss?(self) ?? true
            return shouldDismiss
        }

        if let transition {
            let isFinished = {
                if presentedViewController.isBeingPresented {
                    return transition.percentComplete >= 1
                }
                if presentedViewController.isBeingDismissed {
                    return transition.percentComplete == 0
                }
                return true
            }()
            if isFinished {
                let shouldCancel = dismissalTransitionShouldCancel(
                    translation: translation,
                    delta: delta
                )
                if shouldCancel {
                    transition.cancel()
                    self.transition = nil
                    transitionAlongsidePresentation(progress: 1)
                }
            }
        }

        if let transition, let containerViewFrame = containerView?.frame {
            let frameOfPresentedView = frameOfPresentedViewInContainerView
            var percentage: CGFloat = 0
            if edges.contains(.top) {
                if let scrollView {
                    translation.y += max(0, scrollView.contentSize.height + scrollView.adjustedContentInset.top - scrollView.bounds.height)
                }
                let dy = frameOfPresentedView.maxY - keyboardOffset
                percentage = max(percentage, -translation.y / dy)
            }
            if edges.contains(.bottom) {
                let dy = containerViewFrame.height - frameOfPresentedView.minY + keyboardOffset
                percentage = max(percentage, translation.y / dy)
            }
            if edges.contains(.leading) {
                if let scrollView {
                    translation.x += max(0, scrollView.contentSize.width + scrollView.adjustedContentInset.left - scrollView.bounds.width)
                }
                let dx = frameOfPresentedView.maxX
                percentage = max(percentage, -translation.x / dx)
            }
            if edges.contains(.trailing) {
                let dx = containerViewFrame.width - frameOfPresentedView.minX
                percentage = max(percentage, translation.x / dx)
            }
            if edges.isEmpty {
                guard frameOfPresentedViewInContainerView == containerView?.bounds else { return }
                percentage = max(percentage, translation.y / frameOfPresentedView.height)
            }
            percentage = max(0, min(percentage, 1))
            if presentedViewController.isBeingPresented {
                percentage = 1 - percentage
            }

            let velocity = gestureRecognizer.velocity(in: presentedView)

            switch gestureRecognizer.state {
            case .began, .changed:
                if let scrollView {
                    if edges.contains(.top), translation.y < 0 {
                        scrollView.contentOffset.y = max(-scrollView.adjustedContentInset.top, scrollView.contentSize.height + scrollView.adjustedContentInset.top - scrollView.frame.height)
                    }

                    if edges.contains(.bottom), translation.y > 0 {
                        scrollView.contentOffset.y = -scrollView.adjustedContentInset.top
                    }

                    if edges.contains(.leading), translation.x < 0 {
                        scrollView.contentOffset.x = max(-scrollView.adjustedContentInset.left, scrollView.contentSize.width + scrollView.adjustedContentInset.left - scrollView.frame.width)
                    }

                    if edges.contains(.trailing), translation.x > 0 {
                        scrollView.contentOffset.x = -scrollView.adjustedContentInset.right
                    }

                    var translation = scrollView.panGestureRecognizer.translation(in: scrollView)
                    if edges.contains(.top) || edges.contains(.bottom) {
                        translation.y = 0
                    }
                    if edges.contains(.leading) || edges.contains(.trailing) {
                        translation.x = 0
                    }
                    scrollView.panGestureRecognizer.setTranslation(translation, in: scrollView)
                }
                transition.pause()
                if percentage >= 1, presentedViewController.isBeingPresented, gestureRecognizer.state == .changed {
                    transition.finish()
                    self.transition = nil
                } else {
                    transition.update(percentage)
                }
                triggerHapticsIfNeeded(panGesture: gestureRecognizer, isActivationThresholdSatisfied: percentage >= 0.5)
                if presentedViewController.isBeingPresented {
                    transitionAlongsidePresentation(progress: percentage)
                } else {
                    transitionAlongsidePresentation(progress: 1 - percentage)
                }

            case .ended, .cancelled, .failed:
                // Dismiss if:
                // - Drag over 50% and not moving up
                // - Large enough down vector
                var shouldFinish = false
                let isPresenting = presentedViewController.isBeingPresented
                if isPresenting, !shouldDismiss() {
                    shouldFinish = true
                }
                let targetVelocity = isPresenting ? CGPoint(x: -velocity.x, y: -velocity.y) : velocity
                if gestureRecognizer.state == .ended, !shouldFinish {
                    let targetVelocityThreshold: CGFloat = isPresenting ? 100 : 0
                    if edges.contains(.top), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.y < targetVelocityThreshold) || (percentage > 0 && targetVelocity.y <= -800)
                    }
                    if edges.contains(.bottom), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.y > -targetVelocityThreshold) || (percentage > 0 && targetVelocity.y >= 800)
                    }
                    if edges.contains(.leading), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.x < targetVelocityThreshold) || (percentage > 0 && targetVelocity.x <= -800)
                    }
                    if edges.contains(.trailing), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.x > -targetVelocityThreshold) || (percentage > 0 && targetVelocity.x >= 800)
                    }
                }
                let delta = CGSize(
                    width: percentage * (presentedViewController.view.frame.origin.x - frameOfPresentedView.origin.x),
                    height: percentage * (presentedViewController.view.frame.origin.y - frameOfPresentedView.origin.y)
                )
                var dx = delta.width >= 1 ? velocity.x / delta.width : 0
                if dx < 0 {
                    dx = max(dx, -30)
                } else {
                    dx = min(dx, 30)
                }
                var dy = delta.height >= 1 ? velocity.y / delta.height : 0
                if dy < 0 {
                    dy = max(dy, -30)
                } else {
                    dy = min(dy, 30)
                }
                let initialVelocity = CGVector(
                    dx: dx,
                    dy: dy
                )
                // `completionSpeed` handling seems to differ across iOS version
                if #available(iOS 18.0, *) {
                    var completionSpeed = shouldFinish ? 1 - percentage : percentage
                    if abs(velocity.x) >= 4000 || abs(velocity.y) >= 4000 {
                        completionSpeed = 1
                    }
                    transition.completionSpeed = completionSpeed
                }
                let dampingRatio = shouldFinish ? 1 : 0.84
                transition.timingCurve = UISpringTimingParameters(
                    dampingRatio: dampingRatio,
                    initialVelocity: initialVelocity
                )
                if shouldFinish {
                    transition.finish()
                    self.transition = nil
                } else {
                    transition.cancel()
                    if let resignedFirstResponder, translation.y < presentedView.bounds.height / 2 {
                        resignedFirstResponder.becomeFirstResponder()
                    } else if resignedFirstResponder != nil {
                        dismissalDidEnd()
                        let frame = frameOfPresentedViewInContainerView
                        presentedViewController.transitionCoordinator?.animate { [weak self] _ in
                            self?.layoutPresentedView(frame: frame)
                        }
                    }
                }
                panGestureDidEnd()

            default:
                break
            }
        } else if !presentedViewController.isBeingDismissed {
            func dismissKeyboard() -> Bool {
                #if !targetEnvironment(macCatalyst)
                let didResign: Bool
                if keyboardHeight > 0 {
                    if let firstResponder = UIResponder._current {
                        let keyboardHeight = keyboardHeight
                        didResign = firstResponder.resignFirstResponder()
                        if didResign {
                            resignedFirstResponder = firstResponder
                        }
                        let offset = keyboardOverlapInContainerView(
                            of: frameOfPresentedViewInContainerView,
                            keyboardHeight: keyboardHeight
                        )
                        keyboardOffset = offset
                    } else {
                        didResign = true
                    }
                } else {
                    didResign = true
                }
                return didResign
                #else
                return true
                #endif
            }

            let isScrollViewAtTop = scrollView.map({
                isAtTop(scrollView: $0, delta: delta, translation: translation)
            }) ?? true
            let gestureVelocity = gestureRecognizer.velocity(in: presentedView)

            switch gestureRecognizer.state {
            case .began, .changed:
                if isScrollViewAtTop,
                    !wantsInteractiveDismissal,
                    panGestureDismissalShouldBegin(translation: translation, delta: delta, velocity: gestureVelocity),
                    shouldDismiss(),
                    dismissKeyboard()
                {
                    if let scrollView {
                        let contentOffset = CGPoint(
                            x: edges.contains(.leading) ? -scrollView.adjustedContentInset.left : scrollView.contentOffset.x,
                            y: edges.contains(.top) ? -scrollView.adjustedContentInset.top : scrollView.contentOffset.y
                        )
                        scrollView.contentOffset = contentOffset
                        var translation = scrollView.panGestureRecognizer.translation(in: scrollView)
                        if edges.contains(.top) || edges.contains(.bottom) {
                            translation.y = 0
                        }
                        if edges.contains(.leading) || edges.contains(.trailing) {
                            translation.x = 0
                        }
                        scrollView.panGestureRecognizer.setTranslation(translation, in: scrollView)
                        panGesture.setTranslation(.zero, in: presentedView)
                        lastTranslation = .zero
                    }
                    if gestureRecognizer.state != .began {
                        transformPresentedView(transform: .identity)
                    }
                    presentedViewController.dismiss(animated: true)
                } else if isScrollViewAtTop || trackingScrollView?.isTracking == false {
                    if prefersInteractiveDismissal {
                        guard dismissKeyboard() else { return }
                    }
                    if wantsInteractiveDismissal, let scrollView = trackingScrollView {
                        scrollView.isScrollEnabled = false
                        scrollView.isScrollEnabled = true
                        let showsVerticalScrollIndicator = scrollView.showsVerticalScrollIndicator
                        scrollView.showsVerticalScrollIndicator = false
                        scrollView.showsVerticalScrollIndicator = showsVerticalScrollIndicator
                        let showsHorizontalScrollIndicator = scrollView.showsHorizontalScrollIndicator
                        scrollView.showsHorizontalScrollIndicator = false
                        scrollView.showsHorizontalScrollIndicator = showsHorizontalScrollIndicator
                        trackingScrollView = nil
                    }
                    if trackingScrollView?.panGestureRecognizer.isInteracting != true {
                        isInteractivlyDismissing = true
                        let transform = presentedViewTransform(for: translation)
                        transformPresentedView(transform: transform)
                        transformPresentedView(transform: transform) // Invoke twice for safe area double pass
                    }
                    let isActivationThresholdSatisfied = dismissalTransitionShouldBegin(
                        translation: translation,
                        delta: delta,
                        velocity: .zero
                    )
                    triggerHapticsIfNeeded(panGesture: gestureRecognizer, isActivationThresholdSatisfied: isActivationThresholdSatisfied)
                }

            case .ended, .cancelled, .failed:
                let canDismiss: Bool = {
                    var shouldFinish = false
                    let targetVelocityThreshold: CGFloat = 100
                    let targetVelocity = gestureVelocity
                    let percentage = presentedView.frame.origin.y / presentedView.bounds.height
                    if edges.contains(.top), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.y < targetVelocityThreshold) || (percentage > 0 && targetVelocity.y <= -800)
                    }
                    if edges.contains(.bottom), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.y > -targetVelocityThreshold) || (percentage > 0 && targetVelocity.y >= 800)
                    }
                    if edges.contains(.leading), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.x < targetVelocityThreshold) || (percentage > 0 && targetVelocity.x <= -800)
                    }
                    if edges.contains(.trailing), !shouldFinish {
                        shouldFinish = (percentage >= 0.5 && targetVelocity.x > -targetVelocityThreshold) || (percentage > 0 && targetVelocity.x >= 800)
                    }
                    return shouldFinish
                }()
                if wantsInteractiveDismissal,
                    isScrollViewAtTop,
                    canDismiss,
                    shouldDismiss()
                {
                    panGestureDidEnd()
                    presentedViewController.dismiss(animated: true)
                } else {
                    if translation.y < presentedView.bounds.height / 2 {
                        resignedFirstResponder?.becomeFirstResponder()
                    }
                    panGestureDidEnd()
                    UIView.animate(
                        withDuration: 0.35,
                        delay: 0,
                        usingSpringWithDamping: 0.84,
                        initialSpringVelocity: 0,
                        options: [
                            .beginFromCurrentState,
                            .allowUserInteraction,
                        ]
                    ) {
                        self.updatePresentedViewAdditionalSafeAreaInsets()
                        self.transformPresentedView(transform: .identity)
                        self.presentedView?.layoutIfNeeded()
                    } completion: { _ in
                        self.isInteractivlyDismissing = false
                        self.layoutPresentedView(frame: self.frameOfPresentedViewInContainerView)
                        self.delegate?.presentationControllerDidAttemptToDismiss?(self)
                    }
                }

            default:
                transformPresentedView(transform: .identity)
                panGestureDidEnd()
                isInteractivlyDismissing = false
            }
        } else {
            panGesture.setTranslation(.zero, in: presentedView)
            lastTranslation = .zero
        }
    }

    private func panGestureDismissalShouldBegin(
        translation: CGPoint,
        delta: CGPoint,
        velocity: CGPoint
    ) -> Bool {
        let shouldBegin = dismissalTransitionShouldBegin(translation: translation, delta: delta, velocity: velocity)
        if prefersInteractiveDismissal, shouldBegin {
            return panGesture.state != .began && panGesture.state != .changed
        }
        return shouldBegin
    }

    private func panGestureDidEnd() {
        translationOffset = .zero
        lastTranslation = .zero
        trackingScrollView = nil
        isDismissReady = false
        if transition == nil {
            dismissalDidEnd()
        }
    }

    private func dismissalDidEnd() {
        keyboardOffset = 0
        resignedFirstResponder = nil
        feedbackGenerator = nil
    }

    private func triggerHapticsIfNeeded(
        panGesture: UIPanGestureRecognizer,
        isActivationThresholdSatisfied: Bool
    ) {
        switch panGesture.state {
        case .ended, .cancelled:
            isDismissReady = false
            feedbackGenerator = nil
        default:
            guard
                let hapticsStyle = dismissalHapticsStyle,
                let view = panGesture.view
            else {
                return
            }
            func impactOccurred(
                intensity: CGFloat,
                location: @autoclosure () -> CGPoint
            ) {
                if #available(iOS 17.5, *) {
                    feedbackGenerator?.impactOccurred(intensity: intensity, at: location())
                } else {
                    feedbackGenerator?.impactOccurred(intensity: intensity)
                }
            }

            if feedbackGenerator == nil {
                let feedbackGenerator: UIImpactFeedbackGenerator
                if #available(iOS 17.5, *) {
                    feedbackGenerator = UIImpactFeedbackGenerator(style: hapticsStyle, view: view)
                } else {
                    feedbackGenerator = UIImpactFeedbackGenerator(style: hapticsStyle)
                }
                feedbackGenerator.prepare()
                self.feedbackGenerator = feedbackGenerator
            } else if !isDismissReady, isActivationThresholdSatisfied {
                isDismissReady = true
                impactOccurred(intensity: 1, location: panGesture.location(in: view))
            } else if isDismissReady, !isActivationThresholdSatisfied
            {
                impactOccurred(intensity: 0.5, location: panGesture.location(in: view))
                isDismissReady = false
            }
        }
    }

    private func isSimultaneousWithPanGesture(
        scrollView: UIScrollView
    ) -> Bool {
        let frame = scrollView.frame
        let size = scrollView.contentSize
        let canScrollVertically = size.height > frame.size.height
        let canScrollHorizontally = size.width > frame.size.width

        if canScrollVertically, edges.contains(.top) || edges.contains(.bottom) {
            return true
        }
        if canScrollHorizontally, edges.contains(.leading) || edges.contains(.trailing) {
            return true
        }
        return false
    }

    private func isAtTop(
        scrollView: UIScrollView,
        delta: CGPoint,
        translation: CGPoint
    ) -> Bool {
        let frame = scrollView.frame
        let size = scrollView.contentSize
        let canScrollVertically = size.height > frame.size.height
        let canScrollHorizontally = size.width > frame.size.width

        let isAtVerticalTop = {
            if edges.contains(.top) || edges.contains(.bottom) {
                if canScrollHorizontally && !canScrollVertically {
                    return true
                }

                let dy = scrollView.contentOffset.y - delta.y
                if edges.contains(.bottom), (dy + scrollView.adjustedContentInset.top) <= 0 {
                    return true
                } else if edges.contains(.top) {
                    return (dy - scrollView.adjustedContentInset.bottom) >= size.height - frame.height
                }
                return false
            }
            return true
        }()

        let isAtHorizontalTop = {
            if edges.contains(.leading) || edges.contains(.trailing) {
                if canScrollVertically && !canScrollHorizontally {
                    return true
                }

                let dx = scrollView.contentOffset.x - delta.x
                if edges.contains(.trailing), (dx + scrollView.adjustedContentInset.left) <= 0 {
                    return true
                } else if edges.contains(.leading) {
                    return (dx - scrollView.adjustedContentInset.right) >= size.width - frame.width
                }
                return false
            }
            return true
        }()

        if isAtHorizontalTop, edges.contains(.top) || edges.contains(.bottom) {
            return isAtVerticalTop || (abs(translation.x) > abs(translation.y))
        }
        if isAtVerticalTop, edges.contains(.leading) || edges.contains(.trailing) {
            return isAtHorizontalTop || (abs(translation.y) > abs(translation.x))
        }
        return isAtVerticalTop && isAtHorizontalTop
    }

    // MARK: - UIGestureRecognizerDelegate

    open func gestureRecognizerShouldBegin(
        _ gestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard gestureRecognizer == panGesture else { return true }
        return isInteractive
    }

    open func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard gestureRecognizer == panGesture else { return false }
        if otherGestureRecognizer.isZoomDismissGesture {
            return false
        }
        if trackingScrollView == nil,
            otherGestureRecognizer.state != .failed,
            otherGestureRecognizer.state != .cancelled,
            let scrollView = otherGestureRecognizer.view as? UIScrollView
        {
            let isSimultaneousWithTransition = otherGestureRecognizer
                .isSimultaneousWithTransition(horizontal: !edges.intersection(.horizontal).isEmpty, vertical: !edges.intersection(.vertical).isEmpty)
            guard isSimultaneousWithTransition else {
                // Cancel
                gestureRecognizer.isEnabled = false; gestureRecognizer.isEnabled = true
                return true
            }
            if isSimultaneousWithPanGesture(scrollView: scrollView) || edges.contains(.bottom) {
                trackingScrollView = scrollView
                translationOffset = scrollView.contentOffset
                if edges.contains(.bottom) || edges.contains(.top) {
                    translationOffset.y += scrollView.adjustedContentInset.top
                } else if edges.contains(.top) {
                    translationOffset.y -= scrollView.adjustedContentInset.bottom
                }
                if edges.contains(.leading) || edges.contains(.trailing) {
                    translationOffset.x += scrollView.adjustedContentInset.left
                } else if edges.contains(.trailing) {
                    translationOffset.x += scrollView.adjustedContentInset.right
                }
                return true
            }
            return false
        }
        if otherGestureRecognizer.isSwiftUIGestureRecognizer {
            return true
        }
        return trackingScrollView != nil
    }

    open func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        // Return true means gestureRecognizer will fail if otherGestureRecognizer succeeds
        guard gestureRecognizer == panGesture else { return false }
        if otherGestureRecognizer is UIScreenEdgePanGestureRecognizer || otherGestureRecognizer is UILongPressGestureRecognizer {
            return true
        }
        if otherGestureRecognizer.isSwiftUIGestureRecognizer {
            if otherGestureRecognizer.state != .began, !otherGestureRecognizer.isSwiftSimultaneousUIResponderGestureRecognizer {
                return false
            }
            return true
        }
        // Pinch is excluded since it stays .possible with a single touch, which would block the pan
        if otherGestureRecognizer.isZoomDismissPanGesture || otherGestureRecognizer.isZoomDismissEdgeGesture {
            return true
        }
        if otherGestureRecognizer.isFlexInteractionGesture {
            return false
        }
        if otherGestureRecognizer.isSystemGateGesture {
            return true
        }
        let isSimultaneousWithTransition = otherGestureRecognizer
            .isSimultaneousWithTransition(horizontal: !edges.intersection(.horizontal).isEmpty, vertical: !edges.intersection(.vertical).isEmpty)
        if !isSimultaneousWithTransition {
            return true
        }
        return false
    }

    open func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        // Return true means otherGestureRecognizer will fail if gestureRecognizer succeeds
        guard gestureRecognizer == panGesture else { return false }
        if otherGestureRecognizer.isFlexInteractionGesture || otherGestureRecognizer.isSystemGateGesture {
            return false
        }
        return false
    }
}

#endif
