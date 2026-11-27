import UIKit

/// The chat page's composer: a thin host for zen's `ComposerHostView`.
///
/// Nothing is drawn here. The capsule, its glass, the placeholder, the plus and the
/// primary button all belong to `ZenComposer/Conversation/ComposerHostView.swift`; this
/// type only carries the chat page's state into its `Configuration` and reports the
/// clearance it asks for back to the caller.
final class NativeComposerView: UIView {
    var onSend: ((String, [String]) -> Void)?
    var onStop: (() -> Void)?
    // TODO: host hook — zen's plus opens its own action menu; the photo picker is not
    // reachable from the ported surface yet (see PORTING.md, "输入框全屏接入").
    var onAddPhoto: (() -> Void)?
    var onHeightChange: ((CGFloat) -> Void)?
    var onExpandedChange: ((Bool) -> Void)?

    let host: ComposerHostView

    var editor: UITextView { host.editor }

    var isExpanded: Bool { state == .editing }

    var canSend = false { didSet { apply() } }
    /// Chat.tsx:502: the plus is drawn only when the host listed "send-images".
    var canAttach = false { didSet { apply() } }
    var running = false { didSet { apply() } }

    private var draft = ComposerDraftState(
        text: "",
        selection: ComposerSelection(range: 0..<0),
        references: [],
        attachments: [],
        presentationState: .resting
    )
    private var state: ComposerPresentationState = .resting

    override init(frame: CGRect) {
        host = ComposerHostView(frame: .zero)
        super.init(frame: frame)
        backgroundColor = .clear
        host.translatesAutoresizingMaskIntoConstraints = false
        addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: leadingAnchor),
            host.trailingAnchor.constraint(equalTo: trailingAnchor),
            host.topAnchor.constraint(equalTo: topAnchor),
            host.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        apply()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// zen resolves the presentation from what the field holds, not from a first-responder
    /// probe alone: a draft or a quote keeps the card open after the keyboard leaves.
    private func resolveState() -> ComposerPresentationState {
        if host.editor.isFirstResponder { return .editing }
        if !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .editing }
        if !draft.references.isEmpty { return .editing }
        return .resting
    }

    private var hasDraft: Bool {
        !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !draft.attachments.isEmpty
    }

    private func primaryAction() -> ComposerPrimaryAction {
        if running { return .stop(runID: "", enabled: true) }
        if hasDraft { return .send(enabled: canSend) }
        return .none
    }

    private func apply() {
        let next = resolveState()
        if next != state {
            state = next
            onExpandedChange?(next == .editing)
        }
        host.configure(ComposerHostView.Configuration(
            text: draft.text,
            selection: draft.selection,
            state: next,
            collapseProgress: .expanded,
            font: ZenTypography.uiFont(for: .interfaceBody),
            showsPlus: canAttach,
            primary: primaryAction(),
            models: [],
            selectedModelID: nil,
            errorMessage: nil,
            references: draft.references,
            onRemoveQuote: { _ in },              // TODO: host hook — quote shelf removal
            onAcceptQuote: { _ in },              // TODO: host hook — quote drop
            onQuotePhase: { _ in },               // TODO: host hook — quote drag phase
            onText: { [weak self] text, selection, _ in
                guard let self else { return }
                self.draft.text = text
                self.draft.selection = selection
                self.apply()
            },
            onFocus: { [weak self] _ in
                self?.apply()
            },
            onSend: { [weak self] in self?.send() },
            onStop: { [weak self] in self?.onStop?() },
            onModel: { _ in },                    // TODO: host hook — model picker
            onHeightChanged: { [weak self] height in self?.onHeightChange?(height) }
        ))
    }

    private func send() {
        guard canSend else { return }
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft.text = ""
        draft.selection = ComposerSelection(range: 0..<0)
        apply()
        onSend?(text, [])
    }

    func restoreDraft(_ text: String) {
        draft.text = text
        draft.selection = ComposerSelection(range: 0..<(text.utf16.count))
        apply()
    }

    /// Target switches and reconnects drop what was typed, as the React Native composer did.
    func clear() {
        draft = ComposerDraftState(
            text: "",
            selection: ComposerSelection(range: 0..<0),
            references: [],
            attachments: [],
            presentationState: .resting
        )
        host.editor.resignFirstResponder()
        apply()
    }

    /// TODO: host hook — zen's attachment entry goes through its action menu, so a picked
    /// photo cannot reach the draft yet.
    @discardableResult
    func addPhoto(data: Data) -> Bool {
        false
    }
}
