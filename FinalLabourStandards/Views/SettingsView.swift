import SwiftUI

struct SettingsView: View {
    @AppStorage("privacyProtection") private var privacyProtection = true
    @AppStorage("autoSave") private var autoSave = true
    @AppStorage("videoQuality") private var videoQuality = "High"
    @AppStorage("analysisConfidence") private var analysisConfidence = 0.8
    
    private let videoQualityOptions = ["Low", "Medium", "High"]
    
    var body: some View {
        NavigationView {
            List {
                Section("Privacy & Security") {
                    HStack {
                        Image(systemName: "shield.fill")
                            .foregroundColor(.blue)
                            .frame(width: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Privacy Protection")
                                .font(.headline)
                            Text("Automatically blur faces in videos")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        
                        Spacer()
                        
                        Toggle("", isOn: $privacyProtection)
                    }
                    .padding(.vertical, 4)
                }
                
                Section("Video Settings") {
                    HStack {
                        Image(systemName: "video.fill")
                            .foregroundColor(.blue)
                            .frame(width: 24)
                        
                        Text("Video Quality")
                        
                        Spacer()
                        
                        Picker("Quality", selection: $videoQuality) {
                            ForEach(videoQualityOptions, id: \.self) { quality in
                                Text(quality).tag(quality)
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                    }
                    
                    HStack {
                        Image(systemName: "square.and.arrow.down.fill")
                            .foregroundColor(.blue)
                            .frame(width: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Auto Save")
                                .font(.headline)
                            Text("Automatically save videos to library")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        
                        Spacer()
                        
                        Toggle("", isOn: $autoSave)
                    }
                    .padding(.vertical, 4)
                }
                
                Section("Analysis Settings") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "brain.head.profile")
                                .foregroundColor(.blue)
                                .frame(width: 24)
                            
                            Text("Analysis Confidence Threshold")
                            
                            Spacer()
                            
                            Text("\(Int(analysisConfidence * 100))%")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        
                        Slider(value: $analysisConfidence, in: 0.5...1.0, step: 0.1)
                            .accentColor(.blue)
                    }
                    .padding(.vertical, 4)
                }
                
                Section("About") {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                            .frame(width: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Version")
                                .font(.headline)
                            Text("1.0.0")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        
                        Spacer()
                    }
                    .padding(.vertical, 4)
                    
                    HStack {
                        Image(systemName: "doc.text.fill")
                            .foregroundColor(.blue)
                            .frame(width: 24)
                        
                        Text("Privacy Policy")
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding(.vertical, 4)
                    
                    HStack {
                        Image(systemName: "questionmark.circle.fill")
                            .foregroundColor(.blue)
                            .frame(width: 24)
                        
                        Text("Help & Support")
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

#Preview {
    SettingsView()
} 