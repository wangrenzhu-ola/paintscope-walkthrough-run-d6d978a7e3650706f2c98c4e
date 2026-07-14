import Foundation
import UIKit

enum DraftServiceError: LocalizedError {
    case unavailable
    case invalidEndpoint
    case noSelectedEvidence
    case invalidResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Assisted drafting is not configured. Continue with the manual scope editor."
        case .invalidEndpoint:
            return "The secure draft service must use an HTTPS address."
        case .noSelectedEvidence:
            return "Select at least one reviewed source before requesting a draft."
        case .invalidResponse:
            return "The assisted draft could not be verified. Your local evidence is unchanged."
        case .transport(let message):
            return "The assisted draft is unavailable: \(message) Your local evidence is unchanged."
        }
    }
}

final class KimiDraftService {
    static let endpointKey = "secureDraftServiceURL"

    struct RequestEnvelope: Codable {
        let schemaVersion: String
        let instruction: String
        let preview: DraftRequestPreview
        let images: [ImagePayload]

        enum CodingKeys: String, CodingKey {
            case schemaVersion = "schema_version"
            case instruction
            case preview
            case images
        }
    }

    struct ImagePayload: Codable {
        let evidenceID: UUID
        let mediaType: String
        let base64Data: String

        enum CodingKeys: String, CodingKey {
            case evidenceID = "evidence_id"
            case mediaType = "media_type"
            case base64Data = "base64_data"
        }
    }

    func requestDraft(
        for walkthrough: Walkthrough,
        completion: @escaping (Result<AssistedDraftResponse, DraftServiceError>) -> Void
    ) {
        let preview = ScopeEngine.requestPreview(for: walkthrough)
        guard !preview.rooms.isEmpty else {
            completion(.failure(.noSelectedEvidence))
            return
        }
        guard
            let rawEndpoint = UserDefaults.standard.string(forKey: Self.endpointKey),
            let endpoint = URL(string: rawEndpoint),
            endpoint.scheme?.lowercased() == "https"
        else {
            completion(.failure(.unavailable))
            return
        }

        let images = preview.rooms
            .flatMap(\.evidence)
            .compactMap { source -> ImagePayload? in
                guard source.kind == .photo,
                      let data = MediaStore.shared.data(named: source.localAssetName) else { return nil }
                return ImagePayload(
                    evidenceID: source.evidenceID,
                    mediaType: "image/jpeg",
                    base64Data: data.base64EncodedString()
                )
            }
        let envelope = RequestEnvelope(
            schemaVersion: "paintscope.kimi-draft-request.v1",
            instruction: "Return painting scope items and missing-decision questions grouped by room. Every item must cite evidence_id values. Never infer prices, dimensions, materials, hazards, or unstated inclusions. Mark uncertainty explicitly.",
            preview: preview,
            images: images
        )

        do {
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.timeoutInterval = 45
            request.httpBody = try JSONEncoder().encode(envelope)
            URLSession.shared.dataTask(with: request) { data, response, error in
                let result: Result<AssistedDraftResponse, DraftServiceError>
                if let error = error {
                    result = .failure(.transport(error.localizedDescription))
                } else if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    result = .failure(.transport("service returned \(http.statusCode)."))
                } else if let data = data,
                          let decoded = try? JSONDecoder().decode(AssistedDraftResponse.self, from: data),
                          Self.responseIsSourceLinked(decoded, preview: preview) {
                    result = .success(decoded)
                } else {
                    result = .failure(.invalidResponse)
                }
                DispatchQueue.main.async { completion(result) }
            }.resume()
        } catch {
            completion(.failure(.transport(error.localizedDescription)))
        }
    }

    private static func responseIsSourceLinked(
        _ response: AssistedDraftResponse,
        preview: DraftRequestPreview
    ) -> Bool {
        let validRoomIDs = Set(preview.rooms.map(\.roomID))
        let validEvidenceIDs = Set(preview.rooms.flatMap(\.evidence).map(\.evidenceID))
        return response.rooms.allSatisfy { room in
            validRoomIDs.contains(room.roomID) &&
            room.items.allSatisfy { item in
                !item.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                !item.sourceIDs.isEmpty &&
                Set(item.sourceIDs).isSubset(of: validEvidenceIDs) &&
                item.origin == .assistedDraft
            } &&
            room.questions.allSatisfy { Set($0.sourceIDs).isSubset(of: validEvidenceIDs) }
        }
    }
}
