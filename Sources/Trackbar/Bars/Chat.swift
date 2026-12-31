import AppKit

// none of these can be asked what they're up to, so it's all their own shortcuts. what's on comes from their menus and buttons
extension AppBar {
    static let whatsapp = AppBar(name: "WhatsApp", apps: ["net.whatsapp.WhatsApp"], controls: [
        .button("New Chat", NSImage.touchBarComposeTemplateName, width: 54) { Do.key("n", .maskCommand) },
        .button("Search", NSImage.touchBarSearchTemplateName, width: 54) { Do.key("f", .maskCommand) },
        .button("Previous Chat", "chevron.up", width: 46) { Do.key("[", [.maskCommand, .maskShift]) },
        .button("Next Chat", "chevron.down", width: 46) { Do.key("]", [.maskCommand, .maskShift]) }.join,
        .button("Read or Unread", "message.badge", width: 50) { Do.key("u", [.maskCommand, .maskShift]) }.lit("message.badge.filled.fill") { Ticks.says("as read", "net.whatsapp.WhatsApp", "u", [.maskCommand, .maskShift]) },
        .button("Archive", "archivebox", width: 50) { Do.key("e", [.maskCommand, .maskShift]) }.lit("archivebox.fill") { Ticks.says("Unarchive", "net.whatsapp.WhatsApp", "e", [.maskCommand, .maskShift]) }.join,
    ] + zip(["Laughing", "Heart", "Thumbs Up", "Thank You", "Fire"], ["😂", "❤️", "👍", "🙏", "🔥"]).map { n, e in emoji(n, e, width: 50).with { $0.joined = n != "Laughing" } }, extras: [
        .button("Pin", "pin") { Do.key("p", [.maskCommand, .maskShift]) }.lit("pin.fill") { Ticks.says("Unpin", "net.whatsapp.WhatsApp", "p", [.maskCommand, .maskShift]) },
        .button("Mute Chat", "bell") { Do.key("m", [.maskCommand, .maskShift]) }.lit("bell.slash.fill") { Ticks.says("Unmute", "net.whatsapp.WhatsApp", "m", [.maskCommand, .maskShift]) },
        .button("Emoji Panel", "face.smiling.inverse") { Do.key("e", .maskCommand) },
        .word("GIFs", "GIF") { Do.key("g", .maskCommand) },
        .button("Stickers", "seal") { Do.key("s", .maskCommand) },
        .button("Search in Chat", "text.magnifyingglass") { Do.key("f", [.maskCommand, .maskAlternate]) },
        .button("New Group", "person.2") { Do.key("n", [.maskCommand, .maskShift]) },
    ])
    static func emoji(_ name: String, _ e: String, width: Double = 54) -> Control { .word(name, e, width: width) { Do.type(e) } }

    // these do the same thing in chat and in code. the ones that don't are extras
    static let claude = AppBar(name: "Claude", apps: ["com.anthropic.claudefordesktop"], controls: [
        .button("Back", NSImage.touchBarGoBackTemplateName, width: 44) { Do.key("[", .maskCommand) },
        .button("Forward", NSImage.touchBarGoForwardTemplateName, width: 44) { Do.key("]", .maskCommand) }.join,
        .button("Sidebar", "sidebar.left") { Do.key("b", .maskCommand) }.lit { Ticks.says("Hide", "com.anthropic.claudefordesktop", "b") },
        .button("New", NSImage.touchBarComposeTemplateName, width: 76) { Do.key("n", .maskCommand) },
        .button("Search", NSImage.touchBarSearchTemplateName) { Do.key("k", .maskCommand) },
        .button("Previous Chat", "chevron.up", width: 50) { Do.key("[", [.maskCommand, .maskShift]) },
        .button("Next Chat", "chevron.down", width: 50) { Do.key("]", [.maskCommand, .maskShift]) }.join,
        .button("Attach", "paperclip") { Do.key("u", .maskCommand) },
        .button("Dictate", "mic") { Do.key("d", .maskCommand) }.join,
    ], extras: [
        .word("Chat Tab", "Chat") { Do.key(123, [.maskCommand, .maskAlternate]) },
        .word("Code Tab", "Code") { Do.key(124, [.maskCommand, .maskAlternate]) }.join,
        .button("Changes", "plus.forwardslash.minus") { Do.key("d", [.maskCommand, .maskShift]) }.lit { Ticks.says("Hide", "com.anthropic.claudefordesktop", "d", [.maskCommand, .maskShift]) },
        .button("Terminal", "apple.terminal") { Do.key("j", .maskCommand) }.lit { Ticks.says("Hide", "com.anthropic.claudefordesktop", "j") },
        .button("Browser", "globe") { Do.key("b", [.maskCommand, .maskShift]) }.lit { Ticks.says("Hide", "com.anthropic.claudefordesktop", "b", [.maskCommand, .maskShift]) },
        .button("Files", "folder") { Do.key("f", [.maskCommand, .maskShift]) }.lit { Ticks.says("Hide", "com.anthropic.claudefordesktop", "f", [.maskCommand, .maskShift]) },
        .button("Side Chat", "bubble.left.and.bubble.right") { Do.key(";", .maskCommand) }.lit { Ticks.says("Hide", "com.anthropic.claudefordesktop", ";") },
        .button("Stop", "stop.fill") { Do.key(53) },
        .button("Find", "text.magnifyingglass") { Do.key("f", .maskCommand) },
        .button("Settings", "gearshape") { Do.key(",", .maskCommand) },
    ])

