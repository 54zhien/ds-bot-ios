import UIKit

struct ChatTarget: Equatable {
    enum Kind: Equatable { case bot, room }
    let kind: Kind
    let id: String
    let name: String
}

/// The interim home of the two glyphs the chat screen still references directly;
/// Icons.swift owns every other one. It goes away when that file is rewired.
class OriginalIconView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class OriginalSidebarIcon: OriginalIconView {
    override func draw(_ rect: CGRect) {
        let context = UIGraphicsGetCurrentContext()
        context?.saveGState()
        context?.scaleBy(x: rect.width / 20, y: rect.height / 20)
        tintColor.setStroke()
        let outline = UIBezierPath(roundedRect: CGRect(x: 3, y: 4, width: 14, height: 12), cornerRadius: 2.5)
        outline.lineWidth = 1.8
        outline.stroke()
        let divider = UIBezierPath()
        divider.move(to: CGPoint(x: 8, y: 4))
        divider.addLine(to: CGPoint(x: 8, y: 16))
        divider.lineWidth = 1.8
        divider.stroke()
        context?.restoreGState()
    }
}

/// ChevronRightIcon path from mobile/src/ui/icons.tsx. Interim: three settings
/// screens still reference this class while their restyle is in flight.
final class OriginalChevronRightIcon: OriginalIconView {
    override func draw(_ rect: CGRect) {
        let context = UIGraphicsGetCurrentContext()
        context?.saveGState()
        context?.scaleBy(x: rect.width / 20, y: rect.height / 20)
        tintColor.setStroke()
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 7.5, y: 4.5))
        path.addLine(to: CGPoint(x: 13, y: 10))
        path.addLine(to: CGPoint(x: 7.5, y: 15.5))
        path.lineWidth = 1.7
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
        context?.restoreGState()
    }
}

/// SideIcon from mobile/src/ui/icons.tsx. It draws Icon.side's own geometry: the
/// hand-traced copy here spanned 3.5–18 and read 5% low, and one glyph wants one
/// source rather than two that drift.
final class OriginalSideIcon: OriginalIconView {
    override func draw(_ rect: CGRect) {
        Icon.side.draw(in: rect, color: tintColor)
    }
}

/// SearchIcon path from mobile/src/ui/icons.tsx: the lens and its handle.
final class OriginalSearchIcon: OriginalIconView {
    override func draw(_ rect: CGRect) {
        let context = UIGraphicsGetCurrentContext()
        context?.saveGState()
        context?.scaleBy(x: rect.width / 20, y: rect.height / 20)
        tintColor.setStroke()
        let lens = UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 11, height: 11))
        lens.lineWidth = 1.8
        lens.stroke()
        let handle = UIBezierPath()
        handle.move(to: CGPoint(x: 13, y: 13))
        handle.addLine(to: CGPoint(x: 17, y: 17))
        handle.lineWidth = 1.8
        handle.lineCapStyle = .round
        handle.stroke()
        context?.restoreGState()
    }
}

/// The team drawer. The content is `SidebarDrawerContent`'s: a device head, one list of
/// conversations shown in two groups, the agents, and the two controls that float over
/// them. What lives here is the team state flattened into that shape, and the host's
/// callbacks — the drawer itself decides nothing about how a row looks.
final class TeamListViewController: UIViewController {
    var onSelect: ((ChatTarget) -> Void)?
    /// The drawer is a child of the chat page, not a presentation, so closing it is the
    /// host's business: dismiss() on a child does nothing.
    var onClose: (() -> Void)?
    var onSettings: (() -> Void)?
    var onSearch: (() -> Void)?

    // TODO: host hook - the new content has no entry for these yet; see PORTING.md.
    var onNeeds: (() -> Void)?
    var onCreateBot: (() -> Void)?
    var onCreateGroup: (() -> Void)?
    var onEditBot: ((String) -> Void)?
    var onEditGroup: ((String) -> Void)?

    /// For the tests: the one view this controller drives.
    let drawer = SidebarDrawerContent()

    private let state: JSONValue
    private let deviceName: String?
    private let connected: Bool
    /// The chat the page is showing, so the list opens with its check on that row.
    private var current: ChatTarget?
    private var palette = Palette.make(dark: false)

