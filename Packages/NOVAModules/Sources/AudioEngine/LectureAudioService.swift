import Foundation
import Observation
import SwiftData
import AppCore
import DataLayer
import AssetManagement
#if os(iOS) && canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(Speech)
import Speech
#endif

/// Local lecture audio recorder (AVFoundation) and on-device speech transcriber (Speech).
@MainActor
@Observable
public final class LectureAudioService {
    public private(set) var isRecording: Bool = false
    public private(set) var lastTranscript: String = ""
    public private(set) var statusMessage: String?

    private let storage: AssetStorageService
    #if os(iOS) && canImport(AVFoundation)
    private var recorder: AVAudioRecorder?
    private var activeRecordingURL: URL?
    #endif

    public init(storage: AssetStorageService = AssetStorageService()) {
        self.storage = storage
    }

    public func startRecording() {
        #if os(iOS) && canImport(AVFoundation)
        do {
            try storage.ensureDirectoriesExist()
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
            try session.setActive(true)

            let fileName = "lecture_\(Int(Date().timeIntervalSince1970)).m4a"
            let url = storage.resolveURL(for: "audio/\(fileName)")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 22_050,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            newRecorder.record()
            self.recorder = newRecorder
            self.activeRecordingURL = url
            self.isRecording = true
            self.statusMessage = "Đang ghi âm bài giảng cục bộ…"
        } catch {
            self.statusMessage = "Không thể ghi âm: \(error.localizedDescription)"
        }
        #else
        self.statusMessage = "Ghi âm AVFoundation khả dụng trên iPhone/iPad."
        #endif
    }

    @discardableResult
    public func stopRecordingAndAttach(to page: NotePage, in context: ModelContext, deviceID: String) -> MediaAsset? {
        #if os(iOS) && canImport(AVFoundation)
        recorder?.stop()
        recorder = nil
        isRecording = false
        guard let url = activeRecordingURL,
              let data = try? Data(contentsOf: url) else {
            statusMessage = "Không có dữ liệu âm thanh."
            return nil
        }
        activeRecordingURL = nil
        let relativePath = "audio/\(url.lastPathComponent)"
        let asset = MediaAsset(
            kind: .audioRecording,
            fileName: url.lastPathComponent,
            mimeType: "audio/m4a",
            localRelativePath: relativePath,
            fileSizeBytes: Int64(data.count),
            checksumSHA256: AssetStorageService.sha256Hex(of: data),
            deviceID: deviceID
        )
        asset.uploadState = .pendingUpload
        context.insert(asset)
        asset.notePage = page
        asset.notePageID = page.id
        try? context.save()
        statusMessage = "Đã lưu bản ghi âm bài giảng."
        return asset
        #else
        isRecording = false
        return nil
        #endif
    }

    /// Transcribes a recorded lecture file on-device using Apple Speech framework (vi-VN / en-US).
    public func transcribeAudio(at relativePath: String, localeIdentifier: String = "vi-VN") async -> String {
        #if canImport(Speech)
        let url = storage.resolveURL(for: relativePath)
        guard FileManager.default.fileExists(atPath: url.path),
              let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
              recognizer.isAvailable else {
            return ""
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition

        final class ResumeOnceGate: @unchecked Sendable {
            private let lock = NSLock()
            private var resumed = false
            func tryAcquire() -> Bool {
                lock.lock()
                defer { lock.unlock() }
                if resumed { return false }
                resumed = true
                return true
            }
        }

        let gate = ResumeOnceGate()
        return await withCheckedContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    if gate.tryAcquire() {
                        continuation.resume(returning: result.bestTranscription.formattedString)
                    }
                } else if error != nil {
                    if gate.tryAcquire() {
                        continuation.resume(returning: "")
                    }
                }
            }
        }
        #else
        return ""
        #endif
    }
}
