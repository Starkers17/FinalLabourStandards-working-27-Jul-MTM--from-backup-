import SwiftUI
import AVKit
import UIKit
import ImageIO
import Vision

struct AssessmentView: View {
    let videoAnalysis: VideoAnalysis
    @State private var selectedMovementIndex = 0
    @State private var currentTime: TimeInterval = 0
    @State private var isPlaying = false
    @State private var player: AVPlayer?
    @State private var videoOutput: AVPlayerItemVideoOutput?
    @State private var overlayTimer: Timer?
    @State private var timeObserverToken: Any?
    @State private var currentBodyParts: [BodyPart] = []
    @State private var previousBodyParts: [VNHumanBodyPoseObservation.JointName: BodyPart] = [:]
    @State private var isAnalyzingFrame = false
    @State private var videoAspect: CGFloat = 16.0/9.0
    private let poseRequest = VNDetectHumanBodyPoseRequest()
    private let poseConfidenceThreshold: Float = 0.3
    
    // Keep a single, consistent ordering for movements
    private var sortedMovements: [Movement] {
        videoAnalysis.movements.sorted { lhs, rhs in
            if lhs.startTime == rhs.startTime {
                return lhs.endTime < rhs.endTime
            }
            return lhs.startTime < rhs.startTime
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            
            // Video player sized like home (CameraView): height 600 with same padding
            ZStack {
                if let player = player {
                    VideoPlayer(player: player)
                        .aspectRatio(videoAspect, contentMode: .fill)
                        .frame(height: 600)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                        .overlay(
                            GeometryReader { overlayGeo in
                                let videoRect = CGRect(origin: .zero, size: overlayGeo.size)
                                SkeletalOverlayView(
                                    bodyParts: currentBodyParts,
                                    frameSize: overlayGeo.size,
                                    contentRect: videoRect,
                                    // Orientation is already applied in Vision; overlay uses UI space
                                    videoOrientation: .up,
                                    videoNaturalSize: currentVideoNaturalSize()
                                )
                                .allowsHitTesting(false)
                            }
                        )
                        .overlay(alignment: .bottom) {
                            ZStack(alignment: .bottom) {
                                VStack(spacing: 8) {
                                    Button(action: {
                                        if isPlaying {
                                            player.pause()
                                        } else {
                                            // Play at half speed for smoother timeline sync
                                            player.playImmediately(atRate: 0.5)
                                        }
                                        isPlaying.toggle()
                                    }) {
                                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                            .font(.title2)
                                            .foregroundColor(.white)
                                    }
                                    Slider(value: $currentTime, in: 0...videoAnalysis.duration) { _ in
                                        player.seek(to: CMTime(seconds: currentTime, preferredTimescale: 1))
                                        if isPlaying {
                                            player.playImmediately(atRate: 0.5)
                                        }
                                    }
                                    .accentColor(.blue)
                                    
                                    HStack {
                                        Text(timeString(from: currentTime))
                                            .font(.caption)
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text(timeString(from: videoAnalysis.duration))
                                            .font(.caption)
                                            .foregroundColor(.white)
                                    }
                                }
                                .padding(.horizontal, 25)
                                .padding(.bottom, 40)
                            }
                        }
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 600)
                        .cornerRadius(16)
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                        .overlay(
                            VStack {
                                Image(systemName: "video.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.gray)
                                Text("Video not available")
                                    .foregroundColor(.gray)
                            }
                        )
                }
                
                // Privacy protected label
                VStack {

                    Spacer()
                }
                .padding(.horizontal)
                .padding(.top, 0)
            }
            
            // External controls removed; controls are now inside the video overlay
            
            // Movement timeline
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        
                    }
                    

                }
                
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(Array(sortedMovements.enumerated()), id: \.element.id) { index, movement in
                                MovementTile(
                                    movement: movement,
                                    isSelected: index == selectedMovementIndex,
                                    action: {
                                        selectedMovementIndex = index
                                        currentTime = movement.startTime
                                        player?.seek(to: CMTime(seconds: movement.startTime, preferredTimescale: 1))
                                        if isPlaying {
                                            player?.playImmediately(atRate: 0.5)
                                        }
                                    }
                                )
                            }
                        }
                        .padding(.horizontal)
                    }
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(.systemGray6))
                            .opacity(0.5)
                    )
                    .onAppear {
                        guard !sortedMovements.isEmpty else { return }
                        let clamped = min(max(0, selectedMovementIndex), sortedMovements.count - 1)
                        let id = sortedMovements[clamped].id
                        DispatchQueue.main.async {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                    .onChange(of: selectedMovementIndex) { oldValue, newValue in
                        guard !sortedMovements.isEmpty else { return }
                        let clamped = min(max(0, newValue), sortedMovements.count - 1)
                        let id = sortedMovements[clamped].id
                        withAnimation(.interpolatingSpring(mass: 0.3, stiffness: 200, damping: 25, initialVelocity: 5)) {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                }
            }
            .padding(.horizontal)
            
            // AI Analysis Results removed per request (confidence now shown on tiles)
            
            Spacer()
        }
        .onAppear {
            if let videoURL = videoAnalysis.videoURL {
                player = AVPlayer(playerItem: AVPlayerItem(asset: AVURLAsset(url: videoURL)))
                configureVideoOutput()
                if let size = currentVideoNaturalSize() { videoAspect = max(0.1, size.width / max(size.height, 0.1)) }
            }
        }
        .onDisappear {
            overlayTimer?.invalidate()
            overlayTimer = nil
            if let item = player?.currentItem, let output = videoOutput {
                item.remove(output)
            }
            videoOutput = nil
        }
    }
    
    private func timeString(from timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval) / 60
        let seconds = Int(timeInterval) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Overlay Pose Detection
