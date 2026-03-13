//
//  SavedExtractionsView.swift
//  NoteInterpreter
//
//  Tab 2: List of all saved extractions with swipe-to-delete.
//

import SwiftUI
import SwiftData

struct SavedExtractionsView: View {
    @Query(sort: \Extraction.createdAt, order: .reverse)
    private var extractions: [Extraction]

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            Group {
                if extractions.isEmpty {
                    ContentUnavailableView {
                        Label("No Extractions Yet", systemImage: "text.magnifyingglass")
                    } description: {
                        Text("Go to the Extract tab to analyze a sentence.\nResults are saved automatically.")
                    }
                } else {
                    List {
                        ForEach(extractions) { extraction in
                            ExtractionRow(extraction: extraction)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        }
                        .onDelete(perform: deleteExtractions)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("History")
            .background(Color(.systemGroupedBackground))
        }
    }

    private func deleteExtractions(at offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                modelContext.delete(extractions[index])
            }
            // Explicit save so deletion persists even if app is force-quit
            try? modelContext.save()
        }
    }
}

// MARK: - Row Component

struct ExtractionRow: View {
    let extraction: Extraction

    private var eventColor: Color {
        switch extraction.eventType {
        case "object_location": .green
        case "medication_intake": .blue
        default: .secondary
        }
    }

    private var eventIcon: String {
        switch extraction.eventType {
        case "object_location": "mappin.and.ellipse"
        case "medication_intake": "pill.fill"
        default: "questionmark.circle"
        }
    }

    private var eventLabel: String {
        switch extraction.eventType {
        case "object_location": "Object Location"
        case "medication_intake": "Medication Intake"
        default: "Unknown"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            // Color accent bar
            RoundedRectangle(cornerRadius: 2)
                .fill(eventColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 8) {
                // Original sentence
                Text(extraction.inputSentence)
                    .font(.body)
                    .lineLimit(2)

                // Event type badge
                HStack(spacing: 4) {
                    Image(systemName: eventIcon)
                    Text(eventLabel)
                }
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(eventColor.opacity(0.12), in: Capsule())
                .foregroundStyle(eventColor)

                // Extracted entities as pills
                FlowLayout(spacing: 8) {
                    if let obj = extraction.objectEntity {
                        EntityChip(icon: "cube.fill", label: "Object", value: obj, color: .green)
                    }
                    if let loc = extraction.locationEntity {
                        EntityChip(icon: "location.fill", label: "Location", value: loc, color: .orange)
                    }
                    if let med = extraction.medicationEntity {
                        EntityChip(icon: "pill.fill", label: "Medication", value: med, color: .blue)
                    }
                    if let time = extraction.timeExpression {
                        EntityChip(icon: "clock.fill", label: "Time", value: time, color: .purple)
                    }
                }

                // Timestamp (minutes only, no seconds)
                Text(extraction.createdAt.formattedAge())
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }
}

// MARK: - Entity Chip

struct EntityChip: View {
    let icon: String
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(color)
            Text(value)
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.08), in: Capsule())
    }
}

// MARK: - Simple flow layout for entity chips

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(in: proposal.width ?? 0, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(in: bounds.width, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func layout(in width: CGFloat, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var maxHeight: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            maxHeight = max(maxHeight, y + rowHeight)
        }

        return (CGSize(width: width, height: maxHeight), positions)
    }
}

// MARK: - Date Formatting

extension Date {
    /// Shows "Just now", "X min ago", or a short date/time — never seconds.
    func formattedAge() -> String {
        let minutes = Int(Date.now.timeIntervalSince(self) / 60)

        if minutes < 1 { return "Just now" }
        if minutes < 60 { return "\(minutes) min ago" }

        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }

        // Older than 24h: show date
        return self.formatted(date: .abbreviated, time: .shortened)
    }
}

// MARK: - Preview

#Preview {
    SavedExtractionsView()
        .modelContainer(for: Extraction.self, inMemory: true)
}
