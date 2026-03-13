//
//  SettingsSheet.swift
//  NoteInterpreter
//
//  API key entry and provider selection. Opens as a sheet from the gear icon.
//  Uses @AppStorage (UserDefaults) for config — separate from SwiftData.
//

import SwiftUI

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("api_key") private var apiKey = "API-KEY"
    @AppStorage("provider") private var provider = "openai"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Paste your API key", text: $apiKey)
                        .textContentType(.none)
                        .autocorrectionDisabled()

                    if apiKey == "API-KEY" || apiKey.isEmpty {
                        Label("Required to use the app", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("API Key")
                } footer: {
                    Text("Your key is stored only on this device.")
                }

                Section("Provider") {
                    Picker("AI Provider", selection: $provider) {
                        Text("OpenAI").tag("openai")
                        Text("Anthropic").tag("anthropic")
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    HStack {
                        Text("Provider")
                        Spacer()
                        Text(provider == "openai" ? "OpenAI (gpt-4o-mini)" : "Anthropic (Claude Sonnet)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Storage")
                        Spacer()
                        Text("SwiftData (SQLite)")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    SettingsSheet()
}
