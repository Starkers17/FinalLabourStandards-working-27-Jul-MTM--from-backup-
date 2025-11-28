import SwiftUI
import SwiftData

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var videoAnalyses: [VideoAnalysis]
    @State private var showingDeleteAlert = false
    @State private var analysisToDelete: VideoAnalysis?
    
    var body: some View {
        NavigationView {
            VStack {
                if videoAnalyses.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "folder")
                            .font(.system(size: 60))
                            .foregroundColor(.gray)
                        
                        Text("No Analyses Yet")
                            .font(.title2)
                            .fontWeight(.medium)
                        
                        Text("Record or import videos to start analyzing movements")
                            .font(.body)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding()
                    Spacer()
                } else {
                    List {
                        ForEach(videoAnalyses) { analysis in
                            NavigationLink(destination: AssessmentView(videoAnalysis: analysis)) {
                                AnalysisRowView(analysis: analysis)
                            }
                        }
                        .onDelete(perform: deleteAnalyses)
                    }
                }
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
        }
        .alert("Delete Analysis", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                if let analysis = analysisToDelete {
                    deleteAnalysis(analysis)
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Are you sure you want to delete this analysis? This action cannot be undone.")
        }
    }
    
    private func deleteAnalyses(offsets: IndexSet) {
        for index in offsets {
            analysisToDelete = videoAnalyses[index]
            showingDeleteAlert = true
        }
    }
    
    private func deleteAnalysis(_ analysis: VideoAnalysis) {
        withAnimation {
            modelContext.delete(analysis)
        }
    }
}

struct AnalysisRowView: View {
    let analysis: VideoAnalysis
    
    var body: some View {
        HStack(spacing: 16) {
            // Video thumbnail
            ZStack {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 80, height: 60)
                    .cornerRadius(8)
                
                Image(systemName: "video.fill")
                    .font(.title2)
                    .foregroundColor(.gray)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(analysis.title)
                    .font(.headline)
                    .fontWeight(.medium)
                
                Text("\(analysis.movements.count) movements")
                    .font(.caption)
                    .foregroundColor(.gray)
                
                Text(analysis.createdAt, style: .date)
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                if analysis.privacyProtected {
                    Image(systemName: "shield.checkmark.fill")
                        .foregroundColor(.green)
                        .font(.caption)
                }
                
                Text(timeString(from: analysis.duration))
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
        .padding(.vertical, 8)
    }
    
    private func timeString(from timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval) / 60
        let seconds = Int(timeInterval) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

#Preview {
    LibraryView()
        .modelContainer(for: VideoAnalysis.self, inMemory: true)
} 