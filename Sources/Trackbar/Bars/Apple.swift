import AppKit

// the apps that come with your mac. everything here is that app's own shortcut
extension AppBar {
    static let finder = AppBar(name: "Finder", apps: ["com.apple.finder"], controls: [
        .button("Back", NSImage.touchBarGoBackTemplateName, width: 44) { Do.key("[", .maskCommand) },
        .button("Forward", NSImage.touchBarGoForwardTemplateName, width: 44) { Do.key("]", .maskCommand) }.join,
        view("Icons", NSImage.touchBarIconViewTemplateName, "icon view", "1"),
        view("List", NSImage.touchBarListViewTemplateName, "list view", "2").join,
        view("Columns", "rectangle.split.3x1", "column view", "3").join,
        view("Gallery", "squares.below.rectangle", "flow view", "4").join,
        .button("Quick Look", NSImage.touchBarQuickLookTemplateName) { Do.key("y", .maskCommand) }.peeks(.again),
        .button("Get Info", NSImage.touchBarGetInfoTemplateName) { Do.key("i", .maskCommand) },
        .button("New Folder", NSImage.touchBarNewFolderTemplateName) { Do.key("n", [.maskCommand, .maskShift]) },
    ])
    private static func view(_ name: String, _ icon: String, _ script: String, _ key: Character) -> Control {
        .button(name, icon, width: 52, isOn: {
            Do.script("com.apple.finder", "tell application id \"com.apple.finder\" to return (current view of front Finder window) is \(script)", keep: true).0?.booleanValue ?? false
        }) { Do.key(key, .maskCommand) }.choice
    }

    static let mail = AppBar(name: "Mail", apps: ["com.apple.mail"], controls: [
        .button("New Message", NSImage.touchBarComposeTemplateName) { Do.key("n", .maskCommand) },
        .button("Reply", "arrowshape.turn.up.left") { Do.key("r", .maskCommand) },
        .button("Reply All", "arrowshape.turn.up.left.2") { Do.key("r", [.maskCommand, .maskShift]) }.join,
        .button("Forward", "arrowshape.turn.up.right") { Do.key("f", [.maskCommand, .maskShift]) }.join,
        .button("Archive", "archivebox") { Do.key("a", [.maskCommand, .maskControl]) },
        .button("Flag", "flag") { Do.key("l", [.maskCommand, .maskShift]) }.join,
        .button("Read or Unread", "envelope.badge") { Do.key("u", [.maskCommand, .maskShift]) }.join,
    ])

    // tap one and it's in your message
    static let messages = AppBar(name: "Messages", apps: ["com.apple.MobileSMS"], controls: [
        .button("New Message", NSImage.touchBarComposeTemplateName) { Do.key("n", .maskCommand) },
    ] + zip(["Laughing", "Heart", "Thumbs Up", "Crying", "Smiling", "Thank You", "Fire", "Party", "Eyes"], ["😂", "❤️", "👍", "😭", "😊", "🙏", "🔥", "🎉", "👀"]).map { name, e in
        emoji(name, e)
    })

    static let notes = AppBar(name: "Notes", apps: ["com.apple.Notes"], controls: [
        .button("New Note", NSImage.touchBarComposeTemplateName) { Do.key("n", .maskCommand) },
        .button("Checklist", "checklist") { Do.key("l", [.maskCommand, .maskShift]) }.lit { Ticks.on("com.apple.Notes", "l", [.maskCommand, .maskShift]) },
        .word("Title", "Title", width: 64) { Do.key("t", [.maskCommand, .maskShift]) }.lit { Ticks.on("com.apple.Notes", "t", [.maskCommand, .maskShift]) }.choice,
        .word("Heading", "Heading", width: 84) { Do.key("h", [.maskCommand, .maskShift]) }.lit { Ticks.on("com.apple.Notes", "h", [.maskCommand, .maskShift]) }.choice.join,
        .word("Body", "Body", width: 64) { Do.key("b", [.maskCommand, .maskShift]) }.lit { Ticks.on("com.apple.Notes", "b", [.maskCommand, .maskShift]) }.choice.join,
        .button("Bold", NSImage.touchBarTextBoldTemplateName, width: 50) { Do.key("b", .maskCommand) }.lit { Ticks.on("com.apple.Notes", "b") }.peeks(.undoText),
        .button("Italic", NSImage.touchBarTextItalicTemplateName, width: 50) { Do.key("i", .maskCommand) }.lit { Ticks.on("com.apple.Notes", "i") }.join.peeks(.undoText),
        .button("Underline", NSImage.touchBarTextUnderlineTemplateName, width: 50) { Do.key("u", .maskCommand) }.lit { Ticks.on("com.apple.Notes", "u") }.join.peeks(.undoText),
    ])

