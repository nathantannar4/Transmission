//
// Copyright (c) Nathan Tannar
//

#if os(iOS)

import UIKit
import SwiftUI
import Engine

#if targetEnvironment(macCatalyst)
@available(iOS 15.0, *)
open class SheetPresentationController: InteractivePresentationController {

    public var detent: SheetPresentationLinkTransition.Detent = .large {
        didSet {
            dimmingView.isHidden = largestUndimmedDetentIdentifier == detent.identifier
        }
    }

    var selected: Binding<SheetPresentationLinkTransition.Detent.Identifier?>?
    var largestUndimmedDetentIdentifier: SheetPresentationLinkTransition.Detent.Identifier? {
        didSet {
            dimmingView.isHidden = largestUndimmedDetentIdentifier == detent.identifier
        }
    }

    public var preferredCornerRadius: CornerRadiusOptions.RoundedRectangle?

    private var prevPresentationController: SheetPresentationController? {
        presentingViewController._presentationController as? SheetPresentationController
    }

    private var depth = 0 {
        didSet {
            layoutPresentedView(frame: frameOfPresentedViewInContainerView)
            dimmingView.alpha = depth > 0 ? 0 : 1
        }
    }

    private func push() {
        prevPresentationController?.depth += 1
        prevPresentationController?.prevPresentationController?.depth += 1
    }

    private func pop() {
        prevPresentationController?.depth -= 1
        prevPresentationController?.prevPresentationController?.depth -= 1
    }

    open override var frameOfPresentedViewInContainerView: CGRect {
        let frame = super.frameOfPresentedViewInContainerView.inset(by: containerView?.safeAreaInsets ?? .zero)
        let isPinnedToEdges = frame.size.height > (1.5 * frame.size.width)
        let targetRect: CGRect = {
            if isPinnedToEdges {
                let height = (frame.size.height * 0.95).rounded(.up)
                return CGRect(
                    x: frame.origin.x,
                    y: frame.origin.y + (frame.size.height - height),
                    width: frame.size.width,
                    height: height
                )
            } else {
                let width = (frame.size.width * 0.85).rounded(.up)
                let height = (frame.size.height * 0.85).rounded(.up)
                return CGRect(
                    x: frame.origin.x + (frame.size.width - width) / 2,
                    y: frame.origin.y + (frame.size.height - height) / 2,
                    width: width,
                    height: height
                )
            }
        }()
        switch detent.identifier {
        case .large:
            return targetRect

        case .medium:
            let height = (frame.size.height / 2).rounded(.up)
            return CGRect(
                x: targetRect.origin.x,
                y: isPinnedToEdges ? targetRect.maxY - height : targetRect.origin.y + (targetRect.size.height - height) / 2,
                width: targetRect.width,
                height: height
            )

        case .ideal:
            let targetHeight = presentedViewController.view.idealHeight(for: targetRect.width)

            return CGRect(
                x: targetRect.origin.x,
                y: isPinnedToEdges ? targetRect.maxY - targetHeight : targetRect.origin.y + (targetRect.size.height - targetHeight) / 2,
                width: targetRect.width,
                height: targetHeight
            )

        default:
            let height: CGFloat
            if let constant = detent.height {
                height = min(constant, targetRect.size.height)
            } else if let resolution = detent.resolution {
                height = resolution(
                    .init(
                        containerTraitCollection: traitCollection,
                        maximumDetentValue: targetRect.size.height,
                        idealDetentValue: { [weak presentedViewController] in
                            guard let presentedViewController else { return 0 }
                            let targetHeight = presentedViewController.view.idealHeight(for: targetRect.width)
                            return targetHeight
                        }
                    )
                ) ?? targetRect.size.height
            } else {
                return targetRect
            }
            return CGRect(
                x: targetRect.origin.x,
                y: isPinnedToEdges ? targetRect.maxY - height : targetRect.origin.y + (targetRect.size.height - height) / 2,
                width: targetRect.width,
                height: height
            )
        }
    }

    public override init(
        presentedViewController: UIViewController,
        presenting presentingViewController: UIViewController?
    ) {
        super.init(presentedViewController: presentedViewController, presenting: presentingViewController)
        presentedViewShadow = .minimal
    }

