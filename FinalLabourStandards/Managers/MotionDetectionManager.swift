import Foundation
import Vision
import AVFoundation
import CoreML
import Combine
import CoreImage

// MARK: - mTM Standards Constants
struct MTMStandards {
    // Time Measurement Units (TMU) - 1 TMU = 0.036 seconds
    static let tmuToSeconds: Double = 0.036
    
    // Formula-based TMU calculation for retail motions
    static func calculateTMU(for motionType: MotionType, distance: Double) -> Int {
        switch motionType {
        case .reach, .move:
            return max(2, min(30, 2 + Int(distance * 1.5)))
        case .grasp, .release:
            return 2
        case .position:
            return max(5, min(20, 5 + Int(distance * 2)))
        case .turn:
            return max(2, min(15, 2 + Int(distance * 1.2)))
        case .walk:
            return max(15, Int(distance * 5))
        case .unknown:
            return 0
        }
    }
}

// MARK: - Motion Types (Retail-Focused: 7 types)
enum MotionType: String, CaseIterable {
    case reach = "Reach"
    case grasp = "Grasp"
    case move = "Move"
    case position = "Position"
    case release = "Release"
    case turn = "Turn"
    case walk = "Walk"
    case unknown = "Unknown"
    
    var standardTime: Int {
        switch self {
        case .reach: return 2
        case .grasp: return 2
        case .move: return 2
        case .position: return 5
        case .release: return 2
        case .turn: return 2
        case .walk: return 15
        case .unknown: return 0
        }
    }
}

// MARK: - Motion Detection Result
struct MotionDetectionResult: Equatable {
    let motionType: MotionType
    let startTime: TimeInterval
    let endTime: TimeInterval
    let duration: TimeInterval
    let distance: Double
    let confidence: Double
    let mtmScore: Double
    let riskLevel: RiskLevel
    let bodyParts: [BodyPart]
    
    static func == (lhs: MotionDetectionResult, rhs: MotionDetectionResult) -> Bool {
        return lhs.motionType == rhs.motionType &&
               lhs.startTime == rhs.startTime &&
               lhs.endTime == rhs.endTime &&
               lhs.duration == rhs.duration &&
               lhs.distance == rhs.distance &&
               lhs.confidence == rhs.confidence &&
               lhs.mtmScore == rhs.mtmScore &&
               lhs.riskLevel == rhs.riskLevel
    }
}

// MARK: - Body Part Tracking
struct BodyPart: Equatable {
    let type: VNHumanBodyPoseObservation.JointName
    let position: CGPoint
    let confidence: Float
    
    static func == (lhs: BodyPart, rhs: BodyPart) -> Bool {
        return lhs.type == rhs.type &&
               lhs.position == rhs.position &&
               lhs.confidence == rhs.confidence
    }
}

// MARK: - Motion Detection Manager
class MotionDetectionManager: NSObject, ObservableObject {
    @Published var isDetecting = false
    @Published var currentMotion: MotionDetectionResult?
    @Published var detectedMotions: [MotionDetectionResult] = []
    @Published var analysisProgress: Double = 0.0
    @Published var currentBodyParts: [BodyPart] = []
    
    private var poseRequest: VNDetectHumanBodyPoseRequest?
    private var videoOutput = AVCaptureVideoDataOutput()
    private var previousPoseObservations: [VNHumanBodyPoseObservation] = []
    private var motionBuffer: [MotionDetectionResult] = []
    private var analysisQueue = DispatchQueue(label: "motion.analysis", qos: .userInitiated)
    
    // Motion detection parameters
    // Slightly lower threshold to keep legs more stable in low contrast
    private let confidenceThreshold: Float = 0.6
    private let motionBufferSize = 10
    private let minimumMotionDuration: TimeInterval = 0.1 // 100ms minimum
    
    override init() {
        super.init()
        setupPoseDetection()
    }
    
    private func setupPoseDetection() {
        poseRequest = VNDetectHumanBodyPoseRequest { [weak self] request, error in
            self?.handlePoseDetection(request: request, error: error)
        }
    }
    
    func processFrame(_ sampleBuffer: CMSampleBuffer) {
        guard isDetecting, let poseRequest = poseRequest else { return }
        
        let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, options: [:])
        
