import Foundation
import SwiftUI

@main
struct TweakModApp: App {
    var body: some Scene {
        WindowGroup {
            MarkerStatus()
        }
    }
}

struct MarkerStatus: View {
    private let loaded = NSClassFromString("TweakModMarker") != nil

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: loaded ? "checkmark.circle.fill" : "app.dashed")
                .font(.system(size: 52))
                .foregroundStyle(loaded ? Color.green : Color.secondary)
                .accessibilityHidden(true)
            Text("TweakMod").font(.largeTitle.bold())
            Text(loaded ? "Marker loaded" : "App running on its own")
                .font(.headline)
            Text(loaded
                 ? "The test package loaded in this app."
                 : "This is the expected result for a preview or a clean install.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}

#Preview {
    MarkerStatus()
}
