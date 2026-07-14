import XCTest
@testable import PaintScopeCore

final class ScopeEngineTests: XCTestCase {
    func testRequestPreviewIncludesOnlyExplicitlySelectedEvidence() {
        let selected = Evidence(kind: .transcript, title: "Reviewed note", content: "Walls and trim", isSelectedForCloud: true)
        let privatePhoto = Evidence(kind: .photo, title: "Household member", content: "", localAssetName: "private.jpg", isSelectedForCloud: false)
        let selectedPhoto = Evidence(kind: .photo, title: "North wall", content: "", localAssetName: "north.jpg", isSelectedForCloud: true)
        let room = RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [selected, privatePhoto, selectedPhoto])
        let walkthrough = Walkthrough(title: "Oak Street", rooms: [room])

        let preview = ScopeEngine.requestPreview(for: walkthrough)

        XCTAssertEqual(preview.rooms.count, 1)
        XCTAssertEqual(preview.rooms[0].evidence.map(\.evidenceID), [selected.id, selectedPhoto.id])
        XCTAssertFalse(preview.rooms[0].evidence.contains(where: { $0.localAssetName == "private.jpg" }))
    }

    func testAssistedItemsRequireProvenanceAndCannotBeUnsupported() {
        let source = Evidence(kind: .transcript, title: "Note", content: "Trim condition uncertain")
        let missingSource = ScopeItem(category: .preparation, detail: "Prepare trim", sourceIDs: [], confidence: .uncertain, origin: .assistedDraft)
        let unsupported = ScopeItem(category: .surface, detail: "Paint cabinets", sourceIDs: [source.id], confidence: .unsupported, origin: .assistedDraft)
        let room = RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [source], scopeItems: [missingSource, unsupported])
        let walkthrough = Walkthrough(title: "Oak Street", rooms: [room])

        let issues = ScopeEngine.validationIssues(for: walkthrough)

        XCTAssertTrue(issues.contains(.assistedItemMissingSource(room: "Kitchen")))
        XCTAssertTrue(issues.contains(.unsupportedItem(room: "Kitchen")))
    }

    func testAssistedDraftKeepsRoomsSeparateAndPreservesSourceLinks() {
        let kitchenSource = Evidence(kind: .photo, title: "Kitchen walls", content: "", localAssetName: "kitchen.jpg")
        let bedroomSource = Evidence(kind: .transcript, title: "Bedroom note", content: "Walls and trim")
        let kitchen = RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [kitchenSource])
        let bedroom = RoomScope(name: "Bedroom", kind: .interiorRoom, evidence: [bedroomSource])
        let walkthrough = Walkthrough(title: "Oak Street", rooms: [kitchen, bedroom])
        let response = AssistedDraftResponse(rooms: [
            AssistedRoomDraft(
                roomID: kitchen.id,
                items: [ScopeItem(category: .surface, detail: "Kitchen walls", sourceIDs: [kitchenSource.id], origin: .assistedDraft)],
                questions: []
            ),
            AssistedRoomDraft(
                roomID: bedroom.id,
                items: [ScopeItem(category: .surface, detail: "Bedroom walls and trim", sourceIDs: [bedroomSource.id], origin: .assistedDraft)],
                questions: []
            )
        ])

        let updated = ScopeEngine.apply(response, to: walkthrough)

        XCTAssertEqual(updated.rooms[0].scopeItems.map(\.detail), ["Kitchen walls"])
        XCTAssertEqual(updated.rooms[0].scopeItems[0].sourceIDs, [kitchenSource.id])
        XCTAssertEqual(updated.rooms[1].scopeItems.map(\.detail), ["Bedroom walls and trim"])
        XCTAssertEqual(updated.rooms[1].scopeItems[0].sourceIDs, [bedroomSource.id])
    }

    func testAssistedResponseRejectsCrossRoomSourcesAndUnsupportedClaims() {
        let kitchenSource = Evidence(kind: .transcript, title: "Kitchen note", content: "Walls are 12 feet wide", isSelectedForCloud: true)
        let bedroomSource = Evidence(kind: .transcript, title: "Bedroom note", content: "Trim is uncertain", isSelectedForCloud: true)
        let kitchen = RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [kitchenSource])
        let bedroom = RoomScope(name: "Bedroom", kind: .interiorRoom, evidence: [bedroomSource])
        let walkthrough = Walkthrough(title: "Oak Street", rooms: [kitchen, bedroom])
        let preview = ScopeEngine.requestPreview(for: walkthrough)

        let crossRoom = AssistedDraftResponse(rooms: [
            AssistedRoomDraft(
                roomID: kitchen.id,
                items: [ScopeItem(category: .surface, detail: "Paint walls", sourceIDs: [bedroomSource.id], origin: .assistedDraft)],
                questions: []
            )
        ])
        let commercial = AssistedDraftResponse(rooms: [
            AssistedRoomDraft(
                roomID: kitchen.id,
                items: [ScopeItem(category: .surface, detail: "Paint walls for $800", sourceIDs: [kitchenSource.id], origin: .assistedDraft)],
                questions: []
            )
        ])
        let inventedDimension = AssistedDraftResponse(rooms: [
            AssistedRoomDraft(
                roomID: kitchen.id,
                items: [ScopeItem(category: .surface, detail: "Paint the 14 foot wall", sourceIDs: [kitchenSource.id], origin: .assistedDraft)],
                questions: []
            )
        ])

        XCTAssertFalse(ScopeEngine.responseIsSourceLinkedAndBounded(crossRoom, preview: preview))
        XCTAssertFalse(ScopeEngine.responseIsSourceLinkedAndBounded(commercial, preview: preview))
        XCTAssertFalse(ScopeEngine.responseIsSourceLinkedAndBounded(inventedDimension, preview: preview))
    }

    func testAssistedResponseAcceptsSupportedDimensionsAndLeavesQuestionsOpen() {
        let source = Evidence(kind: .transcript, title: "Kitchen note", content: "Walls are 12 feet wide; cabinets were not discussed", isSelectedForCloud: true)
        let room = RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [source])
        let preview = ScopeEngine.requestPreview(for: Walkthrough(title: "Oak Street", rooms: [room]))
        let valid = AssistedDraftResponse(rooms: [
            AssistedRoomDraft(
                roomID: room.id,
                items: [ScopeItem(category: .surface, detail: "Paint the 12 foot wall", sourceIDs: [source.id], origin: .assistedDraft)],
                questions: [OpenQuestion(text: "Are cabinets included?", sourceIDs: [source.id])]
            )
        ])
        let silentlyResolved = AssistedDraftResponse(rooms: [
            AssistedRoomDraft(
                roomID: room.id,
                items: [],
                questions: [OpenQuestion(text: "Are cabinets included?", status: .resolved, resolution: "No", sourceIDs: [source.id])]
            )
        ])

        XCTAssertTrue(ScopeEngine.responseIsSourceLinkedAndBounded(valid, preview: preview))
        XCTAssertFalse(ScopeEngine.responseIsSourceLinkedAndBounded(silentlyResolved, preview: preview))
    }

    func testUncertaintyAndMissingCabinetDecisionRemainVisible() {
        let note = Evidence(kind: .transcript, title: "Kitchen note", content: "Trim condition uncertain")
        let trim = ScopeItem(
            category: .preparation,
            detail: "Confirm trim preparation after inspection",
            sourceIDs: [note.id],
            confidence: .uncertain,
            origin: .assistedDraft
        )
        let cabinets = OpenQuestion(
            text: "Are cabinets included?",
            status: .unresolved,
            sourceIDs: [note.id]
        )
        let walkthrough = Walkthrough(
            title: "Oak Street",
            rooms: [RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [note], scopeItems: [trim], questions: [cabinets])]
        )

        XCTAssertEqual(walkthrough.rooms[0].scopeItems[0].confidence, .uncertain)
        XCTAssertEqual(walkthrough.rooms[0].questions[0].text, "Are cabinets included?")
        XCTAssertEqual(walkthrough.rooms[0].questions[0].status, .unresolved)
    }

    func testEditingDeletingResolvingAndConfirmingPersistsOnlyCurrentVersion() throws {
        let source = Evidence(kind: .transcript, title: "Note", content: "Walls, not cabinets")
        let kept = ScopeItem(category: .surface, detail: "Paint kitchen walls", sourceIDs: [source.id], origin: .assistedDraft, wasEdited: true)
        let resolved = OpenQuestion(text: "Are cabinets included?", status: .resolved, resolution: "No", sourceIDs: [source.id])
        let room = RoomScope(name: "Kitchen", kind: .interiorRoom, evidence: [source], scopeItems: [kept], questions: [resolved])
        let draft = Walkthrough(title: "Oak Street", rooms: [room])

        let confirmed = try ScopeEngine.confirm(draft, at: Date(timeIntervalSince1970: 1234))

        XCTAssertEqual(confirmed.confirmedScope?.rooms[0].scopeItems, [kept])
        XCTAssertEqual(confirmed.confirmedScope?.rooms[0].questions, [resolved])
        XCTAssertEqual(confirmed.confirmedScope?.confirmedAt, Date(timeIntervalSince1970: 1234))
    }

    func testManualOfflineScopeCanConfirmWithoutAssistedService() throws {
        let manual = ScopeItem(category: .surface, detail: "Paint bedroom walls", origin: .manual)
        let room = RoomScope(name: "Bedroom", kind: .interiorRoom, scopeItems: [manual])
        let draft = Walkthrough(title: "Pine Street", rooms: [room])

        let confirmed = try ScopeEngine.confirm(draft)

        XCTAssertNotNil(confirmed.confirmedScope)
        XCTAssertEqual(confirmed.confirmedScope?.rooms[0].scopeItems[0].origin, .manual)
    }

    func testDeferredQuestionRequiresVisibleReason() {
        let item = ScopeItem(category: .surface, detail: "Paint walls")
        let question = OpenQuestion(text: "Which sheen?", status: .deferred, resolution: "")
        let room = RoomScope(name: "Bedroom", kind: .interiorRoom, scopeItems: [item], questions: [question])

        XCTAssertEqual(
            ScopeEngine.validationIssues(for: Walkthrough(title: "Pine Street", rooms: [room])),
            [.unresolvedQuestionMissingReason(room: "Bedroom")]
        )
    }

    func testShareUsesConfirmedSnapshotAndNeverIntroducesCommercialFields() throws {
        var draft = Walkthrough(
            title: "Oak Street",
            rooms: [RoomScope(
                name: "Kitchen",
                kind: .interiorRoom,
                scopeItems: [
                    ScopeItem(category: .surface, detail: "Walls"),
                    ScopeItem(category: .preparation, detail: "Fill nail holes"),
                    ScopeItem(category: .exclusion, detail: "Cabinets")
                ],
                questions: [OpenQuestion(text: "Confirm trim sheen")]
            )]
        )
        XCTAssertNil(ScopeEngine.shareText(for: draft))
        draft = try ScopeEngine.confirm(draft)

        let text = try XCTUnwrap(ScopeEngine.shareText(for: draft))

        XCTAssertTrue(text.contains("KITCHEN"))
        XCTAssertTrue(text.contains("Fill nail holes"))
        XCTAssertTrue(text.contains("Cabinets"))
        XCTAssertTrue(text.contains("Confirm trim sheen"))
        XCTAssertFalse(text.localizedCaseInsensitiveContains("invoice"))
        XCTAssertFalse(text.localizedCaseInsensitiveContains("customer data"))
    }

    func testRoundTripPersistenceKeepsConfirmedSourceLinksAndDeferredQuestions() throws {
        let evidence = Evidence(kind: .visibleText, title: "Paint can label", content: "Eggshell")
        let item = ScopeItem(category: .finish, detail: "Eggshell finish", sourceIDs: [evidence.id])
        let question = OpenQuestion(text: "Confirm brand", status: .deferred, resolution: "Homeowner will reply", sourceIDs: [evidence.id])
        let room = RoomScope(name: "Hall", kind: .interiorRoom, evidence: [evidence], scopeItems: [item], questions: [question])
        let confirmed = try ScopeEngine.confirm(Walkthrough(title: "Maple Street", rooms: [room]))

        let data = try JSONEncoder().encode(confirmed)
        let reopened = try JSONDecoder().decode(Walkthrough.self, from: data)

        XCTAssertEqual(reopened, confirmed)
        XCTAssertEqual(reopened.confirmedScope?.rooms[0].scopeItems[0].sourceIDs, [evidence.id])
        XCTAssertEqual(reopened.confirmedScope?.rooms[0].questions[0].resolution, "Homeowner will reply")
    }

    func testChangesAfterConfirmationRemainAnUnconfirmedDraft() throws {
        let item = ScopeItem(category: .surface, detail: "Paint walls")
        let room = RoomScope(name: "Hall", kind: .interiorRoom, scopeItems: [item])
        let confirmed = try ScopeEngine.confirm(Walkthrough(title: "Maple Street", rooms: [room]))
        var edited = confirmed
        edited.rooms[0].scopeItems[0].detail = "Paint walls and trim"

        XCTAssertFalse(confirmed.hasUnconfirmedChanges)
        XCTAssertTrue(edited.hasUnconfirmedChanges)
        XCTAssertEqual(confirmed.confirmedScope?.rooms[0].scopeItems[0].detail, "Paint walls")
    }

    func testEmptyWalkthroughCannotConfirm() {
        let walkthrough = Walkthrough(title: "New walkthrough")

        XCTAssertEqual(ScopeEngine.validationIssues(for: walkthrough), [.noRooms])
        XCTAssertNil(ScopeEngine.shareText(for: walkthrough))
    }
}