    static let calendar = AppBar(name: "Calendar", apps: ["com.apple.iCal"], controls: [
        .word("Today", "Today") { Do.key("t", .maskCommand) },
        .word("Day", "Day", width: 58) { Do.key("1", .maskCommand) }.lit { Ticks.on("com.apple.iCal", "1") }.choice,
        .word("Week", "Week", width: 64) { Do.key("2", .maskCommand) }.lit { Ticks.on("com.apple.iCal", "2") }.choice.join,
        .word("Month", "Month", width: 68) { Do.key("3", .maskCommand) }.lit { Ticks.on("com.apple.iCal", "3") }.choice.join,
        .word("Year", "Year", width: 58) { Do.key("4", .maskCommand) }.lit { Ticks.on("com.apple.iCal", "4") }.choice.join,
        .jog("Time", "calendar", every: 0.04, width: 220) { Do.key($0 > 0 ? 124 : 123, .maskCommand) },
        .button("New Event", NSImage.touchBarAddTemplateName, width: 52) { Do.key("n", .maskCommand) },
    ])

    static let photos = AppBar(name: "Photos", apps: ["com.apple.Photos"], controls: [
        .button("Favorite", "heart", width: 56) { Do.key(".") }.lit("heart.fill") { ["Unfavo", "Remove from Favo"].contains { Ticks.says($0, "com.apple.Photos", ".", []) } },
        .jog("Photos", "photo.on.rectangle", every: 0.03, width: 340) { Do.key($0 > 0 ? 124 : 123) },
        .button("Rotate", NSImage.touchBarRotateLeftTemplateName, width: 56) { Do.key("r", .maskCommand) },
        .button("Enhance", "wand.and.sparkles", width: 56) { Do.key("e", .maskCommand) },
        .word("Edit", "Edit", width: 64) { Do.key(36) },
    ])

    static let maps = AppBar(name: "Maps", apps: ["com.apple.Maps"], controls: [
        .button("My Location", "location", width: 50) { Do.key("l", .maskCommand) },
        .button("Search", NSImage.touchBarSearchTemplateName, width: 50) { Do.key("f", .maskCommand) },
        near("Food", "fork.knife", 0xF0912B, "restaurants"),
        near("Coffee", "cup.and.saucer.fill", 0xB9773F, "coffee"),
        near("Gas", "fuelpump.fill", 0x2F7DF0, "gas stations"),
        near("Groceries", "cart.fill", 0xC79A12, "groceries"),
        near("Hotels", "bed.double.fill", 0x8A5BD1, "hotels"),
        .jog("Zoom", "plus.magnifyingglass", width: 170) { Do.key($0 > 0 ? 69 : 78, .maskCommand) },
    ])
    private static func near(_ name: String, _ icon: String, _ color: UInt32, _ what: String) -> Control {
        .button(name, icon, width: 56) {
            var u = URLComponents(string: "https://maps.apple.com/search")!
            u.queryItems = [URLQueryItem(name: "query", value: what)]
            // straight to maps, or it'd open in your browser
            guard let link = u.url, let maps = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Maps") else { return }
            NSWorkspace.shared.open([link], withApplicationAt: maps, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
        }.with { $0.fill = color }
    }

    // number pad keys, so they land right whatever your keyboard's language
    static let calculator = AppBar(name: "Calculator", apps: ["com.apple.calculator"], controls: [
        .word("Clear", "C") { Do.key(53) },
        .word("Plus or Minus", "±") { Do.key("-", .maskAlternate) },
        .word("Percent", "%") { Do.key("%") }.join,
    ] + zip(["Divide", "Multiply", "Subtract", "Add", "Equals"], [("÷", 75), ("×", 67), ("−", 78), ("+", 69), ("=", 81)] as [(String, CGKeyCode)]).map { name, k in
        .word(name, k.0, fill: 0xFF9F0A) { Do.key(k.1) }.with { $0.joined = name != "Divide" }
    })
}