    open override func presentationTransitionWillBegin() {
        super.presentationTransitionWillBegin()

        selected?.wrappedValue = detent.identifier

        if let presentedView {
            let toCornerRadius = preferredCornerRadius ?? .screen(prefersContainerConcentric: false)
            toCornerRadius.setCornerRadius(to: presentedView)
        }

        if let transitionCoordinator = presentedViewController.transitionCoordinator {
            transitionCoordinator.animate(alongsideTransition: { [unowned self] _ in
                self.push()
            }, completion: { [unowned self] ctx in
                if ctx.isCancelled {
                    self.pop()
                }
            })
        }
    }

    open override func presentationTransitionDidEnd(_ completed: Bool) {
        super.presentationTransitionDidEnd(completed)

        if !completed {
            selected?.wrappedValue = nil
        }
    }

    open override func dismissalTransitionWillBegin() {
        super.dismissalTransitionWillBegin()

        if let transitionCoordinator = presentedViewController.transitionCoordinator {
            transitionCoordinator.animate(alongsideTransition: { [unowned self] _ in
                self.pop()
            }, completion: { [unowned self] ctx in
                if ctx.isCancelled {
                    self.push()
                }
            })
        }
    }

    open override func dismissalTransitionDidEnd(_ completed: Bool) {
        super.dismissalTransitionDidEnd(completed)

        if completed {
            selected?.wrappedValue = nil
        }
    }

    open override func containerViewDidLayoutSubviews() {
        super.containerViewDidLayoutSubviews()

        if let presentedView = presentedView {
            let isPinnedToEdges = presentedView.frame.size.height > (1.5 * presentedView.frame.size.width)
            presentedView.layer.maskedCorners = isPinnedToEdges
                ? [.layerMinXMinYCorner, .layerMaxXMinYCorner]
                : [.layerMinXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMinYCorner, .layerMaxXMaxYCorner]
        }
    }

    open override func layoutPresentedView(frame: CGRect) {
        presentedView?.transform = .identity
        super.layoutPresentedView(frame: frame)
        if depth > 0 {
            let scale: CGFloat = pow(0.92, CGFloat(depth))
            presentedView?.transform = CGAffineTransform(scaleX: scale, y: scale)
                .translatedBy(x: 0, y: (frame.height * -0.08))
        } else {
            presentedView?.transform = .identity
        }
    }
}

#else

@available(iOS 15.0, *)
open class SheetPresentationController: UISheetPresentationController, PercentDrivenInteractivePresentationController, UIGestureRecognizerDelegate {

    public var preferredCornerRadiusOptions: CornerRadiusOptions.RoundedRectangle? {
        didSet {
            guard preferredCornerRadiusOptions != oldValue else { return }
            updateCornerRadius()
        }
    }

    public var preferredBackgroundColor: UIColor? {
        didSet {
            guard preferredBackgroundColor != oldValue else { return }
            updateBackground(didChangeBackgroundColor: true, didChangeGlassEffect: false)
        }
    }

    public var preferredGlassEffect: GlassEffect? {
        didSet {
            guard preferredGlassEffect != oldValue else { return }
            updateBackground(didChangeBackgroundColor: false, didChangeGlassEffect: true)
        }
    }

    public var isPanToDismissGestureEnabled: Bool = true {
        didSet {
            guard isPanToDismissGestureEnabled != oldValue else { return }
            updatePanGesture()
        }
    }

    @available(iOS 26.0, *)
    public var prefersSheetInset: Bool {
        get { !disableSolariumInsets }
        set { disableSolariumInsets = !newValue }
    }

    public var shouldAdjustDetentsForKeyboard: Bool {
        get { shouldAdjustDetentsToAvoidKeyboard }
        set { shouldAdjustDetentsToAvoidKeyboard = newValue }
    }

    open override var selectedDetentIdentifier: UISheetPresentationController.Detent.Identifier? {
        get {
            return super.selectedDetentIdentifier
        }
        set {
            if isKeyboardAdjustedLargeDetent {
                _selectedDetent = newValue
            } else {
                super.selectedDetentIdentifier = newValue
            }
        }
    }

