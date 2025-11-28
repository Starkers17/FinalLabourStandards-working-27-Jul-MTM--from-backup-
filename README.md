# Final Labour Standards - Motion Analysis App

A clean, modern iOS app for video capture and motion analysis with privacy protection. The app allows users to record or import videos of people performing tasks and automatically breaks them down into individual movements for ergonomic analysis.

## Current Implementation Status

✅ **Completed Features:**
- Camera interface with live preview and integrated status indicators
- Video recording functionality with automatic analysis flow
- Camera controls (flip camera)
- Streamlined video import with direct library access
- Privacy protection overlay with progress tracking
- Motion analysis overlay with progress tracking
- Unified navigation flow for both recorded and imported videos
- Automatic navigation to review window upon analysis completion
- Basic app navigation structure with TabView
- SwiftData integration for local data persistence

🔄 **In Progress:**
- Motion analysis algorithms (simulated with sample data)
- Video processing pipeline (simulated)

⏳ **Planned:**
- Real MTM-1, RULA, and REBA scoring algorithms
- Actual movement detection and segmentation
- Risk assessment categorization with real analysis

## Features

### 🎥 Video Capture & Import
- **Live Camera Recording**: Record videos directly in the app with a clean, intuitive interface
- **Automatic Analysis Flow**: Recorded videos automatically trigger privacy protection and motion analysis
- **Camera Controls**: Flip between front and rear cameras with real-time preview
- **Direct Video Import**: Import existing videos directly from photo library without intermediate screens
- **Privacy Protection**: Automatic face blurring with progress overlay
- **Motion Analysis**: Automatic movement analysis with progress tracking
- **Unified Navigation**: Both recorded and imported videos follow the same analysis and review flow

### 📊 Motion Analysis
- **Movement Detection**: Automatically identifies and segments individual movements (currently simulated)
- **Ergonomic Assessment**: Provides MTM-1, RULA, and REBA scores for each movement
- **Risk Assessment**: Categorizes movements by risk level (Low, Medium, High)
- **Confidence Scoring**: AI confidence levels for analysis accuracy
- **Progress Tracking**: Real-time progress indicators for both privacy protection and motion analysis

### 📱 User Interface
- **Clean Design**: Modern, minimalist interface matching contemporary iOS design patterns
- **Tab Navigation**: Easy navigation between Capture, Library, and Settings
- **Integrated Camera Interface**: Camera status indicators and privacy protection messages integrated within the camera view
- **Streamlined Workflow**: Removed manual steps - videos automatically proceed to analysis
- **Consistent Overlays**: Privacy and motion analysis overlays appear in the same position and style

### 🔒 Privacy & Security
- **Face Blurring**: Automatic privacy protection with face detection and blurring
- **Local Storage**: All data stored locally on device using SwiftData
- **Privacy Settings**: Configurable privacy protection settings

## Architecture

The app follows a clean architecture pattern with the following structure:

```
FinalLabourStandards/
├── Models/
│   └── VideoAnalysis.swift          # Data models for video analysis and movements
├── Views/
│   ├── CameraView.swift             # Main camera interface with unified analysis flow
│   ├── AssessmentView.swift         # Motion analysis results display
│   ├── LibraryView.swift            # Saved analyses library
│   ├── SettingsView.swift           # App settings and configuration
│   └── PrivacyProtectionOverlay.swift # Privacy protection UI overlay
├── Managers/
│   └── CameraManager.swift          # Camera and recording functionality with completion handlers
└── FinalLabourStandardsApp.swift    # App entry point with SwiftData configuration
```

### Recent Updates

**Unified Video Analysis Flow:**
- Both recorded and imported videos now follow the same analysis sequence
- Automatic navigation to review window upon analysis completion
- Streamlined video import - direct library access without intermediate screens
- Removed manual video naming and analysis initiation steps
- Privacy protection overlay appears first, followed by motion analysis overlay
- Consistent overlay positioning and styling within camera window

**Camera Interface Enhancements:**
- Camera ready indicator integrated into camera window (top-right corner)
- Privacy protection message positioned at bottom center of camera view
- Removed redundant "Video Capture" heading for cleaner interface
- Enhanced camera preview with proper session management and debugging
- Real-time camera status tracking and visual feedback
- Camera window height set to 600px for optimal viewing

**Technical Improvements:**
- Added completion handlers to CameraManager for recording callbacks
- Implemented unified navigation state management in ContentView
- Fixed deprecated AVPlayer initialization for iOS 18+ compatibility
- Updated onChange modifiers to new iOS 17+ syntax
- Enhanced error handling and debugging capabilities

## Technical Stack

- **SwiftUI**: Modern declarative UI framework with NavigationStack
- **SwiftData**: Local data persistence for video analysis and movements
- **AVFoundation**: Camera and video handling with AVCaptureSession
- **PhotosUI**: Photo library integration with PhotosPicker
- **AVKit**: Video playback and controls in assessment view

## Setup Instructions

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd FinalLabourStandards
   ```

2. **Open in Xcode**
   - Open `FinalLabourStandards.xcodeproj` in Xcode
   - Select your target device or simulator

3. **Configure Permissions**
   The app requires the following permissions (already configured in Info.plist):
   - Camera access for video recording
   - Photo library access for video import
   - Microphone access for audio recording

4. **Build and Run**
   - Press `Cmd+R` to build and run the app
   - Grant permissions when prompted

## Usage

### Recording a Video
1. Open the app and navigate to the "Capture" tab
2. Point the camera at the person performing the task
3. Verify the "Camera Ready" indicator is green in the top-right corner of the camera view
4. Tap the red record button to start recording
5. Tap again to stop recording
6. The app automatically:
   - Shows privacy protection overlay with progress
   - Shows motion analysis overlay with progress
   - Navigates to the review window when complete

### Importing a Video
1. Tap the "Import" button on the camera screen
2. Select a video from your photo library
3. The app automatically:
   - Shows privacy protection overlay with progress
   - Shows motion analysis overlay with progress
   - Navigates to the review window when complete

### Viewing Analysis Results
1. The app automatically navigates to the review window after analysis
2. View the video with privacy protection applied
3. Review movement timeline and individual movements
4. Check MTM-1, RULA, and REBA scores for each movement
5. Navigate to the "Library" tab to see all saved analyses

## Privacy Features

- **Automatic Face Detection**: The app automatically detects faces in videos
- **Real-time Blurring**: Faces are blurred during recording and analysis
- **Privacy Compliance**: Designed to meet workplace privacy requirements
- **Local Processing**: All analysis is performed locally on the device
- **Progress Tracking**: Visual feedback during privacy protection process

## Future Enhancements

- [ ] Real-time motion tracking and analysis algorithms
- [ ] Advanced ergonomic algorithms (MTM-1, RULA, REBA) implementation
- [ ] Export functionality for reports and analysis data
- [ ] Cloud synchronization for cross-device access
- [ ] Multi-language support for international users
- [ ] Custom analysis templates and workflows
- [ ] Enhanced privacy protection with AI-powered face detection
- [ ] Batch processing for multiple videos
- [ ] Advanced filtering and search in library

## Requirements

- iOS 17.0+
- Xcode 15.0+
- Swift 5.9+

## License

This project is licensed under the MIT License - see the LICENSE file for details. 