# Retail Motion Analysis - Requirements Document

## 1. Overview

**App Name:** Final Labour Standards  
**Target Industry:** Retail (stores, warehouses, distribution centers)  
**Purpose:** Analyze worker movements to measure efficiency using Methods-Time Measurement (mTM) standards and identify ergonomic risks.

---

## 2. Core Motion Types (Retail-Focused)

The app detects **7 motion types** relevant to retail work:

| Motion | Description | Example Use Cases | TMU Range |
|--------|-------------|-------------------|-----------|
| **Reach** | Extending arm toward an object | Reaching for product on shelf, reaching into bin | 2-30 TMU |
| **Grasp** | Closing hand around object | Picking up product, grabbing box handle | 2 TMU |
| **Move** | Transporting object to new location | Moving product to cart, sliding box | 2-30 TMU |
| **Position** | Precise placement of object | Placing item on shelf, aligning product | 5-20 TMU |
| **Release** | Opening hand to let go of object | Dropping item in bin, releasing product | 2 TMU |
| **Turn** | Rotating body or twisting torso | Turning to face shelf, rotating to reach | 2-15 TMU |
| **Walk** | Moving body to new location | Walking between aisles, approaching shelf | 15+ TMU/step |

### Removed Motion Types (Not Needed for Retail)
- ~~Eye Travel~~ - Too granular, adds noise
- ~~Eye Focus~~ - Cannot be reliably detected from body pose
- ~~Disengage~~ - Rare in retail, often misclassified
- ~~Apply Pressure~~ - Difficult to detect without force sensors

---

## 3. Motion Detection Requirements

### 3.1 Detection Algorithm

The motion classifier must analyze:

| Data Point | Purpose | How Detected |
|------------|---------|--------------|
| **Joint Position** | Base tracking | Vision Framework body pose |
| **Velocity** | Distinguish Grasp (slowing) from Release (accelerating) | Position delta over 3 frames |
| **Acceleration** | Detect motion start/stop | Velocity delta |
| **Body Region** | Determine motion type | Which joints moved most |

### 3.2 Classification Logic

```
IF lower_body_movement > upper_body_movement THEN
    motion = Walk
    
ELSE IF arm_extending AND velocity_increasing THEN
    motion = Reach
    
ELSE IF wrist_velocity_decreasing AND arm_extended THEN
    motion = Grasp
    
ELSE IF arm_retracting AND holding_object THEN
    motion = Move
    
ELSE IF wrist_velocity_low AND arm_extended THEN
    motion = Position
    
ELSE IF wrist_velocity_increasing AND arm_extended THEN
    motion = Release
    
ELSE IF shoulder_rotation > threshold THEN
    motion = Turn
```

### 3.3 Detection Thresholds

| Parameter | Value | Notes |
|-----------|-------|-------|
| Minimum confidence | 0.5 | Vision Framework joint confidence |
| Minimum motion duration | 150ms | Ignore micro-movements |
| Frame analysis rate | 10 FPS | Balance accuracy vs performance |
| Velocity window | 3 frames | Smooth velocity calculation |
| Motion merge gap | 200ms | Combine same-type motions |

---

## 4. TMU Calculation (Simplified)

### 4.1 Formula-Based Approach

Replace lookup tables with simple formulas:

```swift
func calculateTMU(motionType: MotionType, distance: Double) -> Int {
    switch motionType {
    case .reach, .move:
        // TMU = base + (distance_inches * factor)
        return max(2, min(30, 2 + Int(distance * 1.5)))
    case .grasp:
        return 2
    case .release:
        return 2
    case .position:
        return max(5, min(20, 5 + Int(distance * 2)))
    case .turn:
        return max(2, min(15, 2 + Int(distance * 1.2)))
    case .walk:
        return max(15, Int(distance * 5))
    }
}
```

### 4.2 Time Conversion
- 1 TMU = 0.036 seconds
- Standard work pace = 100% efficiency

---

## 5. Risk Assessment (RULA/REBA Simplified)

### 5.1 Risk Levels

| Level | Score Range | Color | Action |
|-------|-------------|-------|--------|
| **Low** | 1-2 | 🟢 Green | Acceptable |
| **Medium** | 3-4 | 🟠 Orange | Investigate further |
| **High** | 5+ | 🔴 Red | Immediate action needed |

### 5.2 Risk Factors (Retail-Specific)