extension AssessmentView {
    private func configureVideoOutput() {
        guard let item = player?.currentItem else { return }
        
        // Configure pixel buffer attributes for optimal Vision Framework processing
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] // Enable IOSurface for GPU acceleration
        ]
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: attrs)
        output.suppressesPlayerRendering = false
        
        // Set up frame synchronization - this is crucial for accurate coordinate mapping
        output.requestNotificationOfMediaDataChange(withAdvanceInterval: 1.0/30.0) // 30 FPS sync
        item.add(output)
        videoOutput = output
        
        // Use player's periodic time observer instead of Timer for tighter sync
        overlayTimer?.invalidate()
        overlayTimer = nil
        if let token = timeObserverToken, let player = player {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
        if let player = player {
            let interval = CMTime(seconds: 1.0/30.0, preferredTimescale: 600)
            timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { _ in
                self.updateOverlayFrameSync()
            }
        }
    }

    /// Frame-synchronized overlay update - ensures pixel buffer matches displayed video frame
    private func updateOverlayFrameSync() {
        guard !isAnalyzingFrame, let player = player, let output = videoOutput else { return }
        
        // Get the exact time of the currently displayed video frame
        let currentTime = player.currentTime()
        
        // Try to obtain pixel buffer for the displayed frame time
        var actualTime = CMTime.invalid
        guard let pixelBuffer = output.copyPixelBuffer(forItemTime: currentTime, itemTimeForDisplay: &actualTime) else {
            return
        }
        
        // Verify we got a frame for the correct time (within tolerance)
        let timeTolerance = CMTime(seconds: 1.0/60.0, preferredTimescale: 600) // 1/60 second tolerance
        guard CMTimeCompare(actualTime, currentTime) == 0 || 
              CMTimeGetSeconds(CMTimeAbsoluteValue(CMTimeSubtract(actualTime, currentTime))) <= CMTimeGetSeconds(timeTolerance) else {
            return
        }
        
        // Update slider and selected movement to match the displayed frame
        let seconds = CMTimeGetSeconds(actualTime)
        DispatchQueue.main.async {
            self.currentTime = seconds
            if let idx = self.indexForTime(seconds) {
                self.selectedMovementIndex = idx
            }
        }
        
        analyzePixelBuffer(pixelBuffer, atTime: actualTime)
    }
    
    // Legacy method - kept for compatibility but renamed internal method
    private func updateOverlayFrame() {
        updateOverlayFrameSync()
    }

    /// Enhanced pixel buffer analysis with proper orientation handling
    private func analyzePixelBuffer(_ pixelBuffer: CVPixelBuffer, atTime time: CMTime) {
        isAnalyzingFrame = true
        
        // Get the correct orientation for this video frame
        guard let orientation = orientationForCurrentItem() else {
            DispatchQueue.main.async { self.isAnalyzingFrame = false }
            return
        }
        
        // Create Vision request handler with proper orientation
        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: orientation,
            options: [:]
        )
        
        // Perform pose detection on background queue
        DispatchQueue.global(qos: .userInitiated).async {
            
            do {
                try handler.perform([poseRequest])
                
                if let observations = poseRequest.results as? [VNHumanBodyPoseObservation],
                   let observation = observations.first {
                    
                    // Extract and smooth body parts with enhanced filtering
                    let rawParts = extractBodyParts(from: observation)
                    let smoothedParts = applySmoothingAndFiltering(to: rawParts)
                    
                    DispatchQueue.main.async {
                        currentBodyParts = smoothedParts
                        // Update previous parts cache for next frame smoothing
                        updatePreviousBodyPartsCache(with: smoothedParts)
                    }
                }
                
                DispatchQueue.main.async { isAnalyzingFrame = false }
                
            } catch {
                // Log error but continue processing to avoid UI freeze
                print("Vision Framework pose detection error: \(error)")
                DispatchQueue.main.async { isAnalyzingFrame = false }
            }
        }
    }
    
    /// Legacy method - redirects to new implementation
    private func analyze(pixelBuffer: CVPixelBuffer) {
        analyzePixelBuffer(pixelBuffer, atTime: CMTime.zero)
    }

    private func extractBodyParts(from observation: VNHumanBodyPoseObservation) -> [BodyPart] {
        var bodyParts: [BodyPart] = []
        let jointNames: [VNHumanBodyPoseObservation.JointName] = [
            .leftShoulder, .rightShoulder,
            .leftElbow, .rightElbow,
            .leftWrist, .rightWrist,
            .leftHip, .rightHip,
            .leftKnee, .rightKnee,
            .leftAnkle, .rightAnkle
        ]
        for joint in jointNames {
            if let point = try? observation.recognizedPoint(joint), point.confidence > poseConfidenceThreshold {
                bodyParts.append(BodyPart(
                    type: joint,
                    position: CGPoint(x: point.location.x, y: point.location.y),
                    confidence: point.confidence
                ))
            }
        }
        return bodyParts
    }

    // MARK: - Enhanced Smoothing and Filtering
    
    /// Apply advanced smoothing and filtering to reduce jitter and improve accuracy
    private func applySmoothingAndFiltering(to bodyParts: [BodyPart]) -> [BodyPart] {
        var smoothed: [BodyPart] = []
        
        // Adaptive smoothing parameters based on joint type
        let armSmoothingFactor: CGFloat = 0.3  // More responsive for arms
        let legSmoothingFactor: CGFloat = 0.6  // More stable for legs
        let torsoSmoothingFactor: CGFloat = 0.7 // Most stable for torso
        
        for bodyPart in bodyParts {
            let smoothingFactor = getSmoothingFactor(for: bodyPart.type, 
                                                   armFactor: armSmoothingFactor,
                                                   legFactor: legSmoothingFactor, 
                                                   torsoFactor: torsoSmoothingFactor)
            
            if let previousPart = previousBodyParts[bodyPart.type] {
                // Apply exponential moving average with confidence weighting
                let confidenceWeight = min(1.0, Double(bodyPart.confidence) / 0.9) // Scale confidence
                let adjustedAlpha = smoothingFactor * CGFloat(confidenceWeight)
                
                let smoothedPosition = CGPoint(
                    x: adjustedAlpha * bodyPart.position.x + (1 - adjustedAlpha) * previousPart.position.x,
                    y: adjustedAlpha * bodyPart.position.y + (1 - adjustedAlpha) * previousPart.position.y
                )
                
                // Apply outlier detection and rejection
                if !isOutlier(current: bodyPart.position, previous: previousPart.position, threshold: 0.1) {
                    smoothed.append(BodyPart(
                        type: bodyPart.type,
                        position: smoothedPosition,
                        confidence: bodyPart.confidence
                    ))
                } else {
                    // Reject outlier, use previous position with reduced confidence
                    smoothed.append(BodyPart(
                        type: bodyPart.type,
                        position: previousPart.position,
                        confidence: max(0.5, bodyPart.confidence * 0.8)
                    ))
                }
            } else {
                // First detection for this joint
                smoothed.append(bodyPart)
            }
        }
        
        return smoothed
    }
    
    /// Update the cache of previous body parts for smoothing
    private func updatePreviousBodyPartsCache(with bodyParts: [BodyPart]) {
        var newCache: [VNHumanBodyPoseObservation.JointName: BodyPart] = [:]
        for bodyPart in bodyParts {
            newCache[bodyPart.type] = bodyPart
        }
        previousBodyParts = newCache
    }
    
    /// Get appropriate smoothing factor based on joint type
    private func getSmoothingFactor(for joint: VNHumanBodyPoseObservation.JointName, 
                                   armFactor: CGFloat, legFactor: CGFloat, torsoFactor: CGFloat) -> CGFloat {
        switch joint {
        case .leftWrist, .rightWrist, .leftElbow, .rightElbow:
            return armFactor // Arms need more responsiveness
        case .leftKnee, .rightKnee, .leftAnkle, .rightAnkle:
            return legFactor // Legs need stability
        case .leftShoulder, .rightShoulder, .leftHip, .rightHip:
            return torsoFactor // Torso should be most stable
        default:
            return armFactor
        }
    }
    
    /// Detect outliers that would cause sudden jumps in joint positions
    private func isOutlier(current: CGPoint, previous: CGPoint, threshold: Double) -> Bool {
        let distance = sqrt(pow(current.x - previous.x, 2) + pow(current.y - previous.y, 2))
        return distance > threshold
    }
    
    /// Legacy smoothing method - kept for compatibility
    private func smoothBodyParts(from observation: VNHumanBodyPoseObservation) -> [BodyPart] {
        let rawParts = extractBodyParts(from: observation)
        return applySmoothingAndFiltering(to: rawParts)
    }

    private func computeVideoContentRect(containerSize: CGSize) -> CGRect? {
        guard let trackSize = currentVideoNaturalSize() else { return nil }
        let fitted = AVMakeRect(aspectRatio: trackSize, insideRect: CGRect(origin: .zero, size: containerSize))
        return fitted
    }

    private func currentVideoNaturalSize() -> CGSize? {
        guard let item = player?.currentItem,
              let track = item.asset.tracks(withMediaType: .video).first else { return nil }
        let size = track.naturalSize.applying(track.preferredTransform)
        return CGSize(width: abs(size.width), height: abs(size.height))
    }

    private func orientationForCurrentItem() -> CGImagePropertyOrientation? {
        guard let item = player?.currentItem,
              let track = item.asset.tracks(withMediaType: .video).first else { return nil }
        let t = track.preferredTransform
        // Derive orientation from preferredTransform.
        if t.a == 0 && t.b == 1.0 && t.c == -1.0 && t.d == 0 { // 90°
            return .right
        } else if t.a == 0 && t.b == -1.0 && t.c == 1.0 && t.d == 0 { // 270°
            return .left
        } else if t.a == -1.0 && t.b == 0 && t.c == 0 && t.d == -1.0 { // 180°
            return .down
        } else { // 0°
            return .up
        }
    }
}

