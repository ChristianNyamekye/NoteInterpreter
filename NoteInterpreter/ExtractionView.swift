//
//  ExtractionView.swift
//  NoteInterpreter
//
//  Tab 1: User enters a sentence → taps Extract → sees structured result.
//

import SwiftUI
import SwiftData

struct ExtractionView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var inputText = ""
    @State private var currentResults: [(sentence: String, result: ExtractionResult)] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showSettings = false

    @AppStorage("api_key") private var apiKey = "API-KEY"
    @AppStorage("provider") private var provider = "openai"

    private var canExtract: Bool {
        !inputText.trimmingCharacters(in: .whitespaces).isEmpty
        && !isLoading
        && apiKey != "API-KEY" && !apiKey.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // MARK: - Header
                    VStack(spacing: 6) {
                        Image(systemName: "brain.head.profile.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.blue.gradient)

                        Text("Memory Note Interpreter")
                            .font(.title3.weight(.semibold))

                        Text("Enter a sentence to extract structured information")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 8)

                    // MARK: - Input Card
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Sentence", systemImage: "text.quote")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)

                        TextField("e.g. I put my keys on the kitchen table",
                                  text: $inputText, axis: .vertical)
                            .lineLimit(2...5)
                            .padding(12)
                            .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 10))

                        Button {
                            performExtraction()
                        } label: {
                            HStack(spacing: 8) {
                                if isLoading {
                                    ProgressView()
                                        .tint(.white)
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: "sparkle.magnifyingglass")
                                }
                                Text(isLoading ? "Analyzing..." : "Extract")
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                canExtract
                                    ? AnyShapeStyle(LinearGradient(colors: [.blue, .indigo], startPoint: .leading, endPoint: .trailing))
                                    : AnyShapeStyle(Color.gray.opacity(0.3)),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .foregroundStyle(.white)
                        }
                        .disabled(!canExtract)

                        if apiKey == "API-KEY" || apiKey.isEmpty {
                            Label("Set your API key in Settings first", systemImage: "key.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(16)
                    .background(.background, in: RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
                    .padding(.horizontal)

                    // MARK: - Result Cards
                    ForEach(Array(currentResults.enumerated()), id: \.offset) { _, item in
                        ResultCard(sentence: item.sentence, result: item.result)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .padding(.horizontal)
                    }

                    Spacer(minLength: 40)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Extract")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gear")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
            }
            .alert("Error",
                   isPresented: Binding(
                       get: { errorMessage != nil },
                       set: { if !$0 { errorMessage = nil } }
                   )) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: - Extraction Logic

    private func performExtraction() {
        let sentence = inputText.trimmingCharacters(in: .whitespaces)
        inputText = ""
        isLoading = true
        errorMessage = nil

        Task {
            do {
                let results = try await ExtractionService.extract(
                    sentence: sentence,
                    apiKey: apiKey,
                    provider: provider
                )

                withAnimation(.spring(duration: 0.4)) {
                    currentResults = results.map { (sentence, $0) }
                }

                // Save each extraction to SwiftData
                for result in results {
                    let extraction = Extraction(inputSentence: sentence, result: result)
                    modelContext.insert(extraction)
                }
                try? modelContext.save()

            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

// MARK: - Result Card

struct ResultCard: View {
    let sentence: String
    let result: ExtractionResult

    private var eventColor: Color {
        switch result.event_type {
        case "object_location": .green
        case "medication_intake": .blue
        default: .secondary
        }
    }

    private var eventIcon: String {
        switch result.event_type {
        case "object_location": "mappin.and.ellipse"
        case "medication_intake": "pill.fill"
        default: "questionmark.circle"
        }
    }

    private var eventLabel: String {
        switch result.event_type {
        case "object_location": "Object Location"
        case "medication_intake": "Medication Intake"
        default: "Unknown"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            // Color accent bar on the left edge
            RoundedRectangle(cornerRadius: 2)
                .fill(eventColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 12) {
                // Original sentence
                Text("\"\(sentence)\"")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .italic()

                // Event type badge
                HStack(spacing: 6) {
                    Image(systemName: eventIcon)
                    Text(eventLabel)
                        .fontWeight(.semibold)
                }
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(eventColor.opacity(0.12), in: Capsule())
                .foregroundStyle(eventColor)

                // Entity rows
                VStack(alignment: .leading, spacing: 8) {
                    if let obj = result.entities.object {
                        EntityRow(label: "Object", value: obj, icon: "cube.fill", color: .green)
                    }
                    if let loc = result.entities.location {
                        EntityRow(label: "Location", value: loc, icon: "location.fill", color: .orange)
                    }
                    if let med = result.entities.medication {
                        EntityRow(label: "Medication", value: med, icon: "pill.fill", color: .blue)
                    }
                    if let time = result.entities.time_expression {
                        EntityRow(label: "Time", value: time, icon: "clock.fill", color: .purple)
                    }
                }

                if result.event_type == "unknown" {
                    Text("No structured entities could be extracted.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }
}

// MARK: - Entity Row

struct EntityRow: View {
    let label: String
    let value: String
    let icon: String
    var color: Color = .blue

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 18)
                .font(.caption)
            Text(label)
                .foregroundStyle(.secondary)
                .font(.caption)
                .frame(width: 72, alignment: .leading)
            Text(value)
                .fontWeight(.medium)
                .font(.subheadline)
        }
    }
}

// MARK: - Preview

#Preview {
    ExtractionView()
        .modelContainer(for: Extraction.self, inMemory: true)
}
