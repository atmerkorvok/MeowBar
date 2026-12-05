import AppKit
import AVFoundation

private struct BandPassFilter {
    private let b0: Double
    private let b1: Double
    private let b2: Double
    private let a1: Double
    private let a2: Double
    private var input1 = 0.0
    private var input2 = 0.0
    private var output1 = 0.0
    private var output2 = 0.0

    init(centerFrequency: Double, sampleRate: Double, quality: Double) {
        let omega = 2.0 * Double.pi * centerFrequency / sampleRate
        let alpha = sin(omega) / (2.0 * quality)
        let scale = 1.0 / (1.0 + alpha)
        b0 = alpha * scale
        b1 = 0.0
        b2 = -alpha * scale
        a1 = -2.0 * cos(omega) * scale
        a2 = (1.0 - alpha) * scale
    }

    mutating func process(_ input: Double) -> Double {
        let output = b0 * input + b1 * input1 + b2 * input2
            - a1 * output1 - a2 * output2
        input2 = input1
        input1 = input
        output2 = output1
        output1 = output
        return output
    }
}

private final class MeowBarApp: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let audioFormat = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var customPlayer: AVAudioPlayer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureAudio()
        configureStatusItem()
    }

    private func configureAudio() {
        audioEngine.attach(playerNode)
        audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: audioFormat)

        do {
            try audioEngine.start()
        } catch {
            NSLog("MeowBar could not start its audio engine: %@", error.localizedDescription)
        }
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else {
            NSLog("MeowBar could not create its menu bar button.")
            return
        }

        button.image = NSImage(
            systemSymbolName: "cat.fill",
            accessibilityDescription: "MeowBar"
        )
        button.image?.isTemplate = true
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func handleStatusItemClick(_ sender: Any?) {
        guard let event = NSApp.currentEvent else { return }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showMenu()
        } else if event.type == .leftMouseUp {
            playMeow()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        let meowItem = NSMenuItem(title: "Meow", action: #selector(playMeowFromMenu(_:)), keyEquivalent: "")
        meowItem.target = self
        menu.addItem(meowItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit MeowBar",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = NSApp
        quitItem.keyEquivalentModifierMask = .command
        menu.addItem(quitItem)

        guard let button = statusItem.button else { return }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
    }

    @objc private func playMeowFromMenu(_ sender: Any?) {
        playMeow()
    }

    private func playMeow() {
        if let customSound = customSoundURL() {
            do {
                let player = try AVAudioPlayer(contentsOf: customSound)
                customPlayer = player
                player.prepareToPlay()
                guard player.play() else {
                    NSLog("MeowBar could not play custom sound at %@.", customSound.path)
                    return
                }
            } catch {
                NSLog("MeowBar could not load custom sound at %@: %@", customSound.path, error.localizedDescription)
            }
            return
        }

        if !audioEngine.isRunning {
            do {
                try audioEngine.start()
            } catch {
                NSLog("MeowBar could not restart its audio engine: %@", error.localizedDescription)
                return
            }
        }

        guard let buffer = makeMeowBuffer() else {
            NSLog("MeowBar could not create a synthesized meow.")
            return
        }
        playerNode.stop()
        playerNode.scheduleBuffer(buffer)
        playerNode.play()
    }

    private func customSoundURL() -> URL? {
        guard let soundsDirectory = Bundle.main.resourceURL?.appendingPathComponent("Sounds", isDirectory: true) else {
            return nil
        }
        guard FileManager.default.fileExists(atPath: soundsDirectory.path) else { return nil }

        let files: [URL]
        do {
            files = try FileManager.default.contentsOfDirectory(
                at: soundsDirectory,
                includingPropertiesForKeys: nil
            )
        } catch {
            NSLog("MeowBar could not read custom sounds at %@: %@", soundsDirectory.path, error.localizedDescription)
            return nil
        }

        return files
            .filter { ["wav", "m4a"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .first
    }

    private func makeMeowBuffer() -> AVAudioPCMBuffer? {
        let sampleRate = audioFormat.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * 0.82)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: frameCount),
              let samples = buffer.floatChannelData?[0] else {
            return nil
        }

        buffer.frameLength = frameCount
        // Resonant bands shape the harmonic glide into a voice-like, meowing timbre.
        var lowFormant = BandPassFilter(centerFrequency: 850, sampleRate: sampleRate, quality: 4.0)
        var midFormant = BandPassFilter(centerFrequency: 1_550, sampleRate: sampleRate, quality: 4.5)
        var highFormant = BandPassFilter(centerFrequency: 2_650, sampleRate: sampleRate, quality: 5.0)

        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            let progress = time / 0.82
            let baseFrequency: Double

            if progress < 0.22 {
                baseFrequency = 460 + 340 * (progress / 0.22)
            } else if progress < 0.58 {
                baseFrequency = 800 - 230 * ((progress - 0.22) / 0.36)
            } else {
                baseFrequency = 570 - 220 * ((progress - 0.58) / 0.42)
            }

            let frequency = baseFrequency + 9 * sin(2 * Double.pi * 6.2 * time)
            var source = 0.0
            for harmonic in 1...18 {
                source += sin(2 * Double.pi * frequency * Double(harmonic) * time) / Double(harmonic)
            }

            let filtered = lowFormant.process(source) * 1.7
                + midFormant.process(source) * 1.4
                + highFormant.process(source) * 0.8
            let attack = min(1.0, time / 0.035)
            let release = min(1.0, (0.82 - time) / 0.18)
            let envelope = attack * max(0.0, release) * (0.72 + 0.28 * sin(Double.pi * progress))
            samples[frame] = Float(tanh(filtered * envelope * 0.75))
        }

        return buffer
    }
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
private let delegate = MeowBarApp()
application.delegate = delegate
application.run()