    open override var detents: [UISheetPresentationController.Detent] {
        get {
            return super.detents
        }
        set {
            if isKeyboardAdjustedLargeDetent {
                _detents = newValue
            } else {
                super.detents = newValue
            }
        }
    }

    private var _detents: [UISheetPresentationController.Detent] = []
    private var _selectedDetent: UISheetPresentationController.Detent.Identifier?

    /// The interactive transition driving the presentation or dismissal animation
    public weak var transition: UIPercentDrivenInteractiveTransition?

    private weak var resignedFirstResponder: UIResponder?

    private var isKeyboardAdjustedLargeDetent = false
    private var panGestureDelegateProxy: UIGestureRecognizerDelegateProxy?

    public override init(
        presentedViewController: UIViewController,
        presenting presentingViewController: UIViewController?
    ) {
        super.init(
            presentedViewController: presentedViewController,
            presenting: presentingViewController
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    open func attach(to transition: UIPercentDrivenInteractiveTransition) {
        transition.wantsInteractiveStart = transition.wantsInteractiveStart && isDragging
        self.transition = transition

        interactionController = transition
    }

    open override func presentationTransitionWillBegin() {
        super.presentationTransitionWillBegin()
        updatePanGesture()
        updateBackgroundColors(didChangeBackgroundColor: false)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onKeyboardChange(_:)),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onKeyboardChange(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onKeyboardChange(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    open override func presentationTransitionDidEnd(_ completed: Bool) {
        super.presentationTransitionDidEnd(completed)

        if completed {
            updatePanGesture()
            presentedViewController.fixSwiftUIHitTesting()
            fixTransitionHitTesting()
            panGesture?.addTarget(self, action: #selector(didPan(_:)))
            updateContentScrollView()
        } else {
            delegate?.presentationControllerDidDismiss?(self)
        }
    }

    open override func dismissalTransitionWillBegin() {
        super.dismissalTransitionWillBegin()
        delegate?.presentationControllerWillDismiss?(self)

        // Fix dismissal animation
        if #available(iOS 26.0, *), isDragging, let transitionCoordinator = presentedViewController.transitionCoordinator, transitionCoordinator.isInteractive {
            transitionCoordinator.notifyWhenInteractionChanges { [weak self] ctx in
                guard let self, !ctx.isCancelled else { return }
                presentedView?.transform.ty = 0
            }
        }
    }

    open override func dismissalTransitionDidEnd(_ completed: Bool) {
        super.dismissalTransitionDidEnd(completed)

        if completed {
            delegate?.presentationControllerDidDismiss?(self)

            NotificationCenter.default.removeObserver(
                self,
                name: UIResponder.keyboardWillShowNotification,
                object: nil
            )
            NotificationCenter.default.removeObserver(
                self,
                name: UIResponder.keyboardWillChangeFrameNotification,
                object: nil
            )
            NotificationCenter.default.removeObserver(
                self,
                name: UIResponder.keyboardWillHideNotification,
                object: nil
            )
        } else {
            delegate?.presentationControllerDidAttemptToDismiss?(self)
            presentedViewController.fixSwiftUIHitTesting()
        }
    }

    open override func containerViewWillLayoutSubviews() {
        super.containerViewWillLayoutSubviews()
        #if XCODE_27
        if #available(iOS 27.0, *), let containerView {
            // For centering relative to the presenting view layout margins
            let anchorView: UIView? = {
                guard
                    traitCollection.horizontalSizeClass == .regular,
                    containerView.safeAreaInsets.left != containerView.safeAreaInsets.right
                else {
                    return nil
                }
                switch preferredPlacement {
                case .automatic:
                    if sourceView != nil {
                        return nil
                    }
                case .center:
                    break
                case .leading, .trailing:
                    return nil
                @unknown default:
                    return nil
                }
                var ancestorPresentationController = presentingViewController._presentationController
                if let next = ancestorPresentationController {
                    if next.presentationStyle == .fullScreen || next.presentationStyle == .overFullScreen {
                        return next.presentedView
                    }
                    ancestorPresentationController = next.presentingViewController._presentationController
                }
                return nil
            }()
            var insets = UIEdgeInsets()
            if let anchorView {
                insets.left = anchorView.layoutMargins.left
                insets.right = anchorView.layoutMargins.right
            }
            let oldValue = minimumInsets
            if oldValue != insets {
                UIView.performWithoutAnimation {
                    minimumInsets = insets
                }
            }
        }
        #endif

        // Fix presentation animation
        if #available(iOS 26.0, *),
            transition == nil,
            presentedViewController.isBeingPresented,
            let presentedView,
            presentedView.transform != .identity,
            presentedView.transform.tx == 0
        {
            let dx = (1 - presentedView.transform.a) * presentedView.bounds.width / 2
            presentedView.transform = presentedView.transform.translatedBy(x: dx, y: 0)
        }
    }

    private func fixTransitionHitTesting() {
        // Fix hit testing when stray CAAnimations are left over
        guard let containerView else { return }
        var view = presentedViewController.view
        while let v = view, v != containerView {
            v.layer.removeAllAnimations()
            view = v.superview
        }
        while let v = containerView.hitTest(CGPoint(x: containerView.frame.minX, y: containerView.frame.midY), with: nil), v.layer.animationKeys()?.isEmpty == false {
            v.layer.removeAllAnimations()
        }
    }

    private func updateCornerRadius() {
        preferredCornerRadius = preferredCornerRadiusOptions?.cornerRadii.uniformCornerRadius
    }

    private func updateBackgroundColors(didChangeBackgroundColor: Bool) {
        if preferredBackgroundColor?.isTranslucent == true || (didChangeBackgroundColor && preferredBackgroundColor == nil) {
            let shadowColor = preferredBackgroundColor?.cgColor ?? CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
            dimmingView?.layer.shadowColor = shadowColor
            dropShadowView?.layer.shadowColor = shadowColor
        }
    }

    private func updateBackground(didChangeBackgroundColor: Bool, didChangeGlassEffect: Bool) {
        updateBackgroundColors(didChangeBackgroundColor: didChangeBackgroundColor)
        #if XCODE_26
        if #available(iOS 26.0, *), didChangeGlassEffect || (didChangeBackgroundColor && preferredGlassEffect == nil) {
            var largeBackground: Any?
            let hasTranslucentBackground = preferredBackgroundColor?.isTranslucent == true
            if hasTranslucentBackground {
                largeBackground = UIColor.clear
            }
            var background = largeBackground
            let supportsGlassEffect = UIGlassEffect.responds(to: #selector(UIGlassEffect.init(style:)))
            if supportsGlassEffect, let preferredGlassEffect {
                let effect = UIGlassEffect(style: preferredGlassEffect.style.toUIKit())
                effect.isInteractive = preferredGlassEffect.isInteractive
                effect.tintColor = preferredGlassEffect.tintColor?.toUIColor()

                // glass
                if let aSelector = NSStringFromBase64EncodedString("Z2xhc3M="), effect.responds(to: NSSelectorFromString(aSelector)) {
                    background = effect.value(forKey: aSelector)
                }

                let largeEffect = UIGlassEffect(style: preferredGlassEffect.style.toUIKit())
                largeEffect.tintColor = preferredGlassEffect.tintColor?.toUIColor()

                // glass
                if let aSelector = NSStringFromBase64EncodedString("Z2xhc3M="), largeEffect.responds(to: NSSelectorFromString(aSelector)) {
                    largeBackground = largeEffect.value(forKey: aSelector)
                }
            }
            // _setLargeBackground:
            let aSelectorSetLargeBackground = NSSelectorFromBase64EncodedString("X3NldExhcmdlQmFja2dyb3VuZDo=")
            if responds(to: aSelectorSetLargeBackground) {
                perform(aSelectorSetLargeBackground, with: largeBackground)
            }
            // _setNonLargeBackground:
            let aSelectorSetNonLargeBackground = NSSelectorFromBase64EncodedString("X3NldE5vbkxhcmdlQmFja2dyb3VuZDo=")
            if responds(to: aSelectorSetNonLargeBackground) {
                perform(aSelectorSetNonLargeBackground, with: background)
            }
        }
        #endif
    }

    private func updateContentScrollView() {
        let scrollView = presentedViewController.view.firstDescendent(
            ofType: UIScrollView.self,
            matching: {
                guard $0.contentScrollsAlongYAxis else { return false }
                let frame = $0.convert($0.bounds, to: presentedViewController.view)
                return presentedViewController.view.frame.intersects(frame)
            }
        )
        scrollView?.panGestureRecognizer.addTarget(self, action: #selector(didPan(_:)))
    }

    private func updatePanGesture() {
        if let panGesture {
            panGesture.isEnabled = isPanToDismissGestureEnabled
            if isPanToDismissGestureEnabled, let panGestureDelegateProxy {
                panGesture.delegate = panGestureDelegateProxy.original
                self.panGestureDelegateProxy = nil
            } else if !isPanToDismissGestureEnabled, let panGestureDelegate = panGesture.delegate, panGestureDelegate !== panGestureDelegateProxy {
                let proxy = UIGestureRecognizerDelegateProxy(override: self, original: panGestureDelegate)
                panGestureDelegateProxy = proxy
                panGesture.delegate = proxy
            }
        } else {
            panGestureDelegateProxy = nil
        }
    }

    open func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer == panGesture {
            return isPanToDismissGestureEnabled
        }
        return true
    }

    @objc
    private func didPan(_ gesture: UIPanGestureRecognizer) {
        if gesture.isEnabled, !isPanToDismissGestureEnabled {
            gesture.isEnabled = false
        }

        switch gesture.state {
        case .began, .changed:
            let translation = gesture.translation(in: gesture.view)
            let canResign = presentedViewController.isBeingDismissed || {
                guard
                    let scrollView = gesture.view as? UIScrollView,
                    scrollView.contentScrollsAlongYAxis
                else {
                    return translation.y > 0
                }
                return scrollView.contentOffset.y <= scrollView.adjustedContentInset.top
            }()
            if canResign {
                if resignedFirstResponder == nil, let firstResponder = UIResponder._current {
                    resignedFirstResponder = firstResponder
                    if !firstResponder.resignFirstResponder() {
                        resignedFirstResponder = nil
                    }
                }
            }
            if #available(iOS 26.0, *), presentedViewController.isBeingDismissed, translation.y < 0, let interactionController, interactionController.completionSpeed < 1 {
                // Fix UIKit transition delaying ending, `completionSpeed` is
                interactionController.pause()
                interactionController.completionSpeed = 1
                interactionController.cancel()
            }
        case .ended, .cancelled, .failed:
            var shouldDismiss = false
            if selectedDetentIdentifier?.isLargeOrFullScreen == true {
                shouldDismiss = gesture.velocity(in: gesture.view).y >= 4000
            } else {
                shouldDismiss = gesture.velocity(in: gesture.view).y >= 2400
            }
            if shouldDismiss {
                if shouldDismiss, let scrollView = gesture.view as? UIScrollView {
                    shouldDismiss = scrollView.contentOffset.y <= scrollView.adjustedContentInset.top
                }
                if shouldDismiss, delegate?.presentationControllerShouldDismiss?(self) != false {
                    presentedViewController.dismiss(animated: true)
                }
            } else if let resignedFirstResponder {
                if selectedDetentIdentifier?.isLargeOrFullScreen == true {
                    let translation = gesture.translation(in: gesture.view)
                    if translation.y < frameOfPresentedViewInContainerView.height / 2 {
                        resignedFirstResponder.becomeFirstResponder()
                    }
                } else {
                    if isKeyboardAdjustedLargeDetent {
                        isKeyboardAdjustedLargeDetent = false
                        detents = _detents
                        if let selectedDetent = _selectedDetent {
                            selectedDetentIdentifier = selectedDetent
                        }
                        _detents = []
                        _selectedDetent = nil
                    }
                    didChangeSelectedDetentIdentifier()
                }
            }
            if !shouldDismiss, !shouldAdjustDetentsForKeyboard {
                if presentedViewController.isBeingDismissed,
                   let transitionCoordinator = presentedViewController.transitionCoordinator,
                   !transitionCoordinator.isCancelled
                {
                    return
                }
                presentedViewController.fixSwiftUIHitTesting()
                withCATransaction { [weak self] in
                    guard let self else { return }
                    animateChanges {
                        containerView?.layoutIfNeeded()
                    }
                }
            }
            fallthrough
        default:
            resignedFirstResponder = nil
        }
    }

    @objc
    func dimmingViewWasTapped(_ dimmingView: UIView) {
        if presentedViewController.isBeingPresented, let interactionController {
            let shouldDismiss = delegate?.presentationControllerShouldDismiss?(self) ?? true
            if shouldDismiss {
                delegate?.presentationControllerWillDismiss?(self)
                interactionController.pause()
                if #available(iOS 26.0, *) {
                    interactionController.completionSpeed = 0.92
                }
                interactionController.cancel()
                self.transition = nil
                dimmingView.isUserInteractionEnabled = false
            }
        } else {
            guard
                // dimmingViewWasTapped:
                let aSelector = NSSelectorFromBase64EncodedString("ZGltbWluZ1ZpZXdXYXNUYXBwZWQ6"),
                let imp = class_getMethodImplementation(UISheetPresentationController.self, aSelector)
            else {
                return
            }
            typealias Fn = @convention(c) (AnyObject, Selector, UIView) -> Void
            let fn = unsafeBitCast(imp, to: Fn.self)
            fn(self, aSelector, dimmingView)
        }
    }

    @objc
    func _shouldDismissByDragging() -> Bool {
        if !shouldAdjustDetentsForKeyboard {
            return false
        }
        guard
            // _shouldDismissByDragging
            let aSelector = NSSelectorFromBase64EncodedString("X3Nob3VsZERpc21pc3NCeURyYWdnaW5n"),
            let imp = class_getMethodImplementation(UISheetPresentationController.self, aSelector)
        else {
            return true
        }
        typealias Fn = @convention(c) (AnyObject, Selector) -> Bool
        let fn = unsafeBitCast(imp, to: Fn.self)
        let shouldDismiss = fn(self, aSelector)
        if shouldDismiss {
            updateContentScrollView()
        }
        return shouldDismiss
    }

    @objc
    func _sendDidChangeSelectedDetentIdentifier() {
        // Skip since it will be restored
        if resignedFirstResponder != nil {
            return
        }
        guard
            // _sendDidChangeSelectedDetentIdentifier
            let aSelector = NSSelectorFromBase64EncodedString("X3NlbmREaWRDaGFuZ2VTZWxlY3RlZERldGVudElkZW50aWZpZXI="),
            let imp = class_getMethodImplementation(UISheetPresentationController.self, aSelector)
        else {
            didChangeSelectedDetentIdentifier()
            return
        }
        typealias Fn = @convention(c) (AnyObject, Selector) -> Void
        let fn = unsafeBitCast(imp, to: Fn.self)
        fn(self, aSelector)
    }

    private func didChangeSelectedDetentIdentifier() {
        delegate?.sheetPresentationControllerDidChangeSelectedDetentIdentifier?(self)
    }

    // MARK: - Keyboard Handling

    @objc
    private func onKeyboardChange(_ notification: Notification) {
        guard
            notification.userInfo?[UIResponder.keyboardIsLocalUserInfoKey] as? Bool != false
        else {
            return
        }
        switch notification.name {
        case UIResponder.keyboardWillShowNotification:
            if shouldAdjustDetentsForKeyboard, selectedDetentIdentifier?.isLargeOrFullScreen != true {
                if detents.contains(where: { $0._identifier == .large }) {
                    animateChanges {
                        selectedDetentIdentifier = .large
                    }
                    didChangeSelectedDetentIdentifier()
                } else {
                    var keyboardDetents = detents
                    _detents = detents
                    _selectedDetent = selectedDetentIdentifier
                    keyboardDetents.append(.large())
                    animateChanges {
                        detents = keyboardDetents
                        selectedDetentIdentifier = .large
                    }
                    didChangeSelectedDetentIdentifier()
                    isKeyboardAdjustedLargeDetent = true
                }
            }

        case UIResponder.keyboardWillHideNotification:
            if isKeyboardAdjustedLargeDetent, resignedFirstResponder == nil {
                isKeyboardAdjustedLargeDetent = false
                animateChanges {
                    detents = _detents
                    selectedDetentIdentifier = _selectedDetent ?? detents.first?._identifier
                    didChangeSelectedDetentIdentifier()
                }
                _detents = []
                _selectedDetent = nil
            }
            fallthrough

        case UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardWillHideNotification:
            if !shouldAdjustDetentsForKeyboard {
                layoutContainerViewForKeyboardNotification(notification)
            }

        default:
            break
        }
    }

    private func layoutContainerViewForKeyboardNotification(_ notification: Notification) {
        guard
            !presentedViewController.isBeingDismissed,
            presentedViewController.presentedViewController == nil,
            detents.contains(where: { $0.isDynamic }),
            let userInfo = notification.userInfo,
            let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval,
            let curve = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int
        else {
            return
        }
        if #available(iOS 26.0, *) {
            layoutContainerView(
                duration: duration,
                options: UIView.AnimationOptions(curve: curve)
            )
        } else {
            withCATransaction { [weak self] in
                self?.layoutContainerView(
                    duration: duration,
                    options: UIView.AnimationOptions(curve: curve)
                )
            }
        }
    }

