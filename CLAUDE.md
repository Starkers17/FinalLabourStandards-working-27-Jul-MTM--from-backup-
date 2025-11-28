# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Final Labour Standards is a production-ready iOS 18 SwiftUI app for video-based motion analysis using AI. The app records videos of people performing work tasks and automatically analyzes them using Apple's Vision Framework to detect movements, classify them according to Methods-Time Measurement (mTM) standards, and provide ergonomic risk assessments (RULA/REBA scoring).

## Build & Development Commands

### Xcode Project
- **Open Project**: Open `FinalLabourStandards.xcodeproj` in Xcode
- **Build**: ⌘+B or use Xcode's build system
- **Run**: ⌘+R (requires iOS Simulator or physical device)
- **Clean Build**: ⌘+Shift+K followed by ⌘+B

### Command Line Building
```bash
# Build for simulator
xcodebuild -project FinalLabourStandards.xcodeproj -scheme FinalLabourStandards -destination 'platform=iOS Simulator,name=iPhone 16' build

# Run tests
xcodebuild -project FinalLabourStandards.xcodeproj -scheme FinalLabourStandards test
```

### Requirements
- **iOS Deployment Target**: 18.0+
- **Xcode**: 26.0+ (Latest)
- **Swift**: 5.0+
- **Device Permissions**: Camera, Microphone, Photo Library access

## Architecture

### Core Components Structure
```
FinalLabourStandards/
├── Models/
│   └── VideoAnalysis.swift          # SwiftData models for video analysis data
├── Views/
│   ├── CameraView.swift             # Main camera interface with recording
│   ├── AssessmentView.swift         # Motion analysis results and review
│   ├── LibraryView.swift            # Saved video analyses library
│   ├── SettingsView.swift           # App configuration
│   └── PrivacyProtectionOverlay.swift # Face blurring UI overlay
├── Managers/
│   ├── CameraManager.swift          # AVFoundation camera/recording management
│   └── MotionDetectionManager.swift # Vision Framework AI motion detection
└── ContentView.swift                # Main app navigation with TabView
```

### Key Architecture Patterns
- **MVVM**: Views use `@ObservableObject` managers for business logic
- **SwiftData**: Modern data persistence for video analyses and movements
- **Vision Framework**: Real-time pose estimation for motion classification
- **NavigationStack**: iOS 17+ navigation with programmatic navigation to review screens

## Motion Analysis System

### AI Motion Detection (`MotionDetectionManager.swift`)
- Uses Apple's Vision Framework `VNDetectHumanBodyPoseRequest`
- Processes video frames at 10 FPS (every 0.1 seconds) for analysis
- Classifies 11 mTM motion types: Reach, Move, Turn, Apply Pressure, Grasp, Release, Position, Disengage, Eye Travel, Eye Focus, Walk
- Calculates Time Measurement Units (TMU) where 1 TMU = 0.036 seconds
- Provides RULA/REBA ergonomic risk scoring (1-7 and 1-11 scales)

### Data Flow
1. **Recording**: `CameraManager` captures video using AVFoundation
2. **Analysis**: `MotionDetectionManager` processes frames and detects movements
3. **Classification**: AI classifies movements into mTM categories with confidence scores
4. **Storage**: Results stored as `VideoAnalysis` objects in SwiftData
5. **Review**: `AssessmentView` displays color-coded movement timeline for review

## Key Features Implementation

### Video Analysis Workflow
- Automatic analysis flow: Record → Privacy Protection → Motion Analysis → Review
- Privacy protection with face blurring using Vision Framework
- Progress tracking with overlay UI during analysis
- Unified navigation to review screen upon completion

### Motion Classification Color System
- Each motion type has distinct color coding in UI (Orange for Reach, Blue for Move, etc.)
- 70x70px movement timeline buttons with visual hierarchy
- Color-coded risk levels (Low: Green, Medium: Orange, High: Red)

## Development Considerations

### Privacy & Security
- All video processing happens locally using Vision Framework
- Face detection and blurring for privacy compliance
- SwiftData stores all data locally on device
- Camera/photo library permissions properly configured

### Performance
- Async/await patterns for video analysis to prevent UI blocking
- Background processing for motion detection
- Memory management for large video files
- GPU acceleration through Vision Framework

### Testing
- Use `MotionDetectionTestView` for testing real-time motion detection
- Test files available in `FinalLabourStandardsTests/` and `FinalLabourStandardsUITests/`
- Manual testing workflow: Record → Analysis → Review → Library

## Code Conventions

### SwiftUI Patterns
- Use `@StateObject` for manager instances
- `@State` for local view state
- `@Published` properties in ObservableObject managers
- Modern iOS 17+ navigation with NavigationStack

### Data Models
- SwiftData `@Model` classes for persistence
- Proper model relationships between VideoAnalysis and Movement
- Error handling with fallback to in-memory storage if persistence fails

### File Organization
- Managers contain business logic and framework integrations
- Views are presentation-only with minimal logic
- Models define data structures and relationships
- Clear separation between UI and business logic