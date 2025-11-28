//
//  ContentView.swift
//  FinalLabourStandards
//
//  Created by Sean Stark on 27/7/2025.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var selectedTab = 0
    @State private var navigateToReview = false
    @State private var completedAnalysis: VideoAnalysis?
    
    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                CameraView(navigateToReview: $navigateToReview, completedAnalysis: $completedAnalysis)
                    .navigationDestination(isPresented: $navigateToReview) {
                        if let analysis = completedAnalysis {
                            AssessmentView(videoAnalysis: analysis)
                        }
                    }
            }
            .tabItem {
                Image(systemName: "video.fill")
                Text("Capture")
            }
            .tag(0)

            NavigationStack {
                LibraryView()
            }
            .tabItem {
                Image(systemName: "folder.fill")
                Text("Library")
            }
            .tag(1)

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Image(systemName: "gearshape.fill")
                Text("Settings")
            }
            .tag(2)
        }
        .accentColor(.blue)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: VideoAnalysis.self, inMemory: true)
}