    private func layoutContainerView(
        duration: TimeInterval,
        options: UIView.AnimationOptions
    ) {
        guard let containerView else { return }
        UIView.transition(
            with: containerView,
            duration: duration,
            options:  [
                .beginFromCurrentState,
                .allowUserInteraction,
                options
            ]
        ) {
            if #available(iOS 16.0, *) {
                self.invalidateDetents()
            }
            self.containerView?.layoutIfNeeded()
        } completion: { [weak self] _ in
            self?.presentedViewController.fixSwiftUIHitTesting()
        }
    }
}

#endif

@available(iOS 15.0, *)
extension Array where Element == SheetPresentationLinkTransition.Detent {

    /// Converts to UIKit detents, substituting `.large()` when empty since
    /// UIKit throws if a sheet's `detents` is set to an empty array.
    @MainActor
    func toUIKit(
        in presentationController: UISheetPresentationController
    ) -> [UISheetPresentationController.Detent] {
        guard !isEmpty else { return [.large()] }
        return map { $0.toUIKit(in: presentationController) }
    }
}

@available(iOS 15.0, *)
extension SheetPresentationLinkTransition.Options {

    @MainActor @preconcurrency
    static func update(
        presentationController: SheetPresentationController,
        animation: Animation?,
        from oldValue: Self,
        to newValue: Self,
        preferredBackgroundColor: @autoclosure() -> UIColor?,
        preferredBackgroundColorDidChange: Bool
    ) {
        let detents = newValue.detents
        #if targetEnvironment(macCatalyst)
        let hasChanges: Bool = {
            if oldValue.largestUndimmedDetentIdentifier != newValue.largestUndimmedDetentIdentifier {
                return true
            } else if let selected = newValue.selected,
                presentationController.detent.identifier != selected.wrappedValue
            {
                return true
            } else if oldValue.detents != detents {
                return true
            }
            return false
        }()
        #else
        presentationController.prefersScrollingExpandsWhenScrolledToEdge = newValue.prefersScrollingExpandsWhenScrolledToEdge
        presentationController.prefersEdgeAttachedInCompactHeight = newValue.prefersEdgeAttachedInCompactHeight
        presentationController.widthFollowsPreferredContentSizeWhenEdgeAttached = newValue.widthFollowsPreferredContentSizeWhenEdgeAttached
        presentationController.shouldAdjustDetentsForKeyboard = newValue.shouldAdjustDetentsForKeyboard
        presentationController.isPanToDismissGestureEnabled = newValue.isPanToDismissGestureEnabled
        if #available(iOS 26.0, *) {
            presentationController.prefersSheetInset = newValue.prefersSheetInset
        }
        let selectedDetentIdentifier = newValue.selected?.wrappedValue?.toUIKit()
        let hasChanges: Bool = {
            if preferredBackgroundColorDidChange {
                return true
            }
            #if XCODE_27
            if #available(iOS 27.0, *), oldValue.preferredPlacement != newValue.preferredPlacement {
                return true
            }
            #endif
            if #available(iOS 17.0, *), oldValue.prefersPageSizing != newValue.prefersPageSizing {
                return true
            }
            if #available(iOS 26.0, *), oldValue.prefersSheetInset != newValue.prefersSheetInset {
                return true
            }
            if #available(iOS 26.0, *), oldValue.preferredGlassEffect != newValue.preferredGlassEffect {
                return true
            }
            if oldValue.preferredCornerRadius != newValue.preferredCornerRadius {
                return true
            }
            if oldValue.prefersGrabberVisible != newValue.prefersGrabberVisible {
                return true
            }
            if oldValue.largestUndimmedDetentIdentifier != newValue.largestUndimmedDetentIdentifier {
                return true
            }
            if let selected = selectedDetentIdentifier,
                presentationController.selectedDetentIdentifier != selected
            {
                return true
            }
            if oldValue.detents != detents {
                return true
            }
            if oldValue.preferredGlassEffect != newValue.preferredGlassEffect {
                return true
            }
            return false
        }()
        #endif
        if hasChanges {
            let preferredBackgroundColor = preferredBackgroundColor()
            func applyConfiguration(to presentationController: SheetPresentationController) {
                #if targetEnvironment(macCatalyst)
                presentationController.largestUndimmedDetentIdentifier = newValue.largestUndimmedDetentIdentifier
                presentationController.selected = newValue.selected
                let selected = newValue.selected?.wrappedValue
                presentationController.detent = detents.first(where: { $0.identifier == selected }) ?? detents.first ?? .large
                #else
                presentationController.detents = detents.toUIKit(in: presentationController)
                presentationController.largestUndimmedDetentIdentifier = newValue.largestUndimmedDetentIdentifier?.toUIKit()
                if let selected = newValue.selected {
                    presentationController.selectedDetentIdentifier = selected.wrappedValue?.toUIKit()
                }
                presentationController.prefersGrabberVisible = newValue.prefersGrabberVisible
                presentationController.preferredCornerRadiusOptions = newValue.preferredCornerRadius
                if #available(iOS 17.0, *) {
                    presentationController.prefersPageSizing = newValue.prefersPageSizing
                }
                presentationController.preferredBackgroundColor = preferredBackgroundColor
                presentationController.preferredGlassEffect = newValue.preferredGlassEffect
                #if XCODE_27
                if #available(iOS 27.0, *) {
                    presentationController.preferredPlacement = newValue.preferredPlacement?.toUIKitSheetPlacement() ?? .automatic
                }
                #endif
                #endif
            }
            if let animation,
                !presentationController.presentedViewController.isBeingPresented,
                !presentationController.presentedViewController.isBeingDismissed
            {
                withCATransaction { [weak presentationController] in
                    guard let presentationController else { return }
                    #if targetEnvironment(macCatalyst)
                    UIView.animate(with: animation) {
                        applyConfiguration(to: presentationController)
                    }
                    #else
                    presentationController.animateChanges {
                        applyConfiguration(to: presentationController)
                    }
                    #endif
                }
            } else {
                applyConfiguration(to: presentationController)
            }
        }
    }

    @MainActor
    public func detentDidChange(
        sheetPresentationController: UISheetPresentationController,
        options: PresentationLinkTransition.Options
    ) {
        let newValue = sheetPresentationController.selectedDetentIdentifier.map {
            SheetPresentationLinkTransition.Detent.Identifier($0.rawValue)
        }
        if let selected = selected, selected.wrappedValue != newValue {
            selected.wrappedValue = newValue
        }
        if #available(iOS 26.0, *) {
            var backgroundColor = options.preferredPresentationBackgroundUIColor ?? .systemBackground
            if !prefersBackgroundColor {
                switch newValue {
                case .large, .fullScreen:
                    break
                case .medium:
                    backgroundColor = .clear
                default:
                    guard let maximumDetentValue = sheetPresentationController.maximumDetentValue else { return }
                    let isClear = sheetPresentationController.presentedViewController.view.bounds.height < maximumDetentValue
                    backgroundColor = isClear ? .clear : backgroundColor
                }
            }

            if sheetPresentationController.panGesture?.state != .possible {
                sheetPresentationController.animateChanges {
                    sheetPresentationController.presentedViewController.view.backgroundColor = backgroundColor
                }
            } else {
                sheetPresentationController.presentedViewController.view.backgroundColor = backgroundColor
            }
        }
    }
}

#endif
