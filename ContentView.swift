import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

final class BassPlayer: ObservableObject {
@Published var bass: Double = 6 {
didSet {
eq?.bands.first?.gain = Float(bass)
}
}

@Published var playing = false
@Published var name = "Выбери аудиофайл"

private var engine: AVAudioEngine?
private var node: AVAudioPlayerNode?
private var eq: AVAudioUnitEQ?
private var audioFile: AVAudioFile?

func load(_ url: URL) {
    do {
        let file = try AVAudioFile(forReading: url)
        stop()

        let e = AVAudioEngine()
        let n = AVAudioPlayerNode()
        let q = AVAudioUnitEQ(numberOfBands: 1)

        let band = q.bands[0]
        band.filterType = .lowShelf
        band.frequency = 150
        band.gain = Float(bass)
        band.bypass = false

        e.attach(n)
        e.attach(q)
        e.connect(n, to: q, format: file.processingFormat)
        e.connect(q, to: e.mainMixerNode, format: file.processingFormat)

        try e.start()

        n.scheduleFile(file, at: nil) { [weak self] in
            DispatchQueue.main.async {
                self?.playing = false
            }
        }

        engine = e
        node = n
        eq = q
        audioFile = file
        name = url.lastPathComponent

        n.play()
        playing = true

    } catch {
        name = "Не удалось открыть файл"
    }
}

func toggle() {
    guard let node else { return }

    if playing {
        node.pause()
    } else {
        node.play()
    }

    playing.toggle()
}

func stop() {
    node?.stop()
    engine?.stop()
    node = nil
    engine = nil
    eq = nil
    playing = false
}
}

