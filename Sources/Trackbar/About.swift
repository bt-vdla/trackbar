import SwiftUI

// which one you've got, and who made it
struct AboutPage: View {
    // newest first. add a line when you change VERSION
    static let versions: [(number: String, date: String, by: String, new: [String])] = [
        ("1.2.0", "31 December 2026", "Bharat Vedula", [
            "Next: one key that knows what you'll want, in that app's color", "A separate bar for when you're on a call, so Teams' call keys stay out of the way", "Press deeper on Share Screen in Teams to see screen, window and sound. Picking one doesn't work yet", "Rewind: slide back and forward through undo", "Press lightly to look, all the way to keep it", "Ease off a slider and you're back on the bar, without lifting",
            "You can feel what's on, the middle and the ends, muting, and what can't be undone"]),
        ("1.1.0", "31 December 2026", "Bharat Vedula", [
            "Touch Bar and Glass looks", "Bars for WhatsApp, Claude, Outlook, Teams, Word, PowerPoint and Excel", "Edit every bar, with your own shortcuts and emoji",
            "Mute your mic on any call", "All permissions on one page", "Icons that follow volume, brightness and what's on, in Teams, Outlook and Photos too", "Press a bit harder to open volume and brightness"]),
        ("1.0.0", "28 December 2026", "Nithin Aruswamy", ["The original Trackbar"]),
    ]
    private func info(_ k: String) -> String? { Bundle.main.infoDictionary?[k] as? String }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 18) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Trackbar").font(.system(size: 26, weight: .bold))
                        Text("Version \(info("CFBundleShortVersionString") ?? AboutPage.versions[0].number)" + (info("TrackbarBuild").map { " (\($0))" } ?? "")).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
                VStack(alignment: .leading, spacing: 16) {
                    person("This version by", "Bharat Vedula", ("diisruption.com", "https://www.diisruption.com/"), ("github.com/bt-vdla", "https://github.com/bt-vdla"))
                    Divider()
                    person("Original by", "Nithin Aruswamy", ("nithinaruswamy.com", "https://nithinaruswamy.com"), ("github.com/nithinaru", "https://github.com/nithinaru"))
                }
                VStack(alignment: .leading, spacing: 18) {
                    Text("Versions").font(.headline)
                    ForEach(AboutPage.versions, id: \.number) { v in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack { Text(v.number).fontWeight(.semibold); Text("\(v.date), \(v.by)").foregroundStyle(.secondary) }
                            ForEach(v.new, id: \.self) { Text("• " + $0) }
                        }
                    }
                }
                Text("MIT License. © 2026 Nithin Aruswamy").font(.callout).foregroundStyle(.secondary)
            }
            .frame(width: 520, alignment: .leading)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
        }
    }

    private func person(_ what: String, _ name: String, _ links: (String, String)...) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) { Text(what).font(.callout).foregroundStyle(.secondary); Text(name).font(.title3.weight(.semibold)) }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) { ForEach(links, id: \.1) { Link($0.0, destination: URL(string: $0.1)!) } }
        }
    }
}
