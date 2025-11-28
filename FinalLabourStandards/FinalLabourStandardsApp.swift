//
//  FinalLabourStandardsApp.swift
//  FinalLabourStandards
//
//  Created by Sean Stark on 27/7/2025.
//

import SwiftUI
import SwiftData

@main
struct FinalLabourStandardsApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            VideoAnalysis.self,
            Movement.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, allowsSave: true)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            print("SwiftData initialization error: \(error)")
            // Fallback to in-memory only if persistent storage fails
            let fallbackConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [fallbackConfig])
            } catch {
                fatalError("Could not create ModelContainer: \(error)")
            }
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
