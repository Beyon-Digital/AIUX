import ExpoModulesCore
import SwiftUI
import UIKit
#if canImport(AIUXElements)
import AIUXElements
#endif

/// Hosts one SwiftUI element behind the Expo view boundary. In intrinsic
/// sizing the measured height is written to this view's Yoga style
/// (`setStyleSize`, width left to Yoga) and also sent as `onContentSize`.
public final class AIUXElementView: ExpoView {

    private let onElementEvent = EventDispatcher()
    private let onContentSize = EventDispatcher()

    var pending = AIUXElementProps()

    private let model: AIUXElementModel
    private let hostingController: UIHostingController<AIUXElementRootView>

    required init(appContext: AppContext? = nil) {
        let model = AIUXElementModel()
        self.model = model
        hostingController = UIHostingController(rootView: AIUXElementRootView(model: model))
        super.init(appContext: appContext)
        clipsToBounds = true
        hostingController.view.backgroundColor = .clear
        model.onEvent = { [weak self] event in self?.emit(event) }
        model.onSize = { [weak self] size in self?.report(size) }
    }

    func applyProps() {
        model.theme = AIUXElementTheme(json: pending.themeJson)
        model.props = pending
        hostingController.overrideUserInterfaceStyle = model.theme.style
        // An intrinsic element sits inside the host's layout, which already
        // handles safe areas. A filling one still avoids the keyboard.
        hostingController.safeAreaRegions = pending.fillsHost ? .keyboard : []
    }

    private func emit(_ event: AIEEvent) {
        let payload = (try? JSONEncoder().encode(event.payload))
            .map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        onElementEvent(["action": event.action, "payloadJson": payload])
    }

    private func report(_ size: CGSize) {
        // A zero width means Yoga has not laid the view out: the height is not real.
        guard !model.props.fillsHost, size.width > 0 else { return }
        let height = size.height.rounded(.up)
        setStyleSize(nil, height: NSNumber(value: Double(height)))
        onContentSize(["width": Double(size.width), "height": Double(height)])
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        hostingController.view.frame = bounds
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            detachHostingController()
        } else {
            attachHostingController()
        }
    }

    /// The hosting controller joins the nearest view controller as a child, so
    /// SwiftUI gets appearance callbacks and can present popovers and menus.
    private func attachHostingController() {
        let parent = nearestViewController()
        // Navigation and tab controllers only take screens and tabs as children.
        let adopts = parent != nil
            && !(parent is UINavigationController)
            && !(parent is UITabBarController)
        if adopts { parent?.addChild(hostingController) }
        addSubview(hostingController.view)
        if adopts { hostingController.didMove(toParent: parent) }
        setNeedsLayout()
    }

    private func detachHostingController() {
        hostingController.willMove(toParent: nil)
        hostingController.view.removeFromSuperview()
        hostingController.removeFromParent()
    }

    private func nearestViewController() -> UIViewController? {
        var responder: UIResponder? = next
        while let current = responder {
            if let controller = current as? UIViewController { return controller }
            responder = current.next
        }
        return nil
    }
}
