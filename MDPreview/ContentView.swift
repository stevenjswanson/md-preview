import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 48))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text("MD Preview")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("Quick Look for Markdown Files")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Label("Installation", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                Text("Keep this app in your Applications folder. macOS registers the Quick Look extension automatically when the app is present.")
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("Usage", systemImage: "hand.tap")
                    .font(.headline)
                Text("Select any .md or .markdown file in Finder and press Space to preview it.")
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("Troubleshooting", systemImage: "wrench.and.screwdriver")
                    .font(.headline)
                Text("If previews don't appear, run the following command in Terminal to reset the Quick Look daemon:")
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("qlmanage -r && qlmanage -r cache")
                    .font(.system(.body, design: .monospaced))
                    .padding(8)
                    .background(Color(nsColor: .textBackgroundColor))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }

            Divider()

            HStack {
                Text("Supports CommonMark · GFM Tables · Task Lists · Front Matter · Math")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
            }
        }
        .padding(32)
        .frame(width: 480)
    }
}
