import Foundation

public enum RoomKind: String, Codable, CaseIterable, Identifiable {
    case interiorRoom
    case exteriorZone

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .interiorRoom: return "Interior room"
        case .exteriorZone: return "Exterior zone"
        }
    }
}

public enum EvidenceKind: String, Codable, CaseIterable {
    case photo
    case transcript
    case visibleText
    case dimension

    public var title: String {
        switch self {
        case .photo: return "Photo"
        case .transcript: return "Spoken note"
        case .visibleText: return "Visible text"
        case .dimension: return "Manual dimension"
        }
    }
}

public struct Evidence: Identifiable, Codable, Equatable {
    public var id: UUID
    public var kind: EvidenceKind
    public var title: String
    public var content: String
    public var localAssetName: String?
    public var isSelectedForCloud: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        kind: EvidenceKind,
        title: String,
        content: String,
        localAssetName: String? = nil,
        isSelectedForCloud: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.content = content
        self.localAssetName = localAssetName
        self.isSelectedForCloud = isSelectedForCloud
        self.createdAt = createdAt
    }
}

public enum ScopeCategory: String, Codable, CaseIterable, Identifiable {
    case surface
    case preparation
    case finish
    case exclusion

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .surface: return "Included surface"
        case .preparation: return "Preparation"
        case .finish: return "Coats or finish"
        case .exclusion: return "Exclusion"
        }
    }
}

public enum ScopeConfidence: String, Codable, CaseIterable, Identifiable {
    case certain
    case uncertain
    case unsupported

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .certain: return "Supported"
        case .uncertain: return "Needs confirmation"
        case .unsupported: return "Unsupported"
        }
    }
}

public enum ScopeOrigin: String, Codable {
    case manual
    case assistedDraft
}

public struct ScopeItem: Identifiable, Codable, Equatable {
    public var id: UUID
    public var category: ScopeCategory
    public var detail: String
    public var sourceIDs: [UUID]
    public var confidence: ScopeConfidence
    public var origin: ScopeOrigin
    public var wasEdited: Bool
    public var createdAt: Date
    public var modifiedAt: Date

    public init(
        id: UUID = UUID(),
        category: ScopeCategory,
        detail: String,
        sourceIDs: [UUID] = [],
        confidence: ScopeConfidence = .certain,
        origin: ScopeOrigin = .manual,
        wasEdited: Bool = false,
        createdAt: Date = Date(),
        modifiedAt: Date = Date()
    ) {
        self.id = id
        self.category = category
        self.detail = detail
        self.sourceIDs = sourceIDs
        self.confidence = confidence
        self.origin = origin
        self.wasEdited = wasEdited
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}

public enum QuestionStatus: String, Codable, CaseIterable, Identifiable {
    case unresolved
    case resolved
    case deferred

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .unresolved: return "Open"
        case .resolved: return "Resolved"
        case .deferred: return "Deferred"
        }
    }
}

public struct OpenQuestion: Identifiable, Codable, Equatable {
    public var id: UUID
    public var text: String
    public var status: QuestionStatus
    public var resolution: String
    public var sourceIDs: [UUID]

    public init(
        id: UUID = UUID(),
        text: String,
        status: QuestionStatus = .unresolved,
        resolution: String = "",
        sourceIDs: [UUID] = []
    ) {
        self.id = id
        self.text = text
        self.status = status
        self.resolution = resolution
        self.sourceIDs = sourceIDs
    }
}

public struct RoomScope: Identifiable, Codable, Equatable {
    public var id: UUID
    public var name: String
    public var kind: RoomKind
    public var evidence: [Evidence]
    public var scopeItems: [ScopeItem]
    public var questions: [OpenQuestion]

    public init(
        id: UUID = UUID(),
        name: String,
        kind: RoomKind,
        evidence: [Evidence] = [],
        scopeItems: [ScopeItem] = [],
        questions: [OpenQuestion] = []
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.evidence = evidence
        self.scopeItems = scopeItems
        self.questions = questions
    }
}

public struct ConfirmedScope: Codable, Equatable {
    public var confirmedAt: Date
    public var rooms: [RoomScope]

    public init(confirmedAt: Date = Date(), rooms: [RoomScope]) {
        self.confirmedAt = confirmedAt
        self.rooms = rooms
    }
}

public struct Walkthrough: Identifiable, Codable, Equatable {
    public var id: UUID
    public var title: String
    public var addressNote: String
    public var createdAt: Date
    public var updatedAt: Date
    public var rooms: [RoomScope]
    public var confirmedScope: ConfirmedScope?

    public init(
        id: UUID = UUID(),
        title: String,
        addressNote: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        rooms: [RoomScope] = [],
        confirmedScope: ConfirmedScope? = nil
    ) {
        self.id = id
        self.title = title
        self.addressNote = addressNote
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.rooms = rooms
        self.confirmedScope = confirmedScope
    }

    public var hasUnconfirmedChanges: Bool {
        guard let confirmedScope = confirmedScope else { return false }
        return rooms != confirmedScope.rooms
    }
}

public struct DraftRequestPreview: Codable, Equatable {
    public var walkthroughID: UUID
    public var projectTitle: String
    public var rooms: [DraftRequestRoom]

    public init(walkthroughID: UUID, projectTitle: String, rooms: [DraftRequestRoom]) {
        self.walkthroughID = walkthroughID
        self.projectTitle = projectTitle
        self.rooms = rooms
    }
}

public struct DraftRequestRoom: Codable, Equatable {
    public var roomID: UUID
    public var roomName: String
    public var evidence: [DraftRequestEvidence]

    public init(roomID: UUID, roomName: String, evidence: [DraftRequestEvidence]) {
        self.roomID = roomID
        self.roomName = roomName
        self.evidence = evidence
    }
}

public struct DraftRequestEvidence: Codable, Equatable {
    public var evidenceID: UUID
    public var kind: EvidenceKind
    public var reviewedText: String
    public var localAssetName: String?

    public init(evidenceID: UUID, kind: EvidenceKind, reviewedText: String, localAssetName: String?) {
        self.evidenceID = evidenceID
        self.kind = kind
        self.reviewedText = reviewedText
        self.localAssetName = localAssetName
    }
}

public struct AssistedDraftResponse: Codable, Equatable {
    public var rooms: [AssistedRoomDraft]

    public init(rooms: [AssistedRoomDraft]) {
        self.rooms = rooms
    }
}

public struct AssistedRoomDraft: Codable, Equatable {
    public var roomID: UUID
    public var items: [ScopeItem]
    public var questions: [OpenQuestion]

    public init(roomID: UUID, items: [ScopeItem], questions: [OpenQuestion]) {
        self.roomID = roomID
        self.items = items
        self.questions = questions
    }
}