    init(state: JSONValue, deviceName: String? = nil, connected: Bool = false,
         current: ChatTarget? = nil) {
        self.state = state
        self.deviceName = deviceName
        self.connected = connected
        self.current = current
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        palette = ThemeStore.palette(trait: traitCollection)
        view.backgroundColor = palette.sidebar
        drawer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(drawer)
        NSLayoutConstraint.activate([
            drawer.topAnchor.constraint(equalTo: view.topAnchor),
            drawer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            drawer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            drawer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        // The content moves the check itself; this only keeps its own copy in step and
        // hands the choice to the host.
        drawer.onSelect = { [weak self] target in
            guard let self else { return }
            current = target
            onSelect?(target)
        }
        drawer.onSettings = { [weak self] in
            guard let self else { return }
            leave(then: onSettings)
        }
        // TODO: host hook - there is no search screen yet, so the button does nothing
        // rather than closing the drawer for nothing.
        drawer.onSearch = { [weak self] in
            guard let self else { return }
            leave(then: onSearch)
        }
        // A theme the user picks is not a trait change, so both signals lead to the same
        // refresh; without this one the drawer keeps the palette it opened with.
        NotificationCenter.default.addObserver(self, selector: #selector(themeChanged),
                                               name: ThemeStore.changed, object: nil)
        rebuild()
    }

    /// The drawer leaves first: it covers the page the next screen is presented from.
    private func leave(then action: (() -> Void)?) {
        guard let action else { return }
        onClose?()
        action()
    }

    @objc private func themeChanged() { refreshAppearance() }

    /// Both change signals land here. The content's own blocks repaint themselves; what is
    /// left at this level is the surface behind them.
    func refreshAppearance() {
        palette = ThemeStore.palette(trait: traitCollection)
        view.backgroundColor = palette.sidebar
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        guard traitCollection.hasDifferentColorAppearance(comparedTo: previous) else { return }
        refreshAppearance()
    }

    // MARK: - State

    /// The team state flattened into what the drawer draws: main Bots head the grid, every
    /// other Bot and room is a conversation. One call, because a drawer that shows half the
    /// picture is worse than an empty one.
    func rebuild() {
        drawer.configure(deviceName: deviceName, connected: connected,
                         conversations: conversations(), current: current, agents: agents())
    }

    private func mainIDs() -> Set<String> {
        if case .array(let ids)? = state["mainBotIds"] {
            return Set(ids.compactMap(\.stringValue))
        }
        return Set([state["mainBotId"]?.stringValue].compactMap { $0 })
    }

    private func botList() -> [JSONValue] {
        if case .array(let values)? = state["bots"] { return values }
        return []
    }

    private func roomList() -> [JSONValue] {
        if case .array(let values)? = state["rooms"] { return values }
        return []
    }

    private func conversations() -> [SidebarConversation] {
        let mains = mainIDs()
        let others = botList()
            .filter { !mains.contains($0["id"]?.stringValue ?? "") }
            .compactMap { conversation($0, kind: .bot) }
        return others + roomList().compactMap { conversation($0, kind: .room) }
    }

    private func agents() -> [SidebarAgent] {
        let mains = mainIDs()
        return botList()
            .filter { mains.contains($0["id"]?.stringValue ?? "") }
            .compactMap { value in
                guard let id = value["id"]?.stringValue,
                      value["hidden"] != .bool(true) else { return nil }
                return SidebarAgent(
                    target: ChatTarget(kind: .bot, id: id, name: value["name"]?.stringValue ?? id),
                    look: CharacterMarks.Look(bot: value))
            }
    }

    /// A hidden entry is one the computer keeps out of its own list; the drawer follows the
    /// same rule. lastAt is the wire's milliseconds, which is what the row's time reads.
    private func conversation(_ value: JSONValue, kind: ChatTarget.Kind) -> SidebarConversation? {
        guard let id = value["id"]?.stringValue, value["hidden"] != .bool(true) else { return nil }
        let target = ChatTarget(kind: kind, id: id, name: value["name"]?.stringValue ?? id)
        return SidebarConversation(
            target: target,
            look: CharacterMarks.Look(bot: value),
            members: kind == .room ? CharacterMarks.Look.members(of: value, team: state) : [],
            lastAt: Double(value["lastAt"]?.intValue ?? value["createdAt"]?.intValue ?? 0),
            pinned: value["pinned"] == .bool(true))
    }
}