    // the call keys only show up while you're on one (AppBar.onCall). they press its shortcuts, and light up by what its own buttons say. ⌘1 and ⌘2 go by the order of your own app bar
    static let teams = AppBar(name: "Teams", apps: ["com.microsoft.teams2"], controls: [
        .button("New Chat", NSImage.touchBarComposeTemplateName, width: 56) { Do.key("n", .maskCommand) },
        .button("Search", NSImage.touchBarSearchTemplateName, width: 56) { Do.key("e", .maskCommand) },
        .button("Activity", "bell", width: 52) { Do.key("1", .maskCommand) }.lit("bell.fill") { Buttons.open("com.microsoft.teams2", "Activity") }.choice,
        .button("Chat", "bubble.left.and.bubble.right", width: 52) { Do.key("2", .maskCommand) }.lit("bubble.left.and.bubble.right.fill") { Buttons.open("com.microsoft.teams2", "Chat") }.choice.join,
        .button("Calendar", "calendar", width: 52) { Do.link("msteams://teams.microsoft.com/l/calendar/surface") }.lit { Buttons.open("com.microsoft.teams2", "Calendar") }.choice.join   // it's ⌘2, ⌘3 or ⌘4 depending who you ask,
    ], extras: [
        .button("Mute Mic", "mic", width: 52) { Do.key("m", [.maskCommand, .maskShift]) }.lit("mic.slash.fill") { Buttons.says("com.microsoft.teams2", on: ["Unmute mic", "Unmute"], off: ["Mute mic", "Mute"]) },
        .button("Camera", "video", width: 52) { Do.key("o", [.maskCommand, .maskShift]) }.lit("video.fill") { Buttons.says("com.microsoft.teams2", on: ["Turn camera off", "Turn off camera"], off: ["Turn camera on", "Turn on camera"]) }.join,
        .button("Raise Hand", "hand.raised", width: 52) { Do.key("k", [.maskCommand, .maskShift]) }.lit("hand.raised.fill") { Buttons.says("com.microsoft.teams2", on: ["Lower your hand", "Lower hand"], off: ["Raise your hand", "Raise hand", "Raise"]) }.join,
        .button("Share Screen", "rectangle.inset.filled.and.person.filled", width: 52) { Do.key("e", [.maskCommand, .maskShift]) }.lit { Buttons.says("com.microsoft.teams2", on: ["Stop sharing", "Stop presenting"], off: ["Share"]) }.join.with { $0.deep = Share.keys; $0.ready = Share.open },
        // the shortcut hangs up without asking. so it takes two
        .button("Leave", "phone.down.fill", width: 80, isOn: { now() < leaving }) {
            if now() < leaving { leaving = 0; Do.key("h", [.maskCommand, .maskShift]) } else { leaving = now() + 4 }
        }.with { $0.fill = 0xD93A2F; $0.onName = "Leave?" },
        .button("New Meeting", "calendar.badge.plus") { Do.key("n", [.maskCommand, .maskControl]) },
        .button("Answer", "phone.fill") { Do.key("a", [.maskCommand, .maskShift]) }.with { $0.fill = 0x2FA84F },
        .button("Answer Video", "video.fill") { Do.key("v", [.maskCommand, .maskShift]) }.with { $0.fill = 0x2FA84F },
        .button("Decline", "phone.down") { Do.key("d", [.maskCommand, .maskShift]) },
        .button("Let In", "person.badge.plus") { Do.key("y", [.maskCommand, .maskShift]) },
        .button("Next Window", "macwindow.on.rectangle") { Do.key("`", .maskCommand) },
        .button("Go To", "arrow.turn.down.right") { Do.key("g", .maskCommand) },
        .button("Find in Chat", "text.magnifyingglass") { Do.key("f", .maskCommand) },
        .button("Unread Only", "line.3.horizontal.decrease") { Do.key("u", [.maskCommand, .maskAlternate]) },
        .button("Write", "text.cursor") { Do.key("r", .maskCommand) },
        .button("Reply", "arrowshape.turn.up.left") { Do.key("r", [.maskCommand, .maskShift]) },
        .button("Attach", "paperclip") { Do.key("o", [.maskCommand, .maskAlternate]) },
        .button("Formatting", "textformat") { Do.key("x", [.maskCommand, .maskShift]) },
        .button("Latest", "arrow.down.to.line") { Do.key("j", .maskCommand) },
        .button("Back", NSImage.touchBarGoBackTemplateName, width: 44) { Do.key("[", .maskCommand) },
        .button("Forward", NSImage.touchBarGoForwardTemplateName, width: 44) { Do.key("]", .maskCommand) }.join,
        .button("Settings", "gearshape") { Do.key(",", .maskCommand) },
    ])
    private static var leaving = 0.0

