//
//  SkeletalOverlayView.swift
//  FinalLabourStandards
//
//  Created by Sean Stark on 29/8/2025.
//

import SwiftUI
import Vision

struct SkeletalOverlayView: View {
    let bodyParts: [BodyPart]
    let frameSize: CGSize
    let contentRect: CGRect?
    let videoOrientation: CGImagePropertyOrientation?
    let videoNaturalSize: CGSize?

    init(bodyParts: [BodyPart], frameSize: CGSize, contentRect: CGRect? = nil, videoOrientation: CGImagePropertyOrientation? = nil, videoNaturalSize: CGSize? = nil) {
        self.bodyParts = bodyParts
        self.frameSize = frameSize
        self.contentRect = contentRect
        self.videoOrientation = videoOrientation
        self.videoNaturalSize = videoNaturalSize
    }
    
    var body: some View {
        Canvas { context, size in
            if let rect = contentRect {
                context.translateBy(x: rect.origin.x, y: rect.origin.y)
                drawSkeleton(in: context, size: rect.size)
            } else {
                drawSkeleton(in: context, size: size)
            }
        }
        .frame(width: frameSize.width, height: frameSize.height)
        .allowsHitTesting(false)
    }
    
    private func drawSkeleton(in context: GraphicsContext, size: CGSize) {
        let jointPositions = createJointPositions(from: bodyParts, in: size)
        
        // Draw skeleton connections
        drawSkeletonConnections(context: context, positions: jointPositions, size: size)
        
        // Draw joint points
        drawJointPoints(context: context, positions: jointPositions)
    }
    
    private func createJointPositions(from bodyParts: [BodyPart], in size: CGSize) -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        var positions: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        
        for bodyPart in bodyParts {
            let transformedPoint = transformVisionPoint(
                bodyPart.position,
                toSize: size,
                videoOrientation: videoOrientation,
                videoNaturalSize: videoNaturalSize
            )
            positions[bodyPart.type] = transformedPoint
        }
        
