import AudioToolbox
import CoreMedia
import Observation
import ScreenCaptureKit
import os

struct AudioBands: Sendable {
    var bass = 0.0
    var mids = 0.0
    var treble = 0.0

    var strongest: Double { max(bass, mids, treble) }

    mutating func smooth(toward levels: AudioBands) {
        func envelope(_ current: Double, _ next: Double) -> Double {
            current + (next - current) * (next > current ? 0.64 : 0.24)
        }
        bass = envelope(bass, levels.bass)
        mids = envelope(mids, levels.mids)
        treble = envelope(treble, levels.treble)
    }
}

// The capture callback runs on one serial queue. Only the three meter values cross to the view.
private final class WaveSampleOutput: NSObject, SCStreamOutput {
    private let latest = OSAllocatedUnfairLock(initialState: (levels: AudioBands(), time: 0.0))
    private var analysis = AudioBandAnalysis()

    var levels: AudioBands {
        latest.withLock { measurement in
            ProcessInfo.processInfo.systemUptime - measurement.time < 0.3 ? measurement.levels : AudioBands()
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sample.isValid,
              let description = sample.formatDescription,
              let format = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32 else { return }

        let bands = try? sample.withAudioBufferList { buffers, _ -> AudioBands in
            guard let channel = buffers.first, let data = channel.mData else { return AudioBands() }
            let count = Int(channel.mDataByteSize) / MemoryLayout<Float>.stride
            let channels = max(1, Int(channel.mNumberChannels))
            let values = UnsafeBufferPointer(start: data.assumingMemoryBound(to: Float.self), count: count)
            return analysis.measure(values, stride: channels, sampleRate: format.mSampleRate)
        }

        guard let bands else { return }
        let now = ProcessInfo.processInfo.systemUptime
        latest.withLock {
            $0.levels.smooth(toward: bands)
            $0.time = now
        }
    }
}

struct AudioBandAnalysis {
    private var low = 0.0
    private var high = 0.0

    mutating func measure(_ values: UnsafeBufferPointer<Float>, stride channelCount: Int, sampleRate: Double) -> AudioBands {
        guard sampleRate > 0, channelCount > 0, !values.isEmpty else { return AudioBands() }
        let lowMix = 1 - exp(-2 * .pi * 180 / sampleRate)
        let highMix = 1 - exp(-2 * .pi * 2_000 / sampleRate)
        var bassPower = 0.0
        var midPower = 0.0
        var treblePower = 0.0
        var count = 0.0
        for offset in Swift.stride(from: 0, to: values.count, by: channelCount) {
            let sample = Double(values[offset])
            guard sample.isFinite else { continue }
            low += lowMix * (sample - low)
            high += highMix * (sample - high)
            let mid = high - low
            let treble = sample - high
            bassPower += low * low
            midPower += mid * mid
            treblePower += treble * treble
            count += 1
        }
        guard count > 0 else { return AudioBands() }
        func level(_ power: Double, gain: Double) -> Double {
            min(1, max(0, (sqrt(power / count) - 0.001) * gain))
        }
        return AudioBands(bass: level(bassPower, gain: 5),
                          mids: level(midPower, gain: 6),
                          treble: level(treblePower, gain: 10))
    }
}

@MainActor
@Observable
final class AudioWaveMeter: NSObject, SCStreamDelegate {
    enum State: Equatable {
        case idle, connecting, listening, unavailable
    }

    private(set) var state = State.idle
    @ObservationIgnored private var stream: SCStream?
    @ObservationIgnored private var output: WaveSampleOutput?
    @ObservationIgnored private var generation = UUID()
    private let audioQueue = DispatchQueue(label: "UYTMusic.Visualizer.Audio", qos: .userInteractive)

    var levels: AudioBands { output?.levels ?? AudioBands() }

    func update(active: Bool) async {
        let ticket = UUID()
        generation = ticket
        let previous = stream
        stream = nil
        output = nil
        state = active ? .connecting : .idle
        if let previous { try? await previous.stopCapture() }
        guard active, ticket == generation, !Task.isCancelled else { return }

        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            guard ticket == generation, !Task.isCancelled else { return }
            guard let app = content.applications.first(where: {
                $0.processID == ProcessInfo.processInfo.processIdentifier
            }), let display = content.displays.first else {
                state = .unavailable
                return
            }

            let filter = SCContentFilter(display: display, including: [app], exceptingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.capturesAudio = true
            configuration.excludesCurrentProcessAudio = false
            configuration.sampleRate = 48_000
            configuration.channelCount = 1
            if #available(macOS 15, *) { configuration.captureMicrophone = false }
            let newStream = SCStream(filter: filter, configuration: configuration, delegate: self)
            let newOutput = WaveSampleOutput()
            try newStream.addStreamOutput(newOutput, type: .audio, sampleHandlerQueue: audioQueue)
            try await newStream.startCapture()

            guard ticket == generation, !Task.isCancelled else {
                try? await newStream.stopCapture()
                return
            }
            stream = newStream
            output = newOutput
            state = .listening
        } catch {
            if ticket == generation && !Task.isCancelled { state = .unavailable }
        }
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard self.stream === stream else { return }
            self.stream = nil
            output = nil
            state = .unavailable
        }
    }
}
