//
//  Extraction.swift
//  NoteInterpreter
//
//  SwiftData model — each row is one extraction saved to the local SQLite DB.
//

import Foundation
import SwiftData

@Model
class Extraction {
    var id: UUID
    var inputSentence: String
    var eventType: String          // "object_location" | "medication_intake" | "unknown"
    var objectEntity: String?
    var locationEntity: String?
    var medicationEntity: String?
    var timeExpression: String?
    var createdAt: Date

    /// Create from an API result + the original sentence the user typed.
    init(inputSentence: String, result: ExtractionResult) {
        self.id = UUID()
        self.inputSentence = inputSentence
        self.eventType = result.event_type
        self.objectEntity = result.entities.object
        self.locationEntity = result.entities.location
        self.medicationEntity = result.entities.medication
        self.timeExpression = result.entities.time_expression
        self.createdAt = .now
    }
}
