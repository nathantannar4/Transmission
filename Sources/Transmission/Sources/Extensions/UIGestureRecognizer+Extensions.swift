//
// Copyright (c) Nathan Tannar
//

#if os(iOS)

import UIKit

public func frictionCurve(
    _ value: CGFloat,
    distance: CGFloat = 200,
    coefficient: CGFloat = 0.3
) -> CGFloat {
    if value < 0 {
        return -frictionCurve(abs(value), distance: distance, coefficient: coefficient)
    }
    return (1.0 - (1.0 / ((value * coefficient / distance) + 1.0))) * distance
}

extension CGFloat {
    public func rounded(scale: CGFloat) -> CGFloat {
        (self * scale).rounded() / scale
    }
}

extension UIGestureRecognizer {

    var isInteracting: Bool {
        let isInteracting = state == .began || state == .changed
        return isInteracting
    }

    func isSimultaneousWithTransition(horizontal: Bool, vertical: Bool) -> Bool {
        if isScrollViewPanGesture, let scrollView = view as? UIScrollView {
            if scrollView.isQueuingScrollView,
                let pageViewController = scrollView._viewController as? UIPageViewController,
                (pageViewController.navigationOrientation == .horizontal && horizontal) || (pageViewController.navigationOrientation == .vertical && vertical),
                let dataSource = pageViewController.dataSource,
                let selectedViewController = pageViewController.viewControllers?.first
            {
                let isAtBeginning = dataSource.pageViewController(pageViewController, viewControllerBefore: selectedViewController) == nil
                return isAtBeginning
            }
            if horizontal, scrollView.contentScrollsAlongXAxis {
                let minX = -scrollView.adjustedContentInset.left
                let isAtFarLeft = scrollView.contentOffset.x <= minX
                return isAtFarLeft
            }
            if vertical, scrollView.contentScrollsAlongYAxis {
                let minY = -scrollView.adjustedContentInset.top
                let isAtTop = scrollView.contentOffset.y <= minY
                return isAtTop
            }
            return true
        }
        return isSimultaneousWithTransition
    }

    var isSimultaneousWithTransition: Bool {
        return isWebViewPanGesture || isMapViewGesture
            || delaysTouchesBegan
            || isKind(of: UIPinchGestureRecognizer.self)
    }

    private static let UIScrollViewPanGestureRecognizer: AnyClass? = NSClassFromString("UIScrollViewPanGestureRecognizer")
    var isScrollViewPanGesture: Bool {
        guard let aClass = Self.UIScrollViewPanGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    private static let WKScrollView: AnyClass? = NSClassFromString("WKScrollView")
    var isWebViewPanGesture: Bool {
        guard let scrollView = view as? UIScrollView, scrollView.isWebKitScrollView else {
            return false
        }
        return true
    }

    var isMapViewGesture: Bool {
        isMapViewPanGesture || isMapViewTiltGestureRecognizer
    }

    private static let MKPanGestureRecognizer: AnyClass? = NSClassFromString("MKPanGestureRecognizer")
    var isMapViewPanGesture: Bool {
        guard let aClass = Self.MKPanGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    private static let MKTiltGestureRecognizer: AnyClass? = NSClassFromString("MKTiltGestureRecognizer")
    var isMapViewTiltGestureRecognizer: Bool {
        guard let aClass = Self.MKTiltGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    private static let UIScrollViewDelayedTouchesBeganGestureRecognizer: AnyClass? = NSClassFromString("UIScrollViewDelayedTouchesBeganGestureRecognizer")
    var isScrollViewDelayedTouchesBeganGestureRecognizer: Bool {
        guard let aClass = Self.UIScrollViewDelayedTouchesBeganGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    private static let UIKitGestureRecognizer: AnyClass? = NSClassFromString("SwiftUI.UIKitGestureRecognizer")
    var isSwiftUIGestureRecognizer: Bool {
        guard let aClass = Self.UIKitGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    private static let UIKitResponderGestureRecognizer: AnyClass? = NSClassFromString("SwiftUI.UIKitResponderGestureRecognizer")
    var isSwiftUIResponderGestureRecognizer: Bool {
        guard let aClass = Self.UIKitResponderGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    var isSwiftSimultaneousUIResponderGestureRecognizer: Bool {
        guard
            isSwiftUIResponderGestureRecognizer,
            let container = value(forKey: "container") as? NSObject
        else {
            return false
        }
        return container.debugDescription.contains("simultaneous")
    }

    private static let UISystemGestureGateGestureRecognizer: AnyClass? = NSClassFromString("_UISystemGestureGateGestureRecognizer")
    var isSystemGateGesture: Bool {
        guard let aClass = Self.UISystemGestureGateGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    var isFlexInteractionGesture: Bool {
        guard name == "com.apple.UIKit._UIFlexInteraction.Pan" else {
            return false
        }
        return true
    }

    private static let UIRelationshipGestureRecognizer: AnyClass? = NSClassFromString("_UIRelationshipGestureRecognizer")
    var isRelationshipGesture: Bool {
        guard let aClass = Self.UIRelationshipGestureRecognizer else {
            return false
        }
        return isKind(of: aClass)
    }

    var isSheetDismissPanGesture: Bool {
        guard name == "_UISheetInteractionBackgroundDismissRecognizer" else {
            return false
        }
        return self is UIPanGestureRecognizer
    }

    var isZoomDismissPanGesture: Bool {
        guard name == "com.apple.UIKit.ZoomInteractiveDismissSwipeDown" else {
            return false
        }
        return self is UIPanGestureRecognizer
    }

    var isZoomDismissEdgeGesture: Bool {
        guard name == "com.apple.UIKit.ZoomInteractiveDismissLeadingEdgePan" else {
            return false
        }
        return self is UIScreenEdgePanGestureRecognizer
    }

    var isZoomDismissPinchGesture: Bool {
        guard name == "com.apple.UIKit.ZoomInteractiveDismissPinch" else {
            return false
        }
        return true
    }

    var isZoomDismissGesture: Bool {
        isZoomDismissPanGesture || isZoomDismissEdgeGesture || isZoomDismissPinchGesture
    }

    static let zoomGestureActivationThreshold = CGSize(width: 200, height: 150)
}

#endif