| Factor | Low Risk | Medium Risk | High Risk |
|--------|----------|-------------|-----------|
| **Arm height** | Below shoulder | At shoulder | Above shoulder |
| **Reach distance** | <12 inches | 12-24 inches | >24 inches |
| **Repetition** | <10/min | 10-20/min | >20/min |
| **Duration** | <2 hours | 2-4 hours | >4 hours |
| **Twisting** | None | Occasional | Frequent |

---

## 6. Technical Architecture

### 6.1 Simplified Component Structure

```
MotionDetectionManager (Core - ~200 lines max)
├── processFrame()         - Extract body pose
├── calculateVelocity()    - Track motion dynamics  
├── classifyMotion()       - Determine motion type
├── calculateTMU()         - Time measurement
└── assessRisk()           - Ergonomic scoring

CameraManager (Recording - existing)
├── startRecording()
├── stopRecording()
└── analyzeVideo()

VideoAnalysis (Data Model - existing)
├── movements[]
└── duration
```

### 6.2 Data Flow

```
Video Frame → Pose Detection → Velocity Calc → Motion Classification → TMU/Risk → Display
     ↓              ↓                ↓                  ↓                 ↓          ↓
  30 FPS      Vision API      3-frame avg      Rule-based logic      Formula    Timeline
```

---

## 7. User Interface Requirements

### 7.1 Motion Timeline

- Horizontal scrolling list of detected motions
- Color-coded by motion type
- Shows: motion name, TMU, risk level, confidence %
- Tap to seek video to that motion

### 7.2 Motion Colors

| Motion | Color | Icon |
|--------|-------|------|
| Reach | Orange | `hand.raised.fill` |
| Grasp | Purple | `hand.draw.fill` |
| Move | Blue | `arrow.right.circle.fill` |
| Position | Green | `target` |
| Release | Red | `hand.raised` |
| Turn | Indigo | `rotate.3d` |
| Walk | Mint | `figure.walk` |

### 7.3 Skeletal Overlay

- Real-time body tracking display
- Highlight active joints during motion
- Smooth animation (30 FPS target)

---

## 8. Performance Requirements

| Metric | Target | Notes |
|--------|--------|-------|
| Video analysis speed | Real-time or faster | Process while playing |
| Frame processing | <50ms per frame | Vision + classification |
| Memory usage | <200MB during analysis | Handle 5+ min videos |
| Battery impact | Minimal | Background processing |

---

## 9. Success Criteria

### 9.1 Accuracy Targets

| Motion Type | Detection Accuracy | Notes |
|-------------|-------------------|-------|
| Walk | >90% | Easiest to detect |
| Reach | >85% | Upper body dominant |
| Move | >80% | Similar to Reach |
| Turn | >80% | Shoulder rotation |
| Grasp | >70% | Velocity-based |
| Release | >70% | Velocity-based |
| Position | >65% | Hardest to distinguish |

### 9.2 User Experience

- Analysis completes within 1.5x video duration
- No false positives for stationary poses
- Smooth skeletal overlay with no jitter
- Clear, actionable risk assessments

---

## 10. Implementation Priorities

### Phase 1: Core Detection (Current Sprint)
1. ✅ Reduce motion types from 11 to 7
2. ⬜ Simplify TMU calculation (formula-based)
3. ⬜ Add velocity tracking
4. ⬜ Rewrite classification algorithm
5. ⬜ Add Walk detection (lower body)

### Phase 2: Refinement
1. ⬜ Tune detection thresholds
2. ⬜ Improve Grasp/Release accuracy
3. ⬜ Add motion sequence patterns

### Phase 3: Polish
1. ⬜ Performance optimization
2. ⬜ Extended video support
3. ⬜ Export reports

---

## 11. Code Reduction Goals

| File | Current Lines | Target Lines | Reduction |
|------|---------------|--------------|-----------|
| MotionDetectionManager.swift | ~570 | ~200 | 65% |
| VideoAnalysis.swift | 77 | 60 | 20% |
| **Total** | ~650 | ~260 | **60%** |

---

## 12. Appendix: mTM Reference

### Standard Retail Tasks

| Task | Typical Motions | Total TMU |
|------|-----------------|-----------|
| Pick item from shelf | Reach → Grasp → Move | ~35 TMU |
| Place item in cart | Move → Position → Release | ~25 TMU |
| Walk to next aisle | Walk (5 steps) | ~75 TMU |
| Stock shelf item | Reach → Grasp → Move → Position → Release | ~45 TMU |

### Conversion
- 1 TMU = 0.036 seconds
- 1 minute = 1,667 TMU
- 1 hour = 100,000 TMU

---

**Document Version:** 2.0  
**Last Updated:** November 2025  
**Status:** ✅ Ready for Implementation

