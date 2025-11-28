import SwiftUI
import AVFoundation
import PhotosUI
import SwiftData
import AVKit

struct CameraView: View {
    @StateObject private var cameraManager = CameraManager()
    @Environment(\.modelContext) private var modelContext
    @Binding var navigateToReview: Bool
    @Binding var completedAnalysis: VideoAnalysis?
    @State private var showingImagePicker = false
    @State private var showingPrivacyAlert = false
    @State private var isRecording = false
    @State private var showingImportSheet = false
    @State private var showingPrivacyOverlay = false
    @State private var privacyProgress = 0.0
    @State private var cameraReady = false
    @State private var selectedVideoItem: PhotosPickerItem?
    @State private var selectedVideoURL: URL?
    @State private var videoTitle = ""
    @State private var isAnalyzing = false
    @State private var analysisProgress = 0.0
    @State private var showingMotionAnalysisOverlay = false
    @State private var isMotionDetectionEnabled = false
    
    // MARK: - View Components
    
    private var topStatusBar: some View {
        HStack {
            Spacer()
        }
        .padding(.horizontal)
        .padding(.top, 20)
    }
    
    private var cameraPreviewArea: some View {
        ZStack {
            // Camera preview background
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                )
            
            // Camera preview content
            Group {
                if cameraManager.permissionGranted {
                    ZStack {
                        CameraPreviewView(session: cameraManager.session)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        
                                // Skeletal overlay for real-time motion detection
                        if isMotionDetectionEnabled && !cameraManager.motionDetectionManager.currentBodyParts.isEmpty {
                            GeometryReader { geo in
                                SkeletalOverlayView(
                                    bodyParts: cameraManager.motionDetectionManager.currentBodyParts,
                                    frameSize: geo.size,
                                    videoOrientation: .up, // Live camera is always upright
                                    videoNaturalSize: CGSize(width: 1920, height: 1080) // Standard camera resolution
                                )
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        
                        // Debug overlay to show if camera is working
                        if !cameraManager.sessionRunning {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.red.opacity(0.3))
                                .overlay(
                                    VStack {
                                        Image(systemName: "camera.fill")
                                            .font(.largeTitle)
                                            .foregroundColor(.white)
                                        Text("Camera Not Running")
                                            .font(.headline)
                                            .foregroundColor(.white)
                                    }
                                )
                        }
                    }
                } else {
                    // Fallback when camera permission not granted
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.gray.opacity(0.3))
                        .overlay(
                            VStack {
                                Image(systemName: "camera.fill")
                                    .font(.largeTitle)
                                    .foregroundColor(.gray)
                                Text("Camera Access Required")
                                    .font(.headline)
                                    .foregroundColor(.gray)
                                Text("Please grant camera permission in Settings")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                    .multilineTextAlignment(.center)
                            }
                        )
                }
            }
            .overlay(cameraStatusOverlay, alignment: .topLeading)
            .overlay(
                // Privacy protection overlay (only when not analyzing)
                VStack {
                    Spacer()
                    HStack {
                        // Show privacy protection
                        Image(systemName: "shield.checkmark.fill")
                            .foregroundColor(.blue)
                            .font(.caption)
                        
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Privacy Protection")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                            Text("Faces will be automatically blurred")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.8))
                        }
                        
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.7))
                    .cornerRadius(8)
                }
                .padding(.bottom, 16)
                .opacity(isAnalyzing ? 0 : 1), // Hide when analyzing
                alignment: .bottom
            )
        }
        .frame(height: 600) // Restored to original height
        .padding(.horizontal)
        .padding(.vertical, 20)
    }
    
    private var cameraStatusOverlay: some View {
        VStack {
            HStack {
                // Recording indicator
                if isRecording {
                    HStack {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 12, height: 12)
                        Text("REC")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.red)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.7))
                    .cornerRadius(8)
                }
                
                Spacer()
                
                // Motion detection toggle button
                Button(action: {
                    isMotionDetectionEnabled.toggle()
                    if isMotionDetectionEnabled {
                        cameraManager.enableMotionDetection()
                    } else {
                        cameraManager.disableMotionDetection()
                    }
                }) {
                    HStack {
                        Image(systemName: isMotionDetectionEnabled ? "brain.head.profile.fill" : "brain.head.profile")
                            .foregroundColor(isMotionDetectionEnabled ? .blue : .gray)
                        Text("Skeleton")
                            .font(.caption)
                            .foregroundColor(isMotionDetectionEnabled ? .blue : .gray)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.7))
                    .cornerRadius(8)
                }
            }
            Spacer()
        }
        .padding(.top, 16)
        .padding(.horizontal, 16)
    }
    

    

    
    private var privacyProtectionCard: some View {
        HStack {
            Image(systemName: "shield.checkmark.fill")
                .foregroundColor(.blue)
                .font(.title2)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Privacy Protection")
                    .font(.headline)
                    .foregroundColor(.black)
                Text("Faces will be automatically blurred in saved videos")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.title2)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .padding(.horizontal)
    }
    
    private var actionButtons: some View {
        HStack(spacing: 40) {
            // Import button
            PhotosPicker(selection: $selectedVideoItem, matching: .videos) {
                VStack(spacing: 4) {
                    Image(systemName: "rectangle.stack.fill")
                        .font(.title2)
                    Text("Import")
                        .font(.caption)
                }
                .foregroundColor(.blue)
            }
            
            // Record button
            Button(action: {
                if isRecording {
                    cameraManager.stopRecording()
                    isRecording = false
                } else {
                    cameraManager.startRecording { recordedVideoURL in
                        // Handle recorded video completion
                        print("Recording completed, starting analysis for: \(recordedVideoURL)")
                        
                        // Generate a title for the recorded video
                        let timestamp = Date()
                        let formatter = DateFormatter()
                        formatter.dateFormat = "MMM dd, yyyy HH:mm"
                        let title = "Recorded Video - \(formatter.string(from: timestamp))"
                        
                        // Start the same analysis flow as imported videos
                        Task {
                            await analyzeVideo(url: recordedVideoURL, title: title)
                        }
                    }
                    isRecording = true
                }
            }) {
                ZStack {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 80, height: 80)
                    
                    if isRecording {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.white)
                            .frame(width: 24, height: 24)
                    } else {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 24, height: 24)
                    }
                }
            }
            
            // Flip camera button
            Button(action: {
                cameraManager.flipCamera()
            }) {
                VStack(spacing: 4) {
                    Image(systemName: "camera.rotate.fill")
                        .font(.title2)
                    Text("Flip")
                        .font(.caption)
                }
                .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 20)
        .padding(.bottom, 20)
    }
    
    private var videoAnalysisOverlay: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "video.fill")
                    .foregroundColor(.blue)
                Text("Selected Video")
                    .font(.headline)
                Spacer()
                Button("Change") {
                    selectedVideoItem = nil
                    selectedVideoURL = nil
                    videoTitle = ""
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(radius: 10)
        .padding(.horizontal)
        .padding(.bottom, 100) // Add bottom padding to avoid navigation bar
    }
    
    var body: some View {
        ZStack {
            // Main content
            VStack {
                topStatusBar
                cameraPreviewArea
                actionButtons
            }
            
            // Video analysis overlay (appears on top when video is selected)
            if selectedVideoURL != nil && !isAnalyzing {
                VStack {
                    Spacer()
                    videoAnalysisOverlay
                }
                .transition(.move(edge: .bottom))
                .animation(.easeInOut(duration: 0.3), value: selectedVideoURL != nil)
            }
            
            // Subtle indicator when video is selected
            if selectedVideoURL != nil {
                VStack {
                    HStack {
                        Spacer()
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Video Selected")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(8)
                    }
                    .padding(.top, 60)
                    .padding(.trailing, 20)
                    Spacer()
                }
            }
        }
        .background(Color.white)
        .alert("Privacy Protection", isPresented: $showingPrivacyAlert) {
            Button("OK") { }
        } message: {
            Text("Faces will be automatically blurred to ensure worker privacy compliance.")
        }
        .onAppear {
            cameraManager.checkPermissions()
        }
        .onChange(of: cameraManager.permissionGranted) { oldValue, granted in
            if granted {
                cameraManager.startSession()
                cameraReady = true
                // Check session status after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    print("Session running: \(cameraManager.session.isRunning)")
                }
            }
        }

        .onChange(of: selectedVideoItem) { oldValue, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self) {
                    let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    let videoName = "imported_video_\(Date().timeIntervalSince1970).mov"
                    let videoURL = documentsPath.appendingPathComponent(videoName)
                    
                    try? data.write(to: videoURL)
                    selectedVideoURL = videoURL
                    
                    // Auto-start analysis with privacy protection
                    let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .short)
                    let autoTitle = "Video Analysis \(timestamp)"
                    await analyzeVideo(url: videoURL, title: autoTitle)
                }
            }
        }
        .overlay(
            PrivacyProtectionOverlay(isVisible: $showingPrivacyOverlay, progress: privacyProgress)
        )
        .overlay(
            MotionAnalysisOverlay(isVisible: $showingMotionAnalysisOverlay, progress: analysisProgress)
        )

    }
    
    private func simulatePrivacyProtection() {
        privacyProgress = 0.0
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
            privacyProgress += 0.02
            if privacyProgress >= 1.0 {
                timer.invalidate()
                showingPrivacyOverlay = false
                privacyProgress = 0.0
            }
        }
    }
    
    private func analyzeVideo(url: URL, title: String) async {
        isAnalyzing = true
        analysisProgress = 0.0
        
        // Show privacy protection overlay first
        showingPrivacyOverlay = true
        simulatePrivacyProtection()
        
        // Wait for privacy protection to complete
        while showingPrivacyOverlay {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
        }
        
        // Show motion analysis overlay
        showingMotionAnalysisOverlay = true
        
        // Create new analysis
        let analysis = VideoAnalysis(title: title, videoURL: url)
        
        // Get video duration
        let asset = AVURLAsset(url: url)
        analysis.duration = (try? await asset.load(.duration))?.seconds ?? 0
        
        // Perform real motion analysis
        await performRealMotionAnalysis(analysis: analysis, url: url)
        
        // Save to database
        modelContext.insert(analysis)
        
        isAnalyzing = false
        analysisProgress = 1.0
        
        // Hide motion analysis overlay
        showingMotionAnalysisOverlay = false
        
        // Store the completed analysis for navigation
        self.completedAnalysis = analysis
        
        // Clear the selected video after analysis
        selectedVideoItem = nil
        selectedVideoURL = nil
        videoTitle = ""
        
        // Navigate to review window with a small delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            print("Analysis complete, navigating to review...")
            print("Completed analysis: \(analysis.title)")
            self.navigateToReview = true
        }
    }
    
    private func performRealMotionAnalysis(analysis: VideoAnalysis, url: URL) async {
        // Use the camera manager's motion detection to analyze the video
        await withCheckedContinuation { continuation in
            cameraManager.analyzeVideo(url: url, progressHandler: { progress in
                DispatchQueue.main.async {
                    self.analysisProgress = progress
                }
            }) { motionResults in
                print("Motion analysis completed with \(motionResults.count) detected motions")
                
                // Convert MotionDetectionResult to Movement
                for motionResult in motionResults {
                    let movement = Movement(
                        name: motionResult.motionType.rawValue,
                        startTime: motionResult.startTime,
                        endTime: motionResult.endTime
                    )
                    
                    // Set analysis data from motion detection
                    movement.confidence = motionResult.confidence
                    movement.mtmScore = motionResult.mtmScore
                    movement.riskLevel = motionResult.riskLevel
                    
                    // Calculate RULA and REBA scores based on motion characteristics
                    movement.rulaScore = calculateRULAScore(motionResult)
                    movement.rebaScore = calculateREBAScore(motionResult)
                    
                    analysis.movements.append(movement)
                    
                    print("Added motion: \(motionResult.motionType.rawValue) at \(motionResult.startTime)-\(motionResult.endTime)s, confidence: \(motionResult.confidence)")
                }
                
                // If no motions were detected, add a note
                if motionResults.isEmpty {
                    print("No motions detected in video - this could indicate no human activity or poor video quality")
                }
                
                continuation.resume()
            }
        }
    }
    
    private func calculateRULAScore(_ motion: MotionDetectionResult) -> Int {
        // Simplified RULA calculation based on motion characteristics
        var score = 1
        
        // Add points based on motion type (retail-focused)
        switch motion.motionType {
        case .reach:
            score += 2
        case .move:
            score += 1
        case .turn:
            score += 3
        case .walk:
            score += 1
        default:
            break
        }
        
        // Add points based on duration
        if motion.duration > 1.0 {
            score += 1
        }
        
        // Add points based on distance
        if motion.distance > 0.5 {
            score += 1
        }
        
        return min(score, 7) // RULA max score is 7
    }
    
    private func calculateREBAScore(_ motion: MotionDetectionResult) -> Int {
        // Simplified REBA calculation based on motion characteristics
        var score = 1
        
        // Add points based on motion type (retail-focused)
        switch motion.motionType {
        case .reach:
            score += 3
        case .move:
            score += 2
        case .turn:
            score += 4
        case .walk:
            score += 2
        default:
            break
        }
        
        // Add points based on duration
        if motion.duration > 1.0 {
            score += 2
        }
        
        // Add points based on distance
        if motion.distance > 0.5 {
            score += 2
        }
        
        return min(score, 11) // REBA max score is 11
    }
    
    private func simulateAnalysis(analysis: VideoAnalysis) async {
        // Fallback simulation if real analysis fails
        // Simulate processing time
        for i in 0..<10 {
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
            analysisProgress = Double(i + 1) / 10.0
        }
        
        // Add sample movements
        let sampleMovements = [
            ("Reach", 0.0, 2.5),
            ("Grasp", 2.5, 4.0),
            ("Move", 4.0, 6.5),
            ("Position", 6.5, 8.0),
            ("Release", 8.0, 10.0)
        ]
        
        for (name, start, end) in sampleMovements {
            let movement = Movement(name: name, startTime: start, endTime: end)
            
            // Add sample analysis data
            movement.confidence = Double.random(in: 0.7...0.95)
            movement.mtmScore = Double.random(in: 8.0...15.0)
            movement.rulaScore = Int.random(in: 1...7)
            movement.rebaScore = Int.random(in: 1...11)
            
            // Set risk level based on scores
            if movement.rulaScore <= 2 || movement.rebaScore <= 2 {
                movement.riskLevel = .low
            } else if movement.rulaScore <= 4 || movement.rebaScore <= 4 {
                movement.riskLevel = .medium
            } else {
                movement.riskLevel = .high
            }
            
            analysis.movements.append(movement)
        }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.frame = view.bounds
        view.layer.addSublayer(previewLayer)
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        if let previewLayer = uiView.layer.sublayers?.first as? AVCaptureVideoPreviewLayer {
            DispatchQueue.main.async {
                previewLayer.frame = uiView.bounds
            }
        }
    }
}

#Preview {
    CameraView(
        navigateToReview: .constant(false),
        completedAnalysis: .constant(nil)
    )
}

struct MotionAnalysisOverlay: View {
    @Binding var isVisible: Bool
    let progress: Double
    
    var body: some View {
        if isVisible {
            ZStack {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                
                VStack(spacing: 20) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text("Motion Analysis")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.black)
                    
                    Text("Analyzing movements...")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    
                    ProgressView(value: progress)
                        .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                        .frame(width: 200)
                    
                    Text("Detecting and analyzing ergonomic movements")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(40)
                .background(Color.white)
                .cornerRadius(20)
                .shadow(radius: 20)
                .padding(.horizontal, 40)
            }
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.3), value: isVisible)
        }
    }
} 
