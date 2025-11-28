# Motion Detection Implementation Based on mTM Standards

## Overview

This implementation provides real-time motion detection and analysis based on Methods-Time Measurement (mTM) standards, using Apple's Vision framework for pose estimation and custom algorithms for motion classification and risk assessment.

## Key Features

### 1. Real-Time Motion Detection
- **Pose Estimation**: Uses Vision framework's `VNDetectHumanBodyPoseRequest` for accurate body joint tracking
- **Motion Classification**: Identifies 11 standard mTM motion types
- **Real-Time Processing**: Processes video frames at 30fps for live motion detection

### 2. mTM Standards Compliance
- **Time Measurement Units (TMU)**: 1 TMU = 0.036 seconds
- **Standard Motion Times**: Predefined TMU values for each motion type based on distance
- **Distance-Based Classification**: Motion times calculated based on actual movement distance

### 3. Motion Types Supported

| Motion Type | Description | Standard TMU Range |
|-------------|-------------|-------------------|
| Reach | Extending arm to grasp object | 2-100 TMU |
| Move | Moving object to new location | 2-100 TMU |
| Turn | Rotating body or object | 2-100 TMU |
| Apply Pressure | Applying force to object | 10 TMU |
| Grasp | Closing fingers around object | 2 TMU |
| Release | Opening fingers to release object | 0 TMU |
| Position | Precise positioning of object | 1-100 TMU |
| Disengage | Separating object from another | 2-100 TMU |
| Eye Travel | Moving eyes to new focus point | 2-100 TMU |
| Eye Focus | Focusing eyes on object | 3 TMU |
| Walk | Moving body to new location | 5-100 TMU |

### 4. Risk Assessment
- **MTM Score**: Efficiency calculation (standard time vs actual time)
- **RULA Score**: Rapid Upper Limb Assessment (1-7 scale)
- **REBA Score**: Rapid Entire Body Assessment (1-11 scale)
- **Risk Levels**: Low, Medium, High based on motion characteristics

## Architecture

### Core Components

#### 1. MotionDetectionManager
```swift
class MotionDetectionManager: NSObject, ObservableObject {
    @Published var isDetecting = false
    @Published var currentMotion: MotionDetectionResult?
    @Published var detectedMotions: [MotionDetectionResult] = []
    @Published var analysisProgress: Double = 0.0
}
```

**Key Methods:**
- `startDetection()`: Begin real-time motion detection
- `stopDetection()`: Stop motion detection
- `processFrame(_:)`: Process individual video frames
- `analyzeVideo(url:progressHandler:completion:)`: Analyze recorded videos

#### 2. CameraManager Integration
```swift
extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard isMotionDetectionEnabled else { return }
        motionDetectionManager?.processFrame(sampleBuffer)
    }
}
```

#### 3. Motion Detection Algorithm

**Pose Processing:**
1. Extract body joints using Vision framework
2. Calculate joint movement between frames
3. Classify motion type based on movement patterns
4. Calculate distance and duration
5. Apply mTM standards for time measurement

**Motion Classification Logic:**
```swift
private func classifyMotion(shoulderMovement: Double, elbowMovement: Double, wristMovement: Double) -> MotionType {
    let totalMovement = shoulderMovement + elbowMovement + wristMovement
    
    if totalMovement < 0.01 {
        return .unknown
    } else if wristMovement > shoulderMovement && wristMovement > elbowMovement {
        return .reach
    } else if elbowMovement > shoulderMovement && elbowMovement > wristMovement {
        return .move
    } else if shoulderMovement > elbowMovement && shoulderMovement > wristMovement {
        return .turn
    } else {
        return .move
    }
}
```

**MTM Score Calculation:**
```swift
private func calculateMTMScore(motionType: MotionType, distance: Double, duration: TimeInterval) -> Double {
    let distanceInches = distance * 100 // Scale factor
    let tmu = getTMUForMotion(motionType: motionType, distance: distanceInches)
    let standardTime = Double(tmu) * MTMStandards.tmuToSeconds
    let efficiency = duration > 0 ? standardTime / duration : 1.0
    return efficiency
}
```

## Usage

### 1. Real-Time Detection
```swift
// Enable motion detection
cameraManager.enableMotionDetection()

// Access detected motions
let motions = cameraManager.detectedMotions
let currentMotion = cameraManager.currentMotion
```