// MARK: - Movement selection helpers
extension AssessmentView {
    private func indexForTime(_ time: TimeInterval) -> Int? {
        for (idx, movement) in sortedMovements.enumerated() {
            if time >= movement.startTime && time <= movement.endTime {
                return idx
            }
        }
        return nil
    }
}

struct MovementButton: View {
    let movement: Movement
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: movementIcon(for: movement.name))
                    .font(.title2)
                    .fontWeight(.semibold)
                Text("\(movement.name)")
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .foregroundColor(isSelected ? .white : movementColor(for: movement.name))
            .frame(width: 70, height: 70)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? movementColor(for: movement.name) : movementColor(for: movement.name).opacity(0.15))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? movementColor(for: movement.name) : movementColor(for: movement.name).opacity(0.3), lineWidth: 2)
                    )
            )
            .shadow(color: isSelected ? movementColor(for: movement.name).opacity(0.4) : Color.clear, radius: 8, x: 0, y: 4)
            .scaleEffect(isSelected ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isSelected)
        }
    }
    
    private func movementIcon(for name: String) -> String {
        switch name.lowercased() {
        case "reach": return "hand.raised.fill"
        case "grasp": return "hand.draw.fill"
        case "move": return "arrow.right.circle.fill"
        case "position": return "target"
        case "release": return "hand.raised"
        case "turn": return "rotate.3d"
        case "walk": return "figure.walk"
        default: return "questionmark.circle"
        }
    }
    
    private func movementColor(for name: String) -> Color {
        return MovementButton.getMovementColor(for: name)
    }
    
    static func getMovementColor(for name: String) -> Color {
        switch name.lowercased() {
        case "reach": return .orange
        case "grasp": return .purple
        case "move": return .blue
        case "position": return .green
        case "release": return .red
        case "turn": return .indigo
        case "walk": return .mint
        default: return .gray
        }
    }
}

