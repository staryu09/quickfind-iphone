import SwiftUI

struct RootView: View {
    @Environment(ScaleLink.self) private var link

    var body: some View {
        TabView {
            Group {
                if link.scaleID == nil { FindView() } else { HomeView() }
            }
            .tabItem { Label("Weight", systemImage: "scalemass") }

            DiaryView()
                .tabItem { Label("Diary", systemImage: "calendar") }
        }
    }
}

/// First run: find the scale.
struct FindView: View {
    @Environment(ScaleLink.self) private var link

    private var searching: Bool { link.phase == .searching }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Text(searching ? "Step on the scale" : "Your weight, saved each time you step on")
                .font(.largeTitle.bold())
            Text(message)
                .font(.title3)
                .foregroundStyle(.secondary)

            if !link.candidates.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("If the scale is not found by itself, pick it here:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    ForEach(link.candidates) { candidate in
                        Button(candidate.name) { link.choose(candidate) }
                            .frame(minHeight: 44)
                    }
                }
            }
            Spacer()

            if link.phase == .notAllowed {
                Link(destination: URL(string: UIApplication.openSettingsURLString)!) { wide("Open Settings").foregroundStyle(Theme.onAccent) }
                    .buttonStyle(.borderedProminent)
            } else if searching {
                Button { link.stopSearch() } label: { wide("Stop searching") }
                    .buttonStyle(.bordered)
            } else {
                Button { link.search() } label: { wide("Find my scale").foregroundStyle(Theme.onAccent) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        .padding(24)
    }

    private var message: String {
        switch link.phase {
        case .notAllowed: "Step On needs Bluetooth to hear the scale. Turn it on for this app in Settings."
        case .bluetoothOff: "Bluetooth is off. Turn it on in Settings, then try again."
        case .searching: "Stay on until it is found. Close the Renpho app first, because the scale talks to one app at a time."
        default: "Find the scale once. After that you can leave the phone in your pocket."
        }
    }

    private func wide(_ title: String) -> some View {
        Text(title).font(.headline).frame(maxWidth: .infinity)
    }
}