        return positions
    }
    
    /// Robust coordinate transformation from Vision Framework to overlay coordinates
    private func transformVisionPoint(
        _ visionPoint: CGPoint,
        toSize overlaySize: CGSize,
        videoOrientation: CGImagePropertyOrientation?,
        videoNaturalSize: CGSize?
    ) -> CGPoint {
        // Step 1: Clamp Vision coordinates to valid range
        let clampedX = max(0.0, min(1.0, visionPoint.x))
        let clampedY = max(0.0, min(1.0, visionPoint.y))

        // IMPORTANT: We already provide the correct frame orientation to Vision
        // via VNImageRequestHandler. Vision returns normalized points in that
        // oriented image space (origin at bottom-left). We only need to flip Y
        // to convert to SwiftUI's top-left coordinate system, then scale.
        let transformedPoint = CGPoint(x: clampedX, y: 1.0 - clampedY)

        // Step 2: Scale to overlay size
        return CGPoint(
            x: transformedPoint.x * overlaySize.width,
            y: transformedPoint.y * overlaySize.height
        )
    }
    
    private func drawSkeletonConnections(context: GraphicsContext, positions: [VNHumanBodyPoseObservation.JointName: CGPoint], size: CGSize) {
        let connections: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)] = [
            // Torso (no head, no root)
            (.leftShoulder, .rightShoulder),
            (.leftShoulder, .leftHip),
            (.rightShoulder, .rightHip),
            (.leftHip, .rightHip),
            
            // Left arm
            (.leftShoulder, .leftElbow),
            (.leftElbow, .leftWrist),
            
            // Right arm
            (.rightShoulder, .rightElbow),
            (.rightElbow, .rightWrist),
            
            // Left leg
            (.leftHip, .leftKnee),
            (.leftKnee, .leftAnkle),
            
            // Right leg
            (.rightHip, .rightKnee),
            (.rightKnee, .rightAnkle)
        ]
        
        for (startJoint, endJoint) in connections {
            guard let startPoint = positions[startJoint],
                  let endPoint = positions[endJoint] else { continue }
            
            // Create path for skeleton line
            var path = Path()
            path.move(to: startPoint)
            path.addLine(to: endPoint)
            
            // Draw the skeleton line with glow effect
            context.stroke(
                path,
                with: .color(.cyan.opacity(0.8)),
                style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )
            
            // Add glow effect
            context.stroke(
                path,
                with: .color(.cyan.opacity(0.4)),
                style: StrokeStyle(lineWidth: 6, lineCap: .round)
            )
        }
    }
    
    private func drawJointPoints(context: GraphicsContext, positions: [VNHumanBodyPoseObservation.JointName: CGPoint]) {
        // Only draw the whitelist joints explicitly, ignore any unexpected keys
        let whitelist: [VNHumanBodyPoseObservation.JointName] = [
            .leftShoulder, .rightShoulder,
            .leftElbow, .rightElbow,
            .leftWrist, .rightWrist,
            .leftHip, .rightHip,
            .leftKnee, .rightKnee,
            .leftAnkle, .rightAnkle
        ]
        for joint in whitelist {
            guard let position = positions[joint] else { continue }
            let radius: CGFloat = getJointRadius(for: joint)
            let color = getJointColor(for: joint)
            
            // Draw joint circle with glow
            let rect = CGRect(
                x: position.x - radius,
                y: position.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            
            // Glow effect
            context.fill(
                Path(ellipseIn: rect.insetBy(dx: -2, dy: -2)),
                with: .color(color.opacity(0.3))
            )
            
            // Main joint point
            context.fill(
                Path(ellipseIn: rect),
                with: .color(color)
            )
            
            // Inner highlight
            context.fill(Path(ellipseIn: rect.insetBy(dx: radius * 0.3, dy: radius * 0.3)), with: .color(.white.opacity(0.6)))
        }
    }
    
    private func getJointRadius(for joint: VNHumanBodyPoseObservation.JointName) -> CGFloat {
        switch joint {
        case .leftShoulder, .rightShoulder, .leftHip, .rightHip:
            return 7
        case .leftElbow, .rightElbow, .leftKnee, .rightKnee:
            return 6
        case .leftWrist, .rightWrist, .leftAnkle, .rightAnkle:
            return 5
        default:
            return 4
        }
    }
    
    private func getJointColor(for joint: VNHumanBodyPoseObservation.JointName) -> Color {
        switch joint {
        case .leftShoulder, .rightShoulder:
            return .green
        case .leftElbow, .rightElbow:
            return .blue
        case .leftWrist, .rightWrist:
            return .purple
        case .leftHip, .rightHip:
            return .orange
        case .leftKnee, .rightKnee:
            return .red
        case .leftAnkle, .rightAnkle:
            return .pink
        default:
            return .white
        }
    }
}

#Preview {
    // Create sample body parts for preview
    let sampleBodyParts: [BodyPart] = [
        BodyPart(type: .nose, position: CGPoint(x: 0.5, y: 0.8), confidence: 0.9),
        BodyPart(type: .leftShoulder, position: CGPoint(x: 0.4, y: 0.7), confidence: 0.9),
        BodyPart(type: .rightShoulder, position: CGPoint(x: 0.6, y: 0.7), confidence: 0.9),
        BodyPart(type: .leftElbow, position: CGPoint(x: 0.35, y: 0.55), confidence: 0.8),
        BodyPart(type: .rightElbow, position: CGPoint(x: 0.65, y: 0.55), confidence: 0.8),
        BodyPart(type: .leftWrist, position: CGPoint(x: 0.3, y: 0.4), confidence: 0.8),
        BodyPart(type: .rightWrist, position: CGPoint(x: 0.7, y: 0.4), confidence: 0.8),
        BodyPart(type: .leftHip, position: CGPoint(x: 0.45, y: 0.5), confidence: 0.9),
        BodyPart(type: .rightHip, position: CGPoint(x: 0.55, y: 0.5), confidence: 0.9),
        BodyPart(type: .leftKnee, position: CGPoint(x: 0.43, y: 0.3), confidence: 0.8),
        BodyPart(type: .rightKnee, position: CGPoint(x: 0.57, y: 0.3), confidence: 0.8),
        BodyPart(type: .leftAnkle, position: CGPoint(x: 0.41, y: 0.1), confidence: 0.7),
        BodyPart(type: .rightAnkle, position: CGPoint(x: 0.59, y: 0.1), confidence: 0.7)
    ]
    
    SkeletalOverlayView(
        bodyParts: sampleBodyParts,
        frameSize: CGSize(width: 300, height: 400)
    )
    .background(Color.black.opacity(0.3))
}