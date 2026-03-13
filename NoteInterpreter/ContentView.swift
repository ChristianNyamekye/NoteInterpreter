//
//  ContentView.swift
//  NoteInterpreter
//
//  Root view — TabView with exactly 2 tabs as required.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            ExtractionView()
                .tabItem {
                    Label("Extract", systemImage: "text.magnifyingglass")
                }

            SavedExtractionsView()
                .tabItem {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
        }
        .tint(.blue)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Extraction.self, inMemory: true)
}
