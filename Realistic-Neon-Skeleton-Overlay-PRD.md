# Realistic Neon Skeleton Overlay — PRD (for Cursor/Xcode)

> Replace the current line-and-dot pose overlay with an anatomically plausible, front-view “blue neon” skeleton that matches the provided reference image (skull + ribs + spine blocks + pelvis + long bones + hands/feet), rendered in real time on-device over the captured/played video.

**Inputs/Context**
- Current overlay implementation: `SkeletalOverlayView.swift` draws joints/segments with `Canvas`, and transforms Vision normalized points to view coordinates.
- Target platforms: iOS 17+ (SwiftUI + Vision). Runs fully on-device within the existing capture/review screens.
- Visual reference: “blue glow skeleton” image provided by the user (this PRD is the single source of truth for specs).

---

## 1) Goals & Non-Goals

**Goals**
1. Render a stylized, *front-view* neon skeleton that visually tracks the subject at 30–60 FPS.
2. Auto-scale and auto-align to the subject using Vision body pose joints.
3. Maintain high visual stability (minimal jitter), with smooth transitions when joints drop out.
4. Provide a configurable style system (color, glow, widths) and Level-of-Detail (LOD) for performance.

**Non-Goals (v1)**
- True 3D bones or AR occlusion.
- Multiple people simultaneously (best-effort if Vision returns multiple, but we’ll lock to primary).
- Medical accuracy beyond front-view plausibility.
- Back-view or profile rendering.

---

## 2) High-Level Design

We move from “lines + dots” to a **rigged 2D vector skeleton** composed of reusable **bone shapes**. Each shape is anchored to specific Vision joints (or a derived anchor) and is **scaled + rotated** per frame. We render all shapes in a single SwiftUI `Canvas` layer using additive blending and multi-pass glow.

**Pipeline**
1. **PoseStream** → Vision joints (`VNHumanBodyPoseObservation`) + confidence.
2. **RigSolver**
   - Per-frame smoothing (One-Euro filter or exponential smoothing).
   - Derive anchor rects for head/torso/pelvis from shoulders/hips/neck/nose.
   - Compute transforms for each bone (position, rotation, scale).
   - LOD selection based on face/body pixel height.
3. **Renderer (Canvas)**
   - Draw vector paths (bones) with **inner core**, **edge outline**, and **outer glow** passes.
   - Uses `.blendMode(.plusLighter)` and `blur`/`shadow` for neon bloom.
4. **Fail-safes**
   - Confidence thresholds per joint; fallback to mirrored/estimated transforms.
   - Graceful fade-out when tracking lost; snap-in prevention.

---

## 3) Skeleton Content (v1)

**Bone/Shape Library (front-view)**
- **Head & Neck**
  - *Skull*: frontal silhouette including eye sockets + jaw curve (single vector path).
  - *Cervical Spine*: 6–7 stacked rounded blocks or a single tapered column.
- **Torso**
  - *Ribcage*: rounded “basket” with sternum plate; 6–8 rib arcs (grouped path).
  - *Thoracic/Lumbar Spine*: stacked rounded blocks (grouped path), aligned midline.
  - *Clavicles*: thin arcs from sternum to acromion (shoulders).
- **Pelvis**
  - *Pelvic ring*: ilium arcs + sacrum notch (single grouped path).
- **Upper Limbs**
  - *Humerus* (L/R): long bone path with bulbous ends.
  - *Radius & Ulna* (L/R): dual paths tapered at wrist (merge visually as a double bone).
  - *Hand* (L/R): stylized palm + five rays; **LOD**: (L1) mitten palm + finger rays, (L2) add phalange segmentation.
- **Lower Limbs**
  - *Femur* (L/R): long bone with rounded head and condyles.
  - *Tibia & Fibula* (L/R): two shank bones (fibula thinner).
  - *Foot* (L/R): stylized midfoot + toes block; **LOD** similar to hand.

> **Note:** The **reference look** prefers thick long-bone silhouettes, a unified ribcage basket, and bright skull features. Hands/feet can be simplified at distance.

---

## 4) Anatomy → Vision Joint Mapping

**Joint Names** (Vision): `left/rightShoulder, left/rightElbow, left/rightWrist, left/rightHip, left/rightKnee, left/rightAnkle, neck, nose (if available)`.

**Anchors & Sizing Rules (v1)**
- **Skull Rect**
  - **Center**: if `nose` available → midpoint(neck, nose) shifted slightly upward; else: neck + 0.33×shoulderWidth upward.
  - **Width**: `0.9–1.1 × shoulderWidth` (clamped).
  - **Height**: `1.1 × skullWidth`.
  - **Rotation**: angle(neck → nose) if nose exists; else angle of shoulder line.
- **Neck Column**
  - From `neck` toward skull base; height ~ `0.18 × shoulderWidth`.
- **Ribcage Rect**
  - **Top**: slightly below shoulders (−0.08×shoulderWidth).
  - **Bottom**: `midpoint(leftHip, rightHip)` − small offset.
  - **Width**: `1.05 × shoulderWidth`.
  - **Center**: midpoint of shoulders projected toward hips by 35%.
  - **Rotation**: angle of shoulder line.