    // the new outlook, with its own shortcuts switched on (it can also borrow mail's or gmail's)
    static let outlook = AppBar(name: "Outlook", apps: ["com.microsoft.Outlook"], controls: [
        .button("New Message", NSImage.touchBarComposeTemplateName) { Do.key("n", [.maskCommand, .maskAlternate]) },
        .button("Reply", "arrowshape.turn.up.left") { Do.key("r", .maskCommand) },
        .button("Reply All", "arrowshape.turn.up.left.2") { Do.key("r", [.maskCommand, .maskShift]) }.join,
        .button("Forward", "arrowshape.turn.up.right") { Do.key("j", .maskCommand) }.join,
        .button("Archive", "archivebox") { Do.key("e", .maskControl) },
        .button("Flag", "flag") { Do.key("5", .maskControl) }.lit("flag.fill") { Buttons.says("com.microsoft.Outlook", on: ["Unflag", "Clear Flag", "Remove Flag", "Mark Complete"], off: ["Flag"]) }.join,
        .button("Unread", "envelope.badge") { Do.key("t", [.maskCommand, .maskShift]) }.lit("envelope.badge.fill") { Buttons.says("com.microsoft.Outlook", on: ["Mark Read", "Mark as Read"], off: ["Mark Unread", "Mark as Unread"]) }.join,
        .button("Mail", "tray") { Do.key("1", .maskCommand) }.lit("tray.fill") { Buttons.says("com.microsoft.Outlook", on: ["New Mail", "New Email"], off: ["New Event"]) }.choice,
        .button("Calendar", "calendar") { Do.key("2", .maskCommand) }.lit { Buttons.says("com.microsoft.Outlook", on: ["New Event"], off: ["New Mail", "New Email"]) }.choice.join,
    ], extras: [
        .button("Read", "envelope.open") { Do.key("t", .maskCommand) },
        .button("Move to Folder", "folder") { Do.key("m", [.maskCommand, .maskShift]) },
        .button("Search", NSImage.touchBarSearchTemplateName) { Do.key("f", [.maskCommand, .maskShift]) },
        .button("Sync", "arrow.triangle.2.circlepath") { Do.key("k", [.maskCommand, .maskControl]) },
        .button("People", "person.2") { Do.key("4", .maskCommand) },
        .word("Day", "Day", width: 58) { Do.key("1", [.maskCommand, .maskControl]) },
        .word("Week", "Week", width: 64) { Do.key("3", [.maskCommand, .maskControl]) }.join,
        .word("Month", "Month", width: 68) { Do.key("4", [.maskCommand, .maskControl]) }.join,
        .button("Earlier", "chevron.left") { Do.key(123, [.maskCommand, .maskAlternate]) },
        .button("Later", "chevron.right") { Do.key(124, [.maskCommand, .maskAlternate]) }.join,
        .button("Delete", "trash") { Do.key(51, .maskCommand) },
    ])
}
