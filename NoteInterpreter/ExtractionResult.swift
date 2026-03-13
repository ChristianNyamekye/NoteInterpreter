//
//  ExtractionResult.swift
//  NoteInterpreter
//
//  Codable struct matching the exact JSON schema the LLM must return.
//  Separate from the @Model class because SwiftData models can't be Decodable.
//

import Foundation

struct ExtractionResult: Codable {
    let event_type: String
    let entities: Entities

    struct Entities: Codable {
        let object: String?
        let location: String?
        let medication: String?
        let time_expression: String?
    }
}
