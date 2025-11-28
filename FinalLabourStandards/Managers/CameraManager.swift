import AVFoundation
import UIKit
import Photos
import Combine
import Vision

class CameraManager: NSObject, ObservableObject {
    @Published var session = AVCaptureSession()
    @Published var isRecording = false
    @Published var permissionGranted = false
    @Published var sessionRunning = false
    @Published var isMotionDetectionEnabled = false
    
    private var videoOutput = AVCaptureMovieFileOutput()
    private var videoDataOutput = AVCaptureVideoDataOutput()
    private var videoDeviceInput: AVCaptureDeviceInput?
    private var currentPosition: AVCaptureDevice.Position = .back
    private var recordingCompletionHandler: ((URL) -> Void)?
    @Published var motionDetectionManager = MotionDetectionManager()
    
    override init() {
        super.init()
        setupSession()
        setupMotionDetection()
    }
    
    func checkPermissions() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            permissionGranted = true
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.permissionGranted = granted
                    if granted {
                        self?.startSession()
                    }
                }
            }
        case .denied, .restricted:
            permissionGranted = false
        @unknown default:
            permissionGranted = false
        }
    }
    
    private func setupSession() {
        print("Setting up camera session...")
        session.beginConfiguration()
        
        // Add video input
        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: currentPosition) else {
            print("Failed to get video device")
            return
        }
        print("Video device found: \(videoDevice.localizedName)")
        
        do {
            videoDeviceInput = try AVCaptureDeviceInput(device: videoDevice)
            if session.canAddInput(videoDeviceInput!) {
                session.addInput(videoDeviceInput!)
                print("Video input added successfully")
            } else {
                print("Cannot add video input to session")
            }
        } catch {
            print("Failed to create video input: \(error)")
            return
        }
        
        // Add audio input
        guard let audioDevice = AVCaptureDevice.default(for: .audio) else {
            print("Failed to get audio device")
            return
        }
        
        do {
            let audioInput = try AVCaptureDeviceInput(device: audioDevice)
            if session.canAddInput(audioInput) {
                session.addInput(audioInput)
            }
        } catch {
            print("Failed to create audio input: \(error)")
        }
        
        // Add video output for recording
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
        }
        
        // Add video data output for motion detection
        videoDataOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "video.queue"))
        if session.canAddOutput(videoDataOutput) {
            session.addOutput(videoDataOutput)
        }
        
        session.commitConfiguration()
    }
    
    private func setupMotionDetection() {
        motionDetectionManager = MotionDetectionManager()
    }
    
    // MARK: - Motion Detection
    func enableMotionDetection() {
        isMotionDetectionEnabled = true
        motionDetectionManager.startDetection()
    }
    
    func disableMotionDetection() {
        isMotionDetectionEnabled = false
        motionDetectionManager.stopDetection()
    }
    
    var detectedMotions: [MotionDetectionResult] {
        return motionDetectionManager.detectedMotions
    }
    
    var currentMotion: MotionDetectionResult? {
        return motionDetectionManager.currentMotion
    }
    
    func analyzeVideo(url: URL, progressHandler: @escaping (Double) -> Void, completion: @escaping ([MotionDetectionResult]) -> Void) {
        motionDetectionManager.analyzeVideo(url: url, progressHandler: progressHandler, completion: completion)
    }
    
    func startSession() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            print("Starting camera session...")
            self.session.startRunning()
            print("Camera session started: \(self.session.isRunning)")
            DispatchQueue.main.async {
                self.sessionRunning = self.session.isRunning
            }
        }
    }
    
    func stopSession() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.stopRunning()
        }
    }
    
    func startRecording(completion: @escaping (URL) -> Void) {
        guard !isRecording else { return }
        
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let videoName = "video_\(Date().timeIntervalSince1970).mov"
        let videoURL = documentsPath.appendingPathComponent(videoName)
        
        recordingCompletionHandler = completion
        videoOutput.startRecording(to: videoURL, recordingDelegate: self)
        isRecording = true
    }
    
    func stopRecording() {
        guard isRecording else { return }
        
        videoOutput.stopRecording()
        isRecording = false
    }
    
    func flipCamera() {
        session.beginConfiguration()
        
        // Remove existing input
        if let existingInput = videoDeviceInput {
            session.removeInput(existingInput)
        }
        
        // Switch position
        currentPosition = currentPosition == .back ? .front : .back
        
        // Add new input
        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: currentPosition) else {
            print("Failed to get video device")
            return
        }
        
        do {
            videoDeviceInput = try AVCaptureDeviceInput(device: videoDevice)
            if session.canAddInput(videoDeviceInput!) {
                session.addInput(videoDeviceInput!)
            }
        } catch {
            print("Failed to create video input: \(error)")
        }
        
        session.commitConfiguration()
    }
}

extension CameraManager: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        if let error = error {
            print("Recording error: \(error)")
            return
        }
        
        // Save to photo library
        PHPhotoLibrary.requestAuthorization { status in
            if status == .authorized {
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: outputFileURL)
                }) { success, error in
                    if let error = error {
                        print("Failed to save video: \(error)")
                    }
                }
            }
        }
        
        // Call completion handler with the recorded video URL
        DispatchQueue.main.async { [weak self] in
            self?.recordingCompletionHandler?(outputFileURL)
            self?.recordingCompletionHandler = nil
        }
    }
}

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard isMotionDetectionEnabled else { return }
        
        // Process frame for motion detection
        motionDetectionManager.processFrame(sampleBuffer)
    }
} 