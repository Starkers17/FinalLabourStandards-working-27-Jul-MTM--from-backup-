import Foundation
import SwiftData

@Model
class VideoAnalysis {
    var id: UUID
    var title: String
    var videoURL: URL?
    var createdAt: Date
    var duration: TimeInterval
    var movements: [Movement]
    var privacyProtected: Bool
    
    init(title: String, videoURL: URL? = nil) {
        self.id = UUID()
        self.title = title
        self.videoURL = videoURL
        self.createdAt = Date()
        self.duration = 0
        self.movements = []
        self.privacyProtected = true
    }
}

@Model
class Movement {
    var id: UUID
    var name: String
    var startTime: TimeInterval
    var endTime: TimeInterval
    var duration: TimeInterval
    var confidence: Double
    var mtmScore: Double
    var rulaScore: Int
    var rebaScore: Int
    var riskLevelString: String
    var motionType: String // Store the motion type for better analysis
    
    init(name: String, startTime: TimeInterval, endTime: TimeInterval) {
        self.id = UUID()
        self.name = name
        self.startTime = startTime
        self.endTime = endTime
        self.duration = endTime - startTime
        self.confidence = 0.0
        self.mtmScore = 0.0
        self.rulaScore = 0
        self.rebaScore = 0
        self.riskLevelString = RiskLevel.low.rawValue
        self.motionType = name
    }
    
    var riskLevel: RiskLevel {
        get {
            return RiskLevel(rawValue: riskLevelString) ?? .low
        }
        set {
            riskLevelString = newValue.rawValue
        }
    }
}

enum RiskLevel: String, CaseIterable, Codable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    
    var color: String {
        switch self {
        case .low: return "green"
        case .medium: return "orange"
        case .high: return "red"
        }
    }
}

 