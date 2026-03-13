//
//  NoteInterpreterApp.swift
//  NoteInterpreter
//
//  Created by Christian Nyamekye on 3/13/26.
//

import SwiftUI
import SwiftData

@main
struct NoteInterpreterApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // SwiftData: registers Extraction model and creates the SQLite DB.
        // All child views can access @Environment(\.modelContext) and @Query.
        .modelContainer(for: Extraction.self)
    }
}