        do {
            try handler.perform([poseRequest])
        } catch {
            print("Pose detection error: \(error)")
        }
    }
    
    func startDetection() {
        isDetecting = true
        detectedMotions.removeAll()
        motionBuffer.removeAll()
        previousPoseObservations.removeAll()
    }
    
    func stopDetection() {
        isDetecting = false
        // Process remaining motions in buffer
        processMotionBuffer()
    }
    
    private func handlePoseDetection(request: VNRequest, error: Error?) {
        guard isDetecting, error == nil else { return }
        
        guard let observations = request.results as? [VNHumanBodyPoseObservation] else { return }
        
        analysisQueue.async { [weak self] in
            self?.processPoseObservations(observations)
        }
    }
    
    private func processPoseObservations(_ observations: [VNHumanBodyPoseObservation]) {
        guard let currentObservation = observations.first else { return }
        
        let currentTime = Date().timeIntervalSince1970
        
        // Extract current body parts for real-time skeletal overlay
        let currentBodyParts = extractBodyParts(from: currentObservation)
        
        // Update UI with current body parts on main thread
        DispatchQueue.main.async { [weak self] in
            self?.currentBodyParts = currentBodyParts
        }
        
        // Detect motion based on pose changes
        if let previousObservation = previousPoseObservations.last {
            let motion = detectMotion(from: previousObservation, to: currentObservation, at: currentTime)
            if let motion = motion {
                motionBuffer.append(motion)
                
                // Process buffer when it reaches threshold
                if motionBuffer.count >= motionBufferSize {
                    processMotionBuffer()
                }
            }
        }
        
        previousPoseObservations.append(currentObservation)
        
        // Keep only recent observations
        if previousPoseObservations.count > 30 {
            previousPoseObservations.removeFirst()
        }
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
        
        for jointName in jointNames {
            do {
                let point = try observation.recognizedPoint(jointName)
                if point.confidence > confidenceThreshold {
                    let clampedX = max(0, min(1, point.location.x))
                    let clampedY = max(0, min(1, point.location.y))
                    bodyParts.append(BodyPart(type: jointName, position: CGPoint(x: clampedX, y: clampedY), confidence: point.confidence))
                }
            } catch {
                continue
            }
        }
        
        return bodyParts
    }
    
    private func detectMotion(from previous: VNHumanBodyPoseObservation, to current: VNHumanBodyPoseObservation, at timestamp: TimeInterval) -> MotionDetectionResult? {
        // Calculate movement distances for key joints (both left and right sides)
        let leftShoulderMovement = calculateJointMovement(from: previous, to: current, joint: .leftShoulder)
        let rightShoulderMovement = calculateJointMovement(from: previous, to: current, joint: .rightShoulder)
        let leftElbowMovement = calculateJointMovement(from: previous, to: current, joint: .leftElbow)
        let rightElbowMovement = calculateJointMovement(from: previous, to: current, joint: .rightElbow)
        let leftWristMovement = calculateJointMovement(from: previous, to: current, joint: .leftWrist)
        let rightWristMovement = calculateJointMovement(from: previous, to: current, joint: .rightWrist)
        
        // Use the side with more movement
        let shoulderMovement = max(leftShoulderMovement, rightShoulderMovement)
        let elbowMovement = max(leftElbowMovement, rightElbowMovement)
        let wristMovement = max(leftWristMovement, rightWristMovement)
        
        // Determine motion type based on movement patterns
        let motionType = classifyMotion(shoulderMovement: shoulderMovement, elbowMovement: elbowMovement, wristMovement: wristMovement)
        
        // Calculate total movement distance
        let totalDistance = shoulderMovement + elbowMovement + wristMovement
        
        // Lower threshold for more sensitive detection
        guard totalDistance > 0.005 else { return nil }
        
        let duration = 0.1 // Fixed frame interval
        let bodyParts = extractBodyParts(from: current)
        
        return MotionDetectionResult(
            motionType: motionType,
            startTime: timestamp - duration,
            endTime: timestamp,
            duration: duration,
            distance: totalDistance,
            confidence: calculateConfidence(bodyParts),
            mtmScore: calculateMTMScore(motionType: motionType, distance: totalDistance, duration: duration),
            riskLevel: calculateRiskLevel(motionType: motionType, distance: totalDistance, duration: duration),
            bodyParts: bodyParts
        )
    }
    
    private func calculateJointMovement(from previous: VNHumanBodyPoseObservation, to current: VNHumanBodyPoseObservation, joint: VNHumanBodyPoseObservation.JointName) -> Double {
        do {
            let previousPoint = try previous.recognizedPoint(joint)
            let currentPoint = try current.recognizedPoint(joint)
            
            let dx = currentPoint.location.x - previousPoint.location.x
            let dy = currentPoint.location.y - previousPoint.location.y
            
            return sqrt(dx * dx + dy * dy)
        } catch {
            return 0.0
        }
    }
    
    private func classifyMotion(shoulderMovement: Double, elbowMovement: Double, wristMovement: Double) -> MotionType {
        // More sophisticated classification based on movement patterns
        let totalMovement = shoulderMovement + elbowMovement + wristMovement
        
        if totalMovement < 0.005 {
            return .unknown
        }
        
        // Calculate relative movement ratios
        let wristRatio = wristMovement / totalMovement
        let elbowRatio = elbowMovement / totalMovement
        let shoulderRatio = shoulderMovement / totalMovement
        
        // Classify based on dominant movement pattern
        if wristRatio > 0.4 && wristMovement > 0.01 {
            // Wrist is moving significantly - likely a reach or grasp
            if wristMovement > 0.02 {
                return .reach
            } else {
                return .grasp
            }
        } else if elbowRatio > 0.4 && elbowMovement > 0.01 {
            // Elbow is moving significantly - likely a move or position
            if elbowMovement > 0.02 {
                return .move
            } else {
                return .position
            }
        } else if shoulderRatio > 0.4 && shoulderMovement > 0.01 {
            // Shoulder is moving significantly - likely a turn
            return .turn
        } else if totalMovement > 0.02 {
            // Significant overall movement
            if wristMovement > elbowMovement {
                return .reach
            } else if elbowMovement > shoulderMovement {
                return .move
            } else {
                return .turn
            }
        } else {
            // Small movements - classify as move
            return .move
        }
    }
    
    private func calculateConfidence(_ bodyParts: [BodyPart]) -> Double {
        guard !bodyParts.isEmpty else { return 0.0 }
        let totalConfidence = bodyParts.reduce(0.0) { $0 + Double($1.confidence) }
        return totalConfidence / Double(bodyParts.count)
    }
    
    private func calculateMTMScore(motionType: MotionType, distance: Double, duration: TimeInterval) -> Double {
        // Convert distance to inches (assuming 1.0 = 1 inch for simplicity)
        let distanceInches = distance * 100 // Scale factor
        
        // Find appropriate TMU based on distance
        let tmu = getTMUForMotion(motionType: motionType, distance: distanceInches)
        
        // Convert TMU to seconds
        let standardTime = Double(tmu) * MTMStandards.tmuToSeconds
        
        // Calculate efficiency (actual time vs standard time)
        let efficiency = duration > 0 ? standardTime / duration : 1.0
        
        return efficiency
    }
    
    private func getTMUForMotion(motionType: MotionType, distance: Double) -> Int {
        return MTMStandards.calculateTMU(for: motionType, distance: distance)
    }
    
    private func calculateRiskLevel(motionType: MotionType, distance: Double, duration: TimeInterval) -> RiskLevel {
        let mtmScore = calculateMTMScore(motionType: motionType, distance: distance, duration: duration)
        
        // Risk assessment based on MTM score and motion characteristics
        if mtmScore < 0.5 || duration > 2.0 {
            return .high
        } else if mtmScore < 0.8 || duration > 1.0 {
            return .medium
        } else {
            return .low
        }
    }
    
    private func processMotionBuffer() {
        guard !motionBuffer.isEmpty else { return }
        
        // Filter and combine similar motions
        let filteredMotions = filterAndCombineMotions(motionBuffer)
        
        DispatchQueue.main.async { [weak self] in
            self?.detectedMotions.append(contentsOf: filteredMotions)
            self?.motionBuffer.removeAll()
        }
    }
    
    private func filterAndCombineMotions(_ motions: [MotionDetectionResult]) -> [MotionDetectionResult] {
        var filteredMotions: [MotionDetectionResult] = []
        var currentMotion: MotionDetectionResult?
        
        for motion in motions {
            if let current = currentMotion {
                // Check if motions can be combined (same type, continuous)
                if canCombineMotions(current, motion) {
                    currentMotion = combineMotions(current, motion)
                } else {
                    if current.duration >= minimumMotionDuration {
                        filteredMotions.append(current)
                    }
                    currentMotion = motion
                }
            } else {
                currentMotion = motion
            }
        }
        
        // Add the last motion if it meets minimum duration
        if let lastMotion = currentMotion, lastMotion.duration >= minimumMotionDuration {
            filteredMotions.append(lastMotion)
        }
        
        return filteredMotions
    }
    
    private func canCombineMotions(_ motion1: MotionDetectionResult, _ motion2: MotionDetectionResult) -> Bool {
        // Check if motions are of the same type and continuous in time
        return motion1.motionType == motion2.motionType &&
               abs(motion2.startTime - motion1.endTime) < 0.1 // 100ms gap tolerance
    }
    
    private func combineMotions(_ motion1: MotionDetectionResult, _ motion2: MotionDetectionResult) -> MotionDetectionResult {
        return MotionDetectionResult(
            motionType: motion1.motionType,
            startTime: motion1.startTime,
            endTime: motion2.endTime,
            duration: motion1.duration + motion2.duration,
            distance: motion1.distance + motion2.distance,
            confidence: (motion1.confidence + motion2.confidence) / 2.0,
            mtmScore: (motion1.mtmScore + motion2.mtmScore) / 2.0,
            riskLevel: motion1.riskLevel.rawValue > motion2.riskLevel.rawValue ? motion1.riskLevel : motion2.riskLevel,
            bodyParts: motion2.bodyParts // Use the most recent body parts
        )
    }
    
    // MARK: - Video Analysis
    func analyzeVideo(url: URL, progressHandler: @escaping (Double) -> Void, completion: @escaping ([MotionDetectionResult]) -> Void) {
        analysisQueue.async { [weak self] in
            self?.performVideoAnalysis(url: url, progressHandler: progressHandler, completion: completion)
        }
    }
    
    private func performVideoAnalysis(url: URL, progressHandler: @escaping (Double) -> Void, completion: @escaping ([MotionDetectionResult]) -> Void) {
        let asset = AVURLAsset(url: url)
        
        Task {
            let duration = try? await asset.load(.duration)
            let durationSeconds = CMTimeGetSeconds(duration ?? CMTime.zero)
            
            guard let poseRequest = poseRequest else {
                completion([])
                return
            }
            
            // Extract frames from video for analysis
            let motions = await extractFramesAndAnalyze(asset: asset, duration: durationSeconds, poseRequest: poseRequest, progressHandler: progressHandler)
            
            DispatchQueue.main.async {
                completion(motions)
            }
        }
    }
    
    private func extractFramesAndAnalyze(asset: AVURLAsset, duration: TimeInterval, poseRequest: VNDetectHumanBodyPoseRequest, progressHandler: @escaping (Double) -> Void) async -> [MotionDetectionResult] {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        
        // Extract frames at regular intervals (e.g., every 0.1 seconds)
        let frameInterval: TimeInterval = 0.1
        let totalFrames = Int(duration / frameInterval)
        var allMotions: [MotionDetectionResult] = []
        var previousObservation: VNHumanBodyPoseObservation?
        
        for frameIndex in 0..<totalFrames {
            let time = CMTime(seconds: Double(frameIndex) * frameInterval, preferredTimescale: 600)
            
            do {
                // Use the newer async method for frame extraction
                let cgImage: CGImage = try await withCheckedThrowingContinuation { continuation in
                    generator.generateCGImageAsynchronously(for: time) { cgImage, actualTime, error in
                        if let error = error {
                            continuation.resume(throwing: error)
                        } else if let cgImage = cgImage {
                            continuation.resume(returning: cgImage)
                        } else {
                            continuation.resume(throwing: NSError(domain: "FrameExtraction", code: -1, userInfo: [NSLocalizedDescriptionKey: "No image generated"]))
                        }
                    }
                }
                
                let ciImage = CIImage(cgImage: cgImage)
                
                // Create Vision request handler for this frame
                let handler = VNImageRequestHandler(ciImage: ciImage, options: [:])
                
                // Perform pose detection on this frame
                try handler.perform([poseRequest])
                
                let observations = poseRequest.results as [VNHumanBodyPoseObservation]? ?? []
                if let currentObservation = observations.first {
                    
                    // If we have a previous observation, detect motion between frames
                    if let previous = previousObservation {
                        let timestamp = Double(frameIndex) * frameInterval
                        if let motion = detectMotion(from: previous, to: currentObservation, at: timestamp) {
                            allMotions.append(motion)
                        }
                    }
                    
                    previousObservation = currentObservation
                }
                
                // Update progress
                let progress = Double(frameIndex) / Double(totalFrames)
                DispatchQueue.main.async {
                    progressHandler(progress)
                }
                
            } catch {
                print("Frame extraction error at frame \(frameIndex): \(error)")
                continue
            }
        }
        
        return filterAndCombineMotions(allMotions)
    }
    

} 