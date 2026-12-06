import ExpoModulesCore
import SwiftUI
import UIKit
#if canImport(AIUXElements)
import AIUXElements
#endif

/// Hosts one SwiftUI element behind the Expo view boundary. In intrinsic
/// sizing the measured height is sent as `onContentSize`, and the JS wrapper
/// sets it as the view's style height. Writing it to Yoga from here
/// (`setStyleSize`) would commit and mount the whole tree synchronously, once
/// for every element in a mounting list.
public final class AIUXElementView: ExpoView {

    private let onElementEvent = EventDispatcher()
    private let onContentSize = EventDispatcher()

    var pending = AIUXElementProps()

    private var reportedSize = AIEReportedSize()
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
        // Glass casts a soft edge past its shape; clipping it draws a hard box behind the corners.
        clipsToBounds = pending.composerStyle != "glass"
        // An intrinsic element sits inside the host's layout, which already
        // handles safe areas. A filling one still avoids the keyboard.
        hostingController.safeAreaRegions = pending.fillsHost ? .keyboard : []
    }

    private func emit(_ event: AIEEvent) {
        let payload = (try? JSONEncoder().encode(event.payload))
            .map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        onElementEvent(["action": event.action, "payloadJson": payload])
    }

    private func report(_ measured: CGSize) {
        guard !model.props.fillsHost, let size = reportedSize.report(measured) else { return }
        // Events are queued, so a list of new elements resizes in one commit.
        onContentSize(["width": Double(size.width), "height": Double(size.height)])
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