struct MovementTile: View {
    let movement: Movement
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.headline)
                    Text(movement.name)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Spacer()
                    Text("\(Int(movement.confidence * 100))%")
                        .font(.caption2)
                        .fontWeight(.semibold)
                }
                HStack(spacing: 12) {
                    Label(String(format: "%.1f TMU", movement.mtmScore), systemImage: "stopwatch")
                        .font(.caption2)
                    Label(riskText, systemImage: "shield.lefthalf.filled")
                        .font(.caption2)
                        .foregroundColor(riskColor)
                }
            }
            .foregroundColor(isSelected ? .white : MovementButton.getMovementColor(for: movement.name))
            .padding(12)
            .frame(width: 140, height: 80, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? MovementButton.getMovementColor(for: movement.name) : Color(.systemBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(isSelected ? MovementButton.getMovementColor(for: movement.name) : Color.gray.opacity(0.2), lineWidth: 1)
                    )
            )
            .shadow(color: isSelected ? MovementButton.getMovementColor(for: movement.name).opacity(0.25) : Color.black.opacity(0.05), radius: 8, x: 0, y: 4)
        }
    }
    
    private var icon: String {
        switch movement.name.lowercased() {
        case "reach": return "hand.raised.fill"
        case "grasp": return "hand.draw.fill"
        case "move": return "arrow.right.circle.fill"
        case "position": return "target"
        case "release": return "hand.raised"
        case "turn": return "rotate.3d"
        case "walk": return "figure.walk"
        default: return "questionmark.circle"
        }
    }
    
    private var riskText: String {
        movement.riskLevel.rawValue
    }
    
    private var riskColor: Color {
        switch movement.riskLevel {
        case .low: return .green
        case .medium: return .orange
        case .high: return .red
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.caption)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}

#if DEBUG
#Preview {
    AssessmentView(videoAnalysis: VideoAnalysis(title: "Sample Analysis"))
} 
#endif
