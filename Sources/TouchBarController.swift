import AppKit

/// Shows the bar as a "system modal" Touch Bar, as MTMR and Pock do.
final class TouchBarController: NSObject, NSTouchBarDelegate {
    static let stripID = NSTouchBarItem.Identifier("com.claudebar.strip")
    static let mainID = NSTouchBarItem.Identifier("com.claudebar.main")
    let view: BarView
    private(set) var isShown = false
    private let touchBar = NSTouchBar()

    var full = UserDefaults.standard.object(forKey: "full") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(full, forKey: "full")
            view.barWidth = full ? 1085 : 685
            if isShown { hide(); show() }
        }
    }

    init(view: BarView) {
        self.view = view
        super.init()
        view.barWidth = full ? 1085 : 685
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [Self.mainID]
        if let h = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_LAZY),
           let f = dlsym(h, "DFRSystemModalShowsCloseBoxWhenFrontMost") {
            unsafeBitCast(f, to: (@convention(c) (Bool) -> Void).self)(false)
        }
    }

    func show() {
        guard !isShown else { return }
        isShown = true
        NSTouchBar.presentSystemModalTouchBar(touchBar, placement: full ? 1 : 0, systemTrayItemIdentifier: Self.stripID)
    }

    func hide() {
        guard isShown else { return }
        isShown = false
        NSTouchBar.dismissSystemModalTouchBar(touchBar)
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard id == Self.mainID else { return nil }
        let item = NSCustomTouchBarItem(identifier: id)
        item.view = view
        return item
    }
}
