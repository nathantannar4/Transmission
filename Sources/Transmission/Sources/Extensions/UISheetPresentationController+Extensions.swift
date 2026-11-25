//
// Copyright (c) Nathan Tannar
//

#if os(iOS)

import UIKit

@available(iOS 16.0, *)
private class _UISheetPresentationControllerDetentResolutionContext: NSObject, UISheetPresentationControllerDetentResolutionContext {
    var containerTraitCollection: UITraitCollection
    var maximumDetentValue: CGFloat

    init(containerTraitCollection: UITraitCollection, maximumDetentValue: CGFloat) {
        self.containerTraitCollection = containerTraitCollection
        self.maximumDetentValue = maximumDetentValue
    }
}

private class _UISheetPresentationControllerDetentResolver: NSObject {
    var resolution: (UITraitCollection, CGFloat) -> CGFloat?

    init(resolution: @escaping (UITraitCollection, CGFloat) -> CGFloat?) {
        self.resolution = resolution
    }
}

@available(iOS 15.0, *)
extension UISheetPresentationController.Detent.Identifier {

    @available(iOS 18.0, *)
    public static let fullScreen = UISheetPresentationController.Detent.Identifier("com.apple.UIKit.full")

    var isLargeOrFullScreen: Bool {
        if self == .large {
            return true
        }
        if #available(iOS 18.0, *), self == .fullScreen {
            return true
        }
        return false
    }
}

@available(iOS 15.0, *)
extension UISheetPresentationController.Detent {

    var id: String? {
        if #available(iOS 16.0, *) {
            return identifier.rawValue
        } else {
            // _identifier
            guard
                let aSelector = NSStringFromBase64EncodedString("X2lkZW50aWZpZXI="),
                responds(to: NSSelectorFromString(aSelector)),
                let identifier = value(forKey: aSelector) as? String
            else {
                return nil
            }
            return identifier
        }
    }

    var _identifier: UISheetPresentationController.Detent.Identifier? {
        if #available(iOS 16.0, *) {
            return identifier
        } else {
            guard let id else { return nil }
            return UISheetPresentationController.Detent.Identifier(rawValue: id)
        }
    }

    var isDynamic: Bool {
        guard let id else { return false }
        switch id {
        case UISheetPresentationController.Detent.Identifier.large.rawValue,
            UISheetPresentationController.Detent.Identifier.medium.rawValue:
            return false
        case SheetPresentationLinkTransition.Detent.ideal.identifier.rawValue:
            return true
        default:
            if #available(iOS 16.0, *) {
                // _type
                if let aSelector = NSStringFromBase64EncodedString("X3R5cGU="),
                   responds(to: NSSelectorFromString(aSelector)),
                   let type = value(forKey: aSelector) as? Int
                {
                    return type == 0
                }
            }
            return resolution != nil
        }
    }

    @available(iOS 18.0, *)
    static func fullScreen() -> UISheetPresentationController.Detent? {
        // _fullDetent
        let aSelector = NSSelectorFromBase64EncodedString("X2Z1bGxEZXRlbnQ=")
        guard responds(to: aSelector) else { return nil }
        return perform(aSelector).takeUnretainedValue() as? UISheetPresentationController.Detent
    }

    static var legacyResolutionKey: UInt = 0
    var resolution: ((UITraitCollection, CGFloat) -> CGFloat?)? {
        get {
            if #available(iOS 16.0, *) {
                return nil
            } else {
                let object = objc_getAssociatedObject(self, &Self.legacyResolutionKey) as? _UISheetPresentationControllerDetentResolver
                return object?.resolution
            }
        }
        set {
            if #available(iOS 16.0, *) { } else {
                let object = newValue.map { _UISheetPresentationControllerDetentResolver(resolution: $0) }
                objc_setAssociatedObject(self, &Self.legacyResolutionKey, object, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
        }
    }

    var constant: CGFloat? {
        if let aSelector = NSStringFromBase64EncodedString("X2NvbnN0YW50"),
           responds(to: NSSelectorFromString(aSelector)),
           let constant = value(forKey: aSelector) as? CGFloat,
           constant > 0
        {
            return constant
        }
        return nil
    }

    func resolvedValue(
        containerTraitCollection: UITraitCollection,
        maximumDetentValue: CGFloat
    ) -> CGFloat? {
        if #available(iOS 16.0, *) {
            let context = _UISheetPresentationControllerDetentResolutionContext(
                containerTraitCollection: containerTraitCollection,
                maximumDetentValue: maximumDetentValue
            )
            return resolvedValue(in: context)
        } else if let resolution {
            return resolution(containerTraitCollection, maximumDetentValue)
        }
        return nil
    }
}