struct ContentView: View {
@State private var speed = 90.0
@State private var picker = false
@State private var importError: String?
@StateObject private var audio = BassPlayer()

var body: some View {
    ZStack {
        LinearGradient(
            colors: [
                Color(red: 0.04, green: 0.09, blue: 0.17),
                .black
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()

        ScrollView {
            VStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("VECTOR NIGHT RIDE")
                        .font(.caption2)
                        .tracking(3)
                        .foregroundStyle(.cyan)

                    Text("VAZ 21099")
                        .font(.system(size: 36, weight: .black, design: .rounded))

                    Text("BASS DRIVE")
                        .font(.headline)
                        .tracking(4)
                        .foregroundStyle(.pink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                CarScene(speed: speed)
                    .frame(height: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 22))

                panel("🚗 СКОРОСТЬ", "\(Int(speed)) км/ч") {
                    Slider(value: $speed, in: 0...220, step: 1)
                        .tint(.cyan)
                }

                panel(
                    "🔊 БАСЫ",
                    "\(audio.bass > 0 ? "+" : "")\(Int(audio.bass)) дБ"
                ) {
                    Slider(value: $audio.bass, in: -12...18, step: 1)
                        .tint(.pink)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("🎵 МУЗЫКА")
                        .font(.headline)

                    Text(audio.name)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)

                    HStack {
                        Button {
                            picker = true
                        } label: {
                            Label(
                                "Выбрать песню",
                                systemImage: "music.note"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .
buttonStyle(NeonButton(color: .cyan))

                        Button {
                            audio.toggle()
                        } label: {
                            Image(
                                systemName: audio.playing
                                    ? "pause.fill"
                                    : "play.fill"
                            )
                            .frame(width: 54, height: 44)
                        }
                        .buttonStyle(NeonButton(color: .pink))
                        .disabled(audio.name == "Выбери аудиофайл")
                    }
                }
                .padding(18)
                .background(
                    .white.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 18)
                )

                Text("Выбери аудиофайл, который хранится на устройстве.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(20)
        }
    }
    .fileImporter(
        isPresented: $picker,
        allowedContentTypes: [.audio],
        allowsMultipleSelection: false
    ) { result in
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            importAudioFile(from: url)

        case .failure(let error):
            importError = error.localizedDescription
        }
    }
    .alert(
        "Не удалось выбрать песню",
        isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )
    ) {
        Button("OK", role: .cancel) {
            importError = nil
        }
    } message: {
        Text(importError ?? "Попробуй выбрать другой аудиофайл.")
    }
}

private func importAudioFile(from sourceURL: URL) {
    let hasAccess = sourceURL.startAccessingSecurityScopedResource()

    defer {
        if hasAccess {
            sourceURL.stopAccessingSecurityScopedResource()
        }
    }

    do {
        let documents = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        let destinationURL = documents.appendingPathComponent(
            UUID().uuidString + "-" + sourceURL.lastPathComponent
        )

        try FileManager.default.copyItem(
            at: sourceURL,
            to: destinationURL
        )

        audio.load(destinationURL)

    } catch {
        importError = error.localizedDescription
    }
}

private func panel<Content: View>(
    _ title: String,
    _ value: String,
    @ViewBuilder content: () -> Content
) -> some View {
    VStack(alignment: .leading, spacing: 10) {
        HStack {
            Text(title)
                .font(.headline)

            Spacer()

            Text(value)
                .font(.title3.bold())
                .foregroundStyle(.cyan)
        }

        content()
    }
    .padding(18)
    .background(
        .white.opacity(0.07),
        in: RoundedRectangle(cornerRadius: 18)
    )
}
}

struct CarScene: View {
let speed: Double
@State private var move = false

var body: some View {
    GeometryReader { geo in
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.17, blue: 0.3),
                    Color(red: 0.02, green: 0.04, blue: 0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(.cyan.opacity(0.15))
                .frame(width: 80)
                .blur(radius: 18)
                .offset(x: 120, y: -65)

            VStack {
                Spacer()

                Rectangle()
                    .fill(Color(red: 0.12, green: 0.16, blue: 0.23))
                    .frame(height: 75)
            }

            HStack(spacing: 45) {
                ForEach(0..<6, id: \.self) { _ in
                    Capsule()
                        .fill(.white.opacity(0.7))
                        .frame(width: 45, height: 3)
                }
}
            .offset(y: 80)

            ZStack {
                Ellipse()
                    .fill(.black.opacity(0.6))
                    .frame(width: 300, height: 16)
                    .offset(y: 53)

                RoundedRectangle(cornerRadius: 24)
                    .fill(
                        LinearGradient(
                            colors: [
                                .pink,
                                Color(red: 0.72, green: 0.03, blue: 0.14),
                                .red.opacity(0.5)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 300, height: 65)
                    .offset(y: 18)

                Path { p in
                    p.move(to: CGPoint(x: 95, y: 70))
                    p.addLine(to: CGPoint(x: 130, y: 28))
                    p.addQuadCurve(
                        to: CGPoint(x: 210, y: 28),
                        control: CGPoint(x: 170, y: 12)
                    )
                    p.addLine(to: CGPoint(x: 245, y: 70))
                    p.closeSubpath()
                }
                .fill(Color.cyan.opacity(0.55))
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: 95, y: 70))
                        p.addLine(to: CGPoint(x: 130, y: 28))
                        p.addQuadCurve(
                            to: CGPoint(x: 210, y: 28),
                            control: CGPoint(x: 170, y: 12)
                        )
                        p.addLine(to: CGPoint(x: 245, y: 70))
                        p.closeSubpath()
                    }
                    .stroke(.white.opacity(0.6), lineWidth: 2)
                )

                HStack {
                    wheel
                    Spacer()
                    wheel
                }
                .padding(.horizontal, 55)
                .offset(y: 48)

                HStack {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(.white)
                        .frame(width: 18, height: 9)

                    Spacer()

                    RoundedRectangle(cornerRadius: 3)
                        .fill(.red)
                        .frame(width: 16, height: 9)
                }
                .padding(.horizontal, 8)
                .offset(y: 18)
            }
            .frame(
                width: min(geo.size.width * 0.9, 350),
                height: 130
            )
            .offset(x: move ? 22 : -22, y: 28)
            .animation(
                .easeInOut(duration: max(0.35, 3.0 - speed / 90))
                    .repeatForever(autoreverses: true),
                value: move
            )
        }
        .onAppear {
            move = speed > 0
        }
        .onChange(of: speed) { v in
            move = false

            if v > 0 {
                move = true
            }
        }
    }
}

private var wheel: some View {
    Circle()
        .fill(.black)
        .frame(width: 55, height: 55)
        .overlay(
            Circle().stroke(.gray, lineWidth: 5)
        )
        .overlay(
            Circle()
                .fill(.gray)
                .frame(width: 25)
        )
}
}

struct NeonButton: ButtonStyle {
let color: Color

func makeBody(configuration: Configuration) -> some View {
    configuration.label
        .font(.subheadline.bold())
        .foregroundStyle(.black)
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(
            color.opacity(configuration.isPressed ? 0.65 : 1),
            in: RoundedRectangle(cornerRadius: 12)
        )
}
}
