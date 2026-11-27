import XCTest
@testable import DSBot

/// What the drawer controller owns: the team state flattened into conversations and
/// agents, the open chat's check, and the host's callbacks. How a row looks is
/// SidebarDrawerContentTests' business, and the two fixed blocks are in
/// SidebarContentBlocksTests.
@MainActor
final class TeamListDrawerTests: XCTestCase {
    private func state() -> JSONValue {
        JSONValue.object([
            "mainBotIds": .array([.string("bot-1")]),
            "bots": .array([
                .object([
                    "id": .string("bot-1"), "name": .string("Warden"),
                    "role": .string("admin"), "color": .string("violet"),
                    "avatar": .object(["shape": .string("moon")]),
                    "lastAt": .number(1_700_000_000_000),
                ]),
                .object(["id": .string("bot-2"), "name": .string("Mason"),
                         "lastAt": .number(1_700_000_060_000)]),
                // The computer keeps this one out of its own list, so the drawer does too.
                .object(["id": .string("bot-3"), "name": .string("Ghost"),
                         "hidden": .bool(true), "lastAt": .number(1_700_000_120_000)]),
            ]),
            "rooms": .array([
                .object([
                    "id": .string("room-1"), "name": .string("Launch"),
                    "members": .array([.string("bot-1"), .string("bot-2")]),
                    "pinned": .bool(true), "lastAt": .number(1_700_000_030_000),
                ]),
            ]),
        ])
    }

    private func controller(current: ChatTarget? = nil) -> TeamListViewController {
        let team = TeamListViewController(state: state(), deviceName: "Studio iMac",
                                          connected: true, current: current)
        team.view.layoutIfNeeded()
        return team
    }

    private func rows(_ drawer: SidebarDrawerContent) -> [SidebarConversationRow] {
        drawer.currentRows + drawer.earlierRows
    }

    private func checked(_ drawer: SidebarDrawerContent) -> [SidebarConversationRow] {
        rows(drawer).filter(\.isCurrent)
    }

    /// The drawer is one content view and nothing else: no table, no head row, no tiles
    /// beside it.
    func testTheDrawerIsTheContentAndNothingElse() {
        let team = controller()
        XCTAssertEqual(team.view.subviews.count, 1)
        XCTAssertTrue(team.view.subviews.first === team.drawer)
    }

    /// A main Bot heads the grid; the rest are conversations. A room carries its roster so
    /// the row can draw the cluster instead of a character.
    func testMainBotsHeadTheGridAndRoomsCarryTheirRoster() {
        let team = controller()
        let drawer = team.drawer
        XCTAssertEqual(drawer.grid.visibleTiles.count, 1, "one main Bot, one tile")
        XCTAssertEqual(drawer.grid.agents.first?.target.name, "Warden")

        let all = rows(drawer)
        XCTAssertEqual(all.count, 2, "one other Bot and one room; the hidden Bot stays out")
        let room = all.first { $0.conversation?.target.name == "Launch" }?.conversation
        XCTAssertEqual(room?.members.count, 2)
        XCTAssertEqual(room?.pinned, true)
    }

    /// Pinned conversations stay at the top even with nothing open.
    func testAPinnedRoomHeadsTheFirstGroup() {
        let team = controller()
        XCTAssertEqual(team.drawer.currentRows.first?.conversation?.target.name, "Launch")
        XCTAssertEqual(team.drawer.earlierRows.count, 1)
    }

    /// The check is the open chat, and there is only ever one.
    func testTheOpenChatWearsTheOnlyCheck() {
        let team = controller(current: ChatTarget(kind: .bot, id: "bot-2", name: "Mason"))
        let marked = checked(team.drawer)
        XCTAssertEqual(marked.count, 1)
        XCTAssertEqual(marked.first?.conversation?.target.id, "bot-2")
    }

    /// Choosing a row is switching conversations: the host hears it, and the check moves
    /// without a rebuild.
    func testChoosingARowHandsTheTargetOnAndMovesTheCheck() {
        let team = controller(current: ChatTarget(kind: .bot, id: "bot-2", name: "Mason"))
        var chosen: ChatTarget?
        team.onSelect = { chosen = $0 }
        guard let row = rows(team.drawer).first(where: { $0.conversation?.target.id == "room-1" })
        else { return XCTFail("the room should be in the list") }

        row.sendActions(for: .touchUpInside)

        XCTAssertEqual(chosen?.id, "room-1")
        XCTAssertTrue(row.isCurrent)
        XCTAssertEqual(checked(team.drawer).count, 1)
    }

    /// Settings is reached from the drawer, so the drawer leaves first: the next screen is
    /// presented from the page it was covering.
    func testTheGearLeavesTheDrawerBeforeAskingTheHost() {
        let team = controller()
        var calls: [String] = []
        team.onClose = { calls.append("close") }
        team.onSettings = { calls.append("settings") }

        team.drawer.settingsGlass.button?.sendActions(for: .touchUpInside)

        XCTAssertEqual(calls, ["close", "settings"])
    }

    /// No search screen exists yet, so the button must not close the drawer for nothing.
    /// When the host gets one, this test is the one to change.
    func testSearchHoldsTheDrawerOpenWhileNoHostAnswersIt() {
        let team = controller()
        var calls: [String] = []
        team.onClose = { calls.append("close") }

        team.drawer.searchGlass.button?.sendActions(for: .touchUpInside)

        XCTAssertEqual(calls, [])
    }

    /// The page uncovers this surface, so it is the sidebar colour rather than whatever the
    /// view came with.
    func testTheSurfacePaintsTheSidebarColour() {
        let team = controller()
        XCTAssertEqual(team.view.backgroundColor,
                       ThemeStore.palette(trait: team.traitCollection).sidebar)
    }
}