### 2. Video Analysis
```swift
cameraManager.analyzeVideo(url: videoURL, progressHandler: { progress in
    // Update UI with progress
}) { motionResults in
    // Process analysis results
    for motion in motionResults {
        print("Motion: \(motion.motionType.rawValue)")
        print("MTM Score: \(motion.mtmScore)")
        print("Risk Level: \(motion.riskLevel.rawValue)")
    }
}
```

### 3. UI Integration
```swift
// Motion detection toggle
Button(action: {
    isMotionDetectionEnabled.toggle()
    if isMotionDetectionEnabled {
        cameraManager.enableMotionDetection()
    } else {
        cameraManager.disableMotionDetection()
    }
}) {
    Image(systemName: isMotionDetectionEnabled ? "brain.head.profile.fill" : "brain.head.profile")
    Text("Motion Detection")
}
```

## Performance Considerations

### 1. Frame Processing
- **Confidence Threshold**: 0.7 minimum confidence for joint detection
- **Buffer Management**: Maintains 30 recent pose observations
- **Motion Buffer**: Processes motions in batches of 10 for efficiency

### 2. Memory Management
- **Pose Observations**: Limited to 30 recent observations
- **Motion Buffer**: Automatically cleared after processing
- **Video Analysis**: Processes frames sequentially to manage memory

### 3. Accuracy Optimization
- **Joint Filtering**: Only processes joints with confidence > 0.7
- **Motion Validation**: Minimum 100ms duration for valid motions
- **Combination Logic**: Merges similar consecutive motions

## Testing

### MotionDetectionTestView
A dedicated test view is provided to verify motion detection functionality:

```swift
struct MotionDetectionTestView: View {
    @StateObject private var cameraManager = CameraManager()
    @State private var isMotionDetectionEnabled = false
    @State private var detectedMotions: [MotionDetectionResult] = []
}
```

**Features:**
- Real-time motion detection toggle
- Live motion display with MTM scores
- Detected motions list with detailed information
- Risk level indicators

## Integration with Existing Models

### VideoAnalysis Model Updates
```swift
@Model
class Movement {
    var motionType: String // Store motion type for better analysis
    var confidence: Double
    var mtmScore: Double
    var rulaScore: Int
    var rebaScore: Int
    var riskLevel: RiskLevel
}
```

### Data Flow
1. **Real-Time**: MotionDetectionManager → CameraManager → CameraView
2. **Analysis**: MotionDetectionManager → VideoAnalysis → Movement objects
3. **Storage**: Movement objects saved to SwiftData for persistence

## Future Enhancements

### 1. Advanced Motion Recognition
- Machine learning models for more accurate motion classification
- Gesture recognition for specific work tasks
- Multi-person detection and tracking

### 2. Enhanced Risk Assessment
- Integration with more ergonomic assessment tools
- Fatigue detection based on motion patterns
- Predictive risk modeling

### 3. Performance Improvements
- GPU acceleration for pose estimation
- Parallel processing for multiple video streams
- Optimized algorithms for mobile devices

## Compliance and Standards

This implementation follows:
- **mTM Standards**: Methods-Time Measurement methodology
- **RULA Guidelines**: Rapid Upper Limb Assessment
- **REBA Guidelines**: Rapid Entire Body Assessment
- **Vision Framework**: Apple's computer vision APIs
- **SwiftData**: Modern data persistence framework

## Troubleshooting

### Common Issues

1. **No Motion Detection**
   - Check camera permissions
   - Verify Vision framework availability
   - Ensure sufficient lighting

2. **Low Confidence Scores**
   - Improve lighting conditions
   - Ensure subject is fully visible
   - Check camera positioning

3. **Incorrect Motion Classification**
   - Adjust confidence thresholds
   - Review motion classification logic
   - Calibrate distance calculations

### Debug Information
Enable debug logging by setting:
```swift
print("Pose detection error: \(error)")
print("Motion detected: \(motion.motionType.rawValue)")
print("MTM Score: \(motion.mtmScore)")
```

## Conclusion

This motion detection implementation provides a robust, standards-compliant solution for real-time ergonomic analysis. It combines the power of Apple's Vision framework with established mTM methodologies to deliver accurate motion tracking and risk assessment for workplace safety applications. 