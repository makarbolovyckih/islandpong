// App target only.
import SwiftUI
import ActivityKit
import AVFoundation
import MediaPlayer

// Tweak these
let tick = 0.6              // seconds between ball moves
let speedX = 0.14           // bigger = faster ball
let speedY = 0.17
let paddleStep = 0.17       // movement per volume press
let paddleHalf = 0.18       // half the paddle height (match the widget: 0.36 total)

@main
struct PongApp: App {
    @StateObject private var game = Game()

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 24) {
                Text("Island Pong").font(.largeTitle.bold())
                Button("Start") { game.start() }.buttonStyle(.borderedProminent)
                Button("Stop") { game.stop() }
                Text("Press Start, go to the Home Screen, then long-press the island.\nVolume buttons move the paddle.")
                    .multilineTextAlignment(.center)
                    .padding()
            }
            // Nearly invisible, but must be on screen so we can reset the volume.
            .background(VolumeHost(view: game.volumeView).frame(width: 1, height: 1).opacity(0.01))
        }
    }
}

struct VolumeHost: UIViewRepresentable {
    let view: MPVolumeView
    func makeUIView(context: Context) -> MPVolumeView { view }
    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

@MainActor
final class Game: ObservableObject {
    let volumeView = MPVolumeView()

    private var state = PongAttributes.ContentState()
    private var vx = speedX
    private var vy = speedY
    private var activity: Activity<PongAttributes>?
    private var loop: Task<Void, Never>?
    private var observation: NSKeyValueObservation?
    private var lastVolume: Float = 0.5
    private var resetting = false
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()

    func start() {
        stop()
        do {
            try startSilentAudio()
            state = .init(best: UserDefaults.standard.integer(forKey: "best"))
            vx = speedX
            vy = speedY
            activity = try Activity.request(
                attributes: PongAttributes(),
                content: .init(state: state, staleDate: nil))
        } catch {
            print("Could not start: \(error)")
            return
        }

        lastVolume = AVAudioSession.sharedInstance().outputVolume
        observation = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { @Sendable [weak self] _, change in
            guard let volume = change.newValue else { return }
            Task { @MainActor in self?.volumeChanged(volume) }
        }
        resetVolume()

        loop = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(tick))
                if Task.isCancelled { break }
                step()
                await push()
            }
        }
    }

    func stop() {
        loop?.cancel()
        observation?.invalidate()
        player.stop()
        engine.stop()
        activity = nil
        Task {
            for old in Activity<PongAttributes>.activities where old.id != activity?.id {
                await old.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    // Looping silence keeps the app running in the background.
    private func startSilentAudio() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, options: .mixWithOthers)
        try session.setActive(true)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100)!
        buffer.frameLength = 44100   // new buffers are all zeros = silence

        if player.engine == nil { engine.attach(player) }
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.start()
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.play()
    }

    // Put the volume back to the middle so there is always room to press.
    private func resetVolume() {
        guard let slider = volumeView.subviews.compactMap({ $0 as? UISlider }).first else { return }
        resetting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { slider.value = 0.5 }
    }

    private func volumeChanged(_ volume: Float) {
        if resetting && abs(volume - 0.5) < 0.01 {
            resetting = false
            lastVolume = volume
            return
        }
        guard volume != lastVolume else { return }
        let direction: Double = volume > lastVolume ? -1 : 1   // volume up = paddle up
        lastVolume = volume
        state.paddleY = min(max(state.paddleY + direction * paddleStep, paddleHalf), 1 - paddleHalf)
        resetVolume()
        Task { await push() }
    }

    private func step() {
        state.ballX += vx
        state.ballY += vy

        if state.ballY <= 0 { state.ballY = 0; vy = abs(vy) }
        if state.ballY >= 1 { state.ballY = 1; vy = -abs(vy) }
        if state.ballX <= 0 { state.ballX = 0; vx = abs(vx) }

        if state.ballX >= 1 {
            if abs(state.ballY - state.paddleY) <= paddleHalf + 0.05 {
                state.ballX = 1
                vx = -abs(vx)
                state.score += 1
                state.best = max(state.best, state.score)
                UserDefaults.standard.set(state.best, forKey: "best")
            } else {
                state.score = 0
                state.ballX = 0.1
                state.ballY = Double.random(in: 0.2...0.8)
            }
        }
    }

    private func push() async {
        await activity?.update(.init(state: state, staleDate: nil))
    }
}
