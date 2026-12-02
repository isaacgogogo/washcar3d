import AVFoundation
import Foundation
import UIKit

/// 効果音。素材は scripts/generate_sounds.mjs で書き出した WAV。
@MainActor
public final class ASMRSoundEngine {
    public enum Effect: String, CaseIterable {
        case passbyA = "passby_a", passbyB = "passby_b", passbyTruck = "passby_truck"
        case carArrive = "car_arrive", carLeave = "car_leave", horn
        case doorChime = "door_chime", register, stageDone = "stage_done", finish, rare, upgrade, tap, trigger, squeak, leave
    }

    private enum Loop: String, CaseIterable {
        case street = "loop_street", jet = "loop_jet", hit = "loop_hit", shower = "loop_shower"
        case foam = "loop_foam", scrub = "loop_scrub", towel = "loop_towel", polish = "loop_polish"
    }

    public var soundEnabled: Bool = true {
        didSet {
            engine?.mainMixerNode.outputVolume = soundEnabled ? 1 : 0
            if soundEnabled { start() }
        }
    }
    public var hapticsEnabled: Bool = true

    private var engine: AVAudioEngine?
    private var loops: [Loop: AVAudioPlayerNode] = [:]
    private var volume: [Loop: Float] = [:]
    private var target: [Loop: Float] = [:]
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var voices: [AVAudioPlayerNode] = []
    private var nextVoice = 0
    private var suspended = false
    private var lastHaptic: CFTimeInterval = 0
    private var lastSqueak: CFTimeInterval = 0
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let notice = UINotificationFeedbackGenerator()

    public init() {}

    // MARK: - 準備

    private static func load(_ name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: name, withExtension: "wav"),
              let file = try? AVAudioFile(forReading: url),
              let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buf)) != nil else { return nil }
        return buf
    }

    public func start() {
        guard soundEnabled, !suspended else { return }
        if let engine {
            if !engine.isRunning { resumeEngine(engine) }
            return
        }
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        let e = AVAudioEngine()
        for name in Loop.allCases.map(\.rawValue) + Effect.allCases.map(\.rawValue) {
            buffers[name] = Self.load(name)
        }
        for loop in Loop.allCases {
            guard let b = buffers[loop.rawValue] else { continue }
            let node = AVAudioPlayerNode()
            e.attach(node)
            e.connect(node, to: e.mainMixerNode, format: b.format)
            node.volume = 0
            loops[loop] = node
        }
        guard let mono = buffers[Effect.tap.rawValue]?.format else { return }
        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            e.attach(node)
            e.connect(node, to: e.mainMixerNode, format: mono)
            voices.append(node)
        }
        engine = e
        resumeEngine(e)

        let center = NotificationCenter.default
        for name in [Notification.Name.AVAudioEngineConfigurationChange, AVAudioSession.interruptionNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.start() }
            }
        }
    }

    private func resumeEngine(_ e: AVAudioEngine) {
        guard (try? e.start()) != nil else { return }
        for (loop, node) in loops {
            guard let b = buffers[loop.rawValue] else { continue }
            node.stop()
            node.scheduleBuffer(b, at: nil, options: .loops)
            node.volume = volume[loop] ?? 0
            node.play()
        }
    }

    public func suspend() {
        suspended = true
        target = target.mapValues { _ in 0 }
        engine?.pause()
    }

    public func resume() {
        suspended = false
        start()
    }

    // MARK: - ループ

    public func setStreetLevel(_ v: Float) { target[.street] = v }

    /// 噴射系は押している間、こする系は動いている間だけ鳴る
    public func updateTool(stage: WashStage, onCar: Bool, speed: Float, working: Bool) {
        start()
        for l in Loop.allCases where l != .street { target[l] = 0 }
        let motion = min(1, speed / 1.2)
        switch stage {
        case .preRinse:
            target[.shower] = onCar ? 0.55 : 0.42
            target[.hit] = onCar ? 0.16 : 0
        case .powerRinse:
            target[.jet] = 0.42
            target[.hit] = onCar ? 0.5 : 0
        case .snowFoam:
            target[.foam] = onCar ? 0.6 : 0.45
        case .handScrub:
            target[.scrub] = onCar ? motion * 0.75 : 0
        case .drySqueegee:
            target[.towel] = onCar ? motion * 0.7 : 0
            let now = CACurrentMediaTime()
            if onCar && working && motion > 0.75 && now - lastSqueak > 1.6 {
                lastSqueak = now
                play(.squeak, volume: 0.25)
            }
        case .waxPolish:
            target[.polish] = onCar ? 0.34 + motion * 0.16 : 0.22
        }
        guard hapticsEnabled, onCar, working else { return }
        let now = CACurrentMediaTime()
        let interval = stage.isSpray ? 0.11 : 0.075
        if now - lastHaptic > interval {
            lastHaptic = now
            soft.impactOccurred(intensity: stage.isSpray ? 0.4 : CGFloat(0.35 + motion * 0.4))
        }
    }

    public func stopTool() {
        for l in Loop.allCases where l != .street { target[l] = 0 }
    }

    /// なめらかな音量変化
    public func tick(_ dt: Double) {
        for (loop, node) in loops {
            let goal = target[loop] ?? 0
            var v = volume[loop] ?? 0
            guard abs(goal - v) > 0.0005 || v != goal else { continue }
            let rate: Float = loop == .street ? 1.2 : (goal > v ? 22 : 14)
            v += (goal - v) * (1 - exp(-rate * Float(dt)))
            if abs(goal - v) < 0.002 { v = goal }
            volume[loop] = v
            node.volume = v
        }
    }

    // MARK: - 単発

    public func play(_ effect: Effect, volume: Float = 0.6, pan: Float = 0) {
        guard soundEnabled else { return }
        start()
        guard let engine, engine.isRunning, !voices.isEmpty, let b = buffers[effect.rawValue] else { return }
        let node = voices[nextVoice]
        nextVoice = (nextVoice + 1) % voices.count
        node.stop()
        node.volume = volume
        node.pan = pan
        node.scheduleBuffer(b, at: nil)
        node.play()
    }

    public func playTapHaptic() {
        play(.tap, volume: 0.35)
        if hapticsEnabled { light.impactOccurred(intensity: 0.6) }
    }

    public func success() { if hapticsEnabled { notice.notificationOccurred(.success) } }
    public func thud() { if hapticsEnabled { medium.impactOccurred() } }
}
