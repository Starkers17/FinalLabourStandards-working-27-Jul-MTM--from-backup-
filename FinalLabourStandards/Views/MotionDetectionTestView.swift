import SwiftUI
import AVFoundation

struct MotionDetectionTestView: View {
    @StateObject private var cameraManager = CameraManager()
    @State private var isMotionDetectionEnabled = false
    @State private var detectedMotions: [MotionDetectionResult] = []
    @State private var currentMotion: MotionDetectionResult?
    
    var body: some View {
        VStack {
            Text("Motion Detection Test")
                .font(.title)
                .padding()
            
            // Camera preview
            ZStack {
                if cameraManager.permissionGranted {
                    CameraPreviewView(session: cameraManager.session)
                        .frame(height: 400)
                        .cornerRadius(16)
                        .overlay(
                            // Motion detection status overlay
                            VStack {
                                HStack {
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 4) {
                                        HStack {
                                            Circle()
                                                .fill(isMotionDetectionEnabled ? Color.green : Color.gray)
                                                .frame(width: 8, height: 8)
                                            Text(isMotionDetectionEnabled ? "Motion Detection ON" : "Motion Detection OFF")
                                                .font(.caption)
                                                .foregroundColor(isMotionDetectionEnabled ? .green : .gray)
                                        }
                                        
                                        if let currentMotion = currentMotion {
                                            HStack {
                                                Text(currentMotion.motionType.rawValue)
                                                    .font(.caption)
                                                    .fontWeight(.semibold)
                                                    .foregroundColor(.white)
                                                
                                                Text("\(String(format: "%.1f", currentMotion.mtmScore)) TMU")
                                                    .font(.caption2)
                                                    .foregroundColor(.white.opacity(0.8))
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color(currentMotion.riskLevel.color).opacity(0.8))
                                            .cornerRadius(6)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.black.opacity(0.7))
                                    .cornerRadius(8)
                                }
                                Spacer()
                            }
                            .padding(.top, 16)
                            .padding(.horizontal, 16)
                        )
                } else {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.gray.opacity(0.3))
                        .frame(height: 400)
                        .overlay(
                            VStack {
                                Image(systemName: "camera.fill")
                                    .font(.largeTitle)
                                    .foregroundColor(.gray)
                                Text("Camera Access Required")
                                    .font(.headline)
                                    .foregroundColor(.gray)
                            }
                        )
                }
            }
            .padding()
            
            // Controls
            VStack(spacing: 20) {
                // Motion detection toggle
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
                        Text(isMotionDetectionEnabled ? "Disable Motion Detection" : "Enable Motion Detection")
                    }
                    .padding()
                    .background(isMotionDetectionEnabled ? Color.green : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                
                // Detected motions list
                VStack(alignment: .leading, spacing: 10) {
                    Text("Detected Motions (\(detectedMotions.count))")
                        .font(.headline)
                    
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(detectedMotions, id: \.startTime) { motion in
                                MotionDetectionRow(motion: motion)
                            }
                        }
                    }
                    .frame(maxHeight: 200)
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(10)
            }
            .padding()
        }
        .onAppear {
            cameraManager.checkPermissions()
        }
        .onChange(of: cameraManager.permissionGranted) { oldValue, granted in
            if granted {
                cameraManager.startSession()
            }
        }
        .onChange(of: cameraManager.currentMotion) { oldValue, motion in
            currentMotion = motion
        }
        .onChange(of: cameraManager.detectedMotions) { oldValue, motions in
            detectedMotions = motions
        }
    }
}

struct MotionDetectionRow: View {
    let motion: MotionDetectionResult
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(motion.motionType.rawValue)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("Duration: \(String(format: "%.2f", motion.duration))s")
                    .font(.caption)
                    .foregroundColor(.gray)
                
                Text("Distance: \(String(format: "%.3f", motion.distance))")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(String(format: "%.1f", motion.mtmScore)) TMU")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("Confidence: \(String(format: "%.1f", motion.confidence * 100))%")
                    .font(.caption)
                    .foregroundColor(.gray)
                
                Text(motion.riskLevel.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color(motion.riskLevel.color).opacity(0.2))
                    .foregroundColor(Color(motion.riskLevel.color))
                    .cornerRadius(4)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(8)
        .shadow(radius: 2)
    }
}

#Preview {
    MotionDetectionTestView()
} 