- **Spine**
  - Path from neck to pelvis center; segmented into 8–10 rounded blocks inside torso rect.
- **Pelvis Rect**
  - Center = midpoint(hips); width = hipWidth × 1.2; height = shoulderWidth × 0.5; rotation = hip line angle.
- **Long Bones**
  - **Humerus**: shoulder → elbow; **Forearm**: elbow → wrist (dual bone graphic; same transform).
  - **Femur**: hip → knee; **Shank**: knee → ankle (dual bone graphic).
  - Bone **scale** = segment length; **thickness** scales with view height (see §6 Visual Spec).
- **Hands/Feet**
  - Hand: anchored at wrist with length = `0.35 × forearmLength`, rotated to wrist–index-direction (approx wrist → elbow).
  - Foot: anchored at ankle with length = `0.4 × shankLength`, rotated to ankle–knee direction (slight forward offset).

**Derived Measurements**
- `shoulderWidth = distance(leftShoulder, rightShoulder)`
- `hipWidth = distance(leftHip, rightHip)`
- Segment rotation = `atan2(p2.y−p1.y, p2.x−p1.x)`

---

## 5) Visual Spec (match “blue glow”)

**Color (sRGB)**
- **Core neon**: `#00E5FF` (cyan-blue).
- **Edge outline**: white (10–20% opacity) to simulate inner bloom.
- **Outer glow**: same cyan with lower alpha, plus blur.

**Stroke/Fill**
- Long bones, ribs, skull, pelvis are **filled shapes** (solid cyan) with:
  1) **Inner core**: solid fill + 2–3 pt inner white highlight along centerline (optional).
  2) **Edge outline**: 3–5 pt stroke (white 30–50%).
  3) **Outer glow**: duplicated path with 10–24 pt stroke, low-alpha cyan, blurred.
- **Blend**: `.blendMode(.plusLighter)` for additive neon.

**Glow Implementation**
- Pass A: draw all core shapes.
- Pass B: draw outlines.
- Pass C: draw expanded strokes with `.blur(radius: 8–16)` (or Canvas `filter` scope).
- Optionally, render to an offscreen layer and blur once for perf.

**Depth/Ordering**
1. Spine → Ribcage → Pelvis → Long bones → Hands/Feet → Skull (topmost).

**LOD**
- L0 (fallback): current lines (thin) for < 180 px person height or < 20 FPS.
- L1 (default): all shapes except finger/toe details.
- L2 (near): add basic finger/toe segmentation and clavicles.

---

## 6) Motion Stability & Quality

**Smoothing**
- Apply a **One-Euro filter** (or exp smoothing α=0.35) to joint positions and angles.
- Confidence gate: ignore joints with confidence < 0.3; hold last good value up to 300 ms; if longer, fade that bone to 0% opacity over 0.2 s.

**Clamps**
- Ratio clamp per segment: allowed bone length change per frame ≤ ±12%.
- Angle velocity clamp to prevent flips: ≤ 45° per frame (else interpolate).

**Missing Data**
- If one side missing, mirror from the other using torso center as symmetry axis.
- If hips missing but knees present, estimate hip line by back-projecting femurs.

**Frame Budget**
- Target ≤ 5 ms CPU on A16/A17 for 1080p overlay; maintain ≥ 30 FPS end-to-end.

---

## 7) Public API (new)

```swift
// MARK: - Config

public struct RealisticSkeletonStyle {
    public var coreColor: Color           // default #00E5FF
    public var outlineOpacity: Double     // 0.3–0.5
    public var glowOpacity: Double        // 0.2–0.35
    public var coreStroke: CGFloat        // scales with view height
    public var outlineStroke: CGFloat
    public var glowStroke: CGFloat
    public var blurRadius: CGFloat
    public var blendModePlusLighter: Bool
}

// MARK: - SwiftUI View

public struct RealisticSkeletonOverlayView: View {
    public init(
        bodyParts: [BodyPart],
        frameSize: CGSize,
        contentRect: CGRect? = nil,
        style: RealisticSkeletonStyle = .default,
        lod: LOD = .auto
    )
}
```

**Notes**
- Mirrors the existing overlay view’s API so it’s a drop-in replacement, using the same `contentRect`, `frameSize`, and Vision normalization approach already in place.

---

## 8) Internal Structure

```
PoseStream        // wraps Vision results + timestamps
  ↓
RigSolver         // smoothing + anchors + transforms per bone
  ↓               // outputs [BoneInstance]
SkeletonRenderer  // Canvas drawing with multi-pass glow
  ↓
SwiftUI Layer     // overlay view (hit-testing disabled)
```

**Core Types**
- `BoneModel { id, shape: BoneShape, anchor: BoneAnchor }`
- `BoneAnchor { type: .segment(p1Joint, p2Joint) | .rect(TorsoKind) | .point(joint, sizeRule) }`
- `BoneInstance { modelID, transform: CGAffineTransform, opacity: Double, lod: LOD }`
- `TorsoKind = .skull, .ribcage, .pelvis, .spine`