@available(iOS 15.0, *)
extension UISheetPresentationController {

    var minimumDetentValue: CGFloat {
        if #available(iOS 26.0, *) {
            // 150 is the minimum before safe area becomes inconsistent
            return 150
        }
        return 0
    }

    var maximumDetentValue: CGFloat? {
        guard let containerView else { return nil }
        let maximumDetentValue = containerView.frame.height - containerView.safeAreaInsets.top - containerView.safeAreaInsets.bottom
        if #available(iOS 26.0, *) {
            return maximumDetentValue
        } else {
            // This seems to match the `maximumDetentValue` computed by UIKit
            return maximumDetentValue - 10
        }
    }

    var panGesture: UIPanGestureRecognizer? {
        // _UISheetInteractionBackgroundDismissRecognizer
        guard
            let gestures = presentedView?.gestureRecognizers,
            let name = NSStringFromBase64EncodedString("X1VJU2hlZXRJbnRlcmFjdGlvbkJhY2tncm91bmREaXNtaXNzUmVjb2duaXplcg=="),
            let gesture = gestures.first(where: { $0.name == name }) as? UIPanGestureRecognizer
        else {
            return nil
        }
        return gesture
    }

    var supportsCustomInteractiveTransition: Bool {
        guard
            !isDragging,
            parentSheetPresentationController?.isRootPresentation ?? true,
            // _setInteractiveTransition:
            let aSelector = NSSelectorFromBase64EncodedString("X3NldEludGVyYWN0aXZlVHJhbnNpdGlvbjo="),
            responds(to: aSelector)
        else {
            return false
        }
        return true
    }

    var interactionController: UIPercentDrivenInteractiveTransition? {
        get {
            guard
                // _interactionController
                let aSelector = NSStringFromBase64EncodedString("X2ludGVyYWN0aW9uQ29udHJvbGxlcg=="),
                responds(to: NSSelectorFromString(aSelector)),
                let transition = value(forKey: aSelector) as? UIPercentDrivenInteractiveTransition
            else {
                return nil
            }
            return transition
        }
        set {
            // _setInteractiveTransition:
            guard
                let aSelector = NSSelectorFromBase64EncodedString("X3NldEludGVyYWN0aXZlVHJhbnNpdGlvbjo="),
                responds(to: aSelector)
            else {
                return
            }
            perform(NSSelectorFromString("_setInteractiveTransition:"), with: newValue)
        }
    }

    var parentSheetPresentationController: UISheetPresentationController? {
        guard
            // _parentSheetPresentationController
            let aSelector = NSStringFromBase64EncodedString("X3BhcmVudFNoZWV0UHJlc2VudGF0aW9uQ29udHJvbGxlcg=="),
            responds(to: NSSelectorFromString(aSelector)),
            let parentSheetPresentationController = value(forKey: aSelector) as? UISheetPresentationController
        else {
            return nil
        }
        return parentSheetPresentationController
    }

    var isRootPresentation: Bool {
        guard
            // _isRootPresentation
            let aSelector = NSStringFromBase64EncodedString("X2lzUm9vdFByZXNlbnRhdGlvbg=="),
            responds(to: NSSelectorFromString(aSelector)),
            let value = value(forKey: aSelector) as? Bool
        else {
            return false
        }
        return value
    }

    var isDragging: Bool {
        guard
            // _isDragging
            let aSelector = NSStringFromBase64EncodedString("X2lzRHJhZ2dpbmc="),
            responds(to: NSSelectorFromString(aSelector)),
            let value = value(forKey: aSelector) as? Bool
        else {
            return false
        }
        return value
    }

    var dimmingView: UIView? {
        guard
            // dimmingView
            let aSelector = NSStringFromBase64EncodedString("ZGltbWluZ1ZpZXc="),
            responds(to: NSSelectorFromString(aSelector)),
            let dimmingView = value(forKey: aSelector) as? UIView
        else {
            return nil
        }
        return dimmingView
    }

    var dropShadowView: UIView? {
        guard
            // dropShadowView
            let aSelector = NSStringFromBase64EncodedString("ZHJvcFNoYWRvd1ZpZXc="),
            responds(to: NSSelectorFromString(aSelector)),
            let dropShadowView = value(forKey: aSelector) as? UIView
        else {
            return nil
        }
        return dropShadowView
    }

    @available(iOS 27.0, *)
    var minimumInsets: UIEdgeInsets {
        get {
            guard
                // minimumInsets
                let key = NSStringFromBase64EncodedString("bWluaW11bUluc2V0cw=="),
                responds(to: NSSelectorFromString("_" + key)),
                let value = value(forKey: key) as? UIEdgeInsets
            else {
                return .zero
            }
            return value
        }
        set {
            // minimumInsets
            let key = NSStringFromBase64EncodedString("bWluaW11bUluc2V0cw==")
            // _setMinimumInsets:
            let aSelector = NSSelectorFromBase64EncodedString("X3NldE1pbmltdW1JbnNldHM6")
            if let key, let aSelector, responds(to: aSelector) {
                setValue(newValue, forKey: key)
            }
        }
    }

    @available(iOS 26.0, *)
    var disableSolariumInsets: Bool {
        get {
            guard
                // disableSolariumInsets
                let key = NSStringFromBase64EncodedString("ZGlzYWJsZVNvbGFyaXVtSW5zZXRz"),
                responds(to: NSSelectorFromString("_" + key)),
                let value = value(forKey: key) as? Bool
            else {
                return false
            }
            return value
        }
        set {
            // disableSolariumInsets
            let key = NSStringFromBase64EncodedString("ZGlzYWJsZVNvbGFyaXVtSW5zZXRz")
            // _setDisableSolariumInsets:
            let aSelector = NSSelectorFromBase64EncodedString("X3NldERpc2FibGVTb2xhcml1bUluc2V0czo=")
            if let key, let aSelector, responds(to: aSelector) {
                setValue(newValue, forKey: key)
            }
        }
    }

    var shouldAdjustDetentsToAvoidKeyboard: Bool {
        get {
            guard
                // shouldAdjustDetentsToAvoidKeyboard
                let key = NSStringFromBase64EncodedString("c2hvdWxkQWRqdXN0RGV0ZW50c1RvQXZvaWRLZXlib2FyZA=="),
                responds(to: NSSelectorFromString("_" + key)),
                let value = value(forKey: key) as? Bool
            else {
                return true
            }
            return value
        }
        set {
            // shouldAdjustDetentsToAvoidKeyboard
            let key = NSStringFromBase64EncodedString("c2hvdWxkQWRqdXN0RGV0ZW50c1RvQXZvaWRLZXlib2FyZA==")
            // _setShouldAdjustDetentsToAvoidKeyboard:
            let aSelector = NSSelectorFromBase64EncodedString("X3NldFNob3VsZEFkanVzdERldGVudHNUb0F2b2lkS2V5Ym9hcmQ6")
            if let key, let aSelector, responds(to: aSelector) {
                setValue(newValue, forKey: key)
            }
        }
    }
}



#endif