**BoneShape Protocol**
```swift
protocol BoneShape {
    func path(in rect: CGRect) -> Path  // vector path generation
}
```
Provide factory shapes coded as SwiftUI `Path` (keeps assets code-only; optional SVG import later).

---

## 9) Auto-Scaling Rules (detail)

- **Stroke/Glow scaling** with view height `H`:
  - `coreStroke = clamp(H * 0.004, 2, 6)`
  - `outlineStroke = coreStroke + 2`
  - `glowStroke = coreStroke * 6 … 10`
  - `blurRadius = coreStroke * 3 … 6`
- **Shape thickness** inside rects (e.g., long bones) = 12–18% of bone length (LOD-dependent).

---

## 10) Integration Plan (Cursor Tasks)

1. **Scaffold**
   - Create new module `RealisticSkeletonOverlay/`.
   - Add `RealisticSkeletonOverlayView` + `RealisticSkeletonStyle`.
2. **Shapes**
   - Implement `SkullShape`, `RibcageShape`, `PelvisShape`, `SpineStackShape`,
     `LongBoneShape`, `DualBoneShape` (radius/ulna, tibia/fibula),
     `HandShape`, `FootShape`.
3. **RigSolver**
   - Port current point transform logic and add smoothing + clamps.
   - Implement anchor calculators (§4).
4. **Renderer**
   - Single `Canvas` with three passes (core, outline, glow).
   - Use `.blendMode(.plusLighter)` during glow pass only.
   - Cache `Path`s per bone and reuse with transforms.
5. **LOD**
   - Implement `.auto` based on face/torso pixel height.
6. **UI Toggles (Debug)**
   - Show joints/segments (legacy) on top of the neon skeleton.
   - Toggle per-pass visibility, show FPS, and joint confidences.
7. **Fallback**
   - If `PoseStream` stale > 300 ms → fade overlay; resume smoothly.

---

## 11) Acceptance Criteria

- Visual match to reference:
  - **Color/Glow** visually indistinguishable at typical viewing distance.
  - **Proportion**: skull width within ±10% of shoulder width; ribcage/pelvis bounds align with torso within ±8 px at 1080p.
- **Stability**: No visible jitter at rest; bones don’t “pop” when a joint drops for <300 ms.
- **Performance**: ≥ 30 FPS on iPhone 13 Pro; ≥ 45 FPS on iPhone 15 Pro in review screen.
- **Safety**: Overlay never blocks playback controls; hit-testing disabled.
- **Resilience**: When subject leaves frame, overlay fades out within 250 ms; returns within 250 ms when detected again.

---

## 12) Testing & QA

- **Scenarios**
  - Bright/dim indoor lighting; partial occlusion by furniture.
  - Fast arm swings; walking toward/away from camera.
  - Phone rotations; different aspect ratios.
- **Metrics**
  - FPS overlay (in-app counter).
  - Dropout rate (frames with < 70% joints available).
  - Mean pixel deviation of ribcage & pelvis bounds to derived torso rect.

---

## 13) Risks & Mitigations

- **Vision jitter / missing joints** → smoothing + confidence gating; symmetric mirroring; fade.
- **Glow perf cost** → cache paths; group into one blurred layer pass; prefer `.plusLighter` over multiple heavy shadows.
- **Anatomy mismatch for extreme poses** → clamp rotations; LOD downgrade to simplified long bones when angles are extreme.

---

## 14) Future Work (out of v1)

- Depth-aware occlusion with Person Segmentation or ARKit depth.
- Per-pixel bloom (Metal shader) for higher-end devices.
- Back/profile views (pose classification → different rigs).
- Theme variants (green/red/orange safety overlays).

---

## 15) Migration Notes

- Keep `SkeletalOverlayView` available behind a feature flag for quick rollback.
- New view should accept the same `bodyParts`, `frameSize`, and `contentRect` so call-sites remain unchanged.

---

## 16) Deliverables

- `RealisticSkeletonOverlayView.swift` (+ shapes, solver, style).
- Unit tests for anchor math & smoothing.
- Demo screen with side-by-side **legacy vs neon** overlays and toggles.
- Brief README with tuning guidance (stroke/blur, LOD thresholds).

---

## 17) Definition of Done

- All acceptance criteria met across the test matrix.
- Code reviewed, documented, and guarded by a feature flag.
- Demo video recorded showing parity with the reference look in typical lighting.

---

**Appendix A — Smoothing (One-Euro Defaults)**
- `minCutoff = 1.3`, `beta = 0.03` for positions; `minCutoff = 1.7`, `beta = 0.02` for angles.
- Clamp acceleration to reduce flip-flops on elbows/knees.

**Appendix B — Style Defaults**
```text
coreColor: #00E5FF
coreStroke: auto (≈ H * 0.004)
outlineOpacity: 0.4
glowOpacity: 0.28
glowStroke: coreStroke * 8
blurRadius: coreStroke * 4
blendModePlusLighter: true
```
