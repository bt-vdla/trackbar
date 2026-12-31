import AppKit

// a bunch of keys want to know the same thing, so ask the app once and share it around. only for Do.q
final class Ask {
    let app: String, script: String
    private(set) var denied = false, sure = false   // sure = that was the app just now, not what we remember
    private var last: NSAppleEventDescriptor?, until = 0.0
    init(_ app: String, _ script: String) { self.app = app; self.script = "with timeout of 1 second\ntell application id \"\(app)\"\n\(script)\nend tell\nend timeout" }
    func callAsFunction() -> NSAppleEventDescriptor? {
        guard Do.running(app) else { last = nil; sure = false; return nil }   // or asking opens it
        guard now() > until else { return last }
        let (r, no) = Do.script(app, script, keep: true)
        denied = no; sure = r != nil
        // it's got a dialog up, or you're typing in a cell. what we had is close enough, and leave it alone for a bit so your keys still work
        until = now() + (r == nil && !no ? 5 : 0.15)
        if let r { last = r }
        return last
    }
    func again() { until = 0 }
    func at(_ i: Int) -> Int? { (self()?.atIndex(i)?.int32Value).map(Int.init) }
    func on(_ i: Int) -> Bool { self()?.atIndex(i)?.booleanValue ?? false }
    func text(_ i: Int) -> String { self()?.atIndex(i)?.stringValue ?? "" }
}

extension AppBar {
    // --- word ---
    static let word = AppBar(name: "Word", apps: ["com.microsoft.Word"], controls: [
        style("Normal", "Normal", 5, 78) { Do.key("n", [.maskCommand, .maskShift]) }.peeks(.undo),
        style("Heading 1", "H1", 6) { Do.key("1", [.maskCommand, .maskAlternate]) }.join.peeks(.undo),
        style("Heading 2", "H2", 7) { Do.key("2", [.maskCommand, .maskAlternate]) }.join.peeks(.undo),
        style("Heading 3", "H3", 8) { Do.key("3", [.maskCommand, .maskAlternate]) }.join.peeks(.undo),
        .button("Bold", NSImage.touchBarTextBoldTemplateName, width: 48, isOn: { text.on(1) }) { Do.key("b", .maskCommand) }.peeks(.undoText),
        .button("Italic", NSImage.touchBarTextItalicTemplateName, width: 48, isOn: { text.on(2) }) { Do.key("i", .maskCommand) }.join.peeks(.undoText),
        .button("Underline", NSImage.touchBarTextUnderlineTemplateName, width: 48, isOn: { text.on(3) }) { Do.key("u", .maskCommand) }.join.peeks(.undoText),
        .button("Bullets", NSImage.touchBarTextListTemplateName, width: 52, isOn: { text.on(9) }) { Do.key("l", [.maskCommand, .maskShift]) }.peeks(.undo),
        .button("Comment", "plus.bubble", width: 52) { Do.key("a", [.maskCommand, .maskAlternate]) },
        .button("Track Changes", "pencil.line", width: 52, isOn: { text.on(4) }) { Do.key("e", [.maskCommand, .maskShift]) }.join,
        .button("Focus", "rectangle.center.inset.filled", width: 52) { Do.key("f", [.maskCommand, .maskShift, .maskControl]) },
    ], extras: [
        .button("Align Left", NSImage.touchBarTextLeftAlignTemplateName, isOn: { text.on(10) }) { Do.key("l", .maskCommand) }.choice("align").peeks(.undo),
        .button("Center", NSImage.touchBarTextCenterAlignTemplateName, isOn: { text.on(11) }) { Do.key("e", .maskCommand) }.choice("align").join.peeks(.undo),
        .button("Align Right", NSImage.touchBarTextRightAlignTemplateName, isOn: { text.on(12) }) { Do.key("r", .maskCommand) }.choice("align").join.peeks(.undo),
        .button("Justify", NSImage.touchBarTextJustifiedAlignTemplateName, isOn: { text.on(13) }) { Do.key("j", .maskCommand) }.choice("align").join.peeks(.undo),
        .button("Smaller", "textformat.size.smaller") { Do.key("[", .maskCommand) },
        .button("Bigger", "textformat.size.larger") { Do.key("]", .maskCommand) }.join,
        .button("Strikethrough", NSImage.touchBarTextStrikethroughTemplateName, isOn: { text.on(14) }) { Do.key("x", [.maskCommand, .maskShift]) }.peeks(.undoText),
        .button("Link", "link") { Do.key("k", .maskCommand) },
        .button("Footnote", "textformat.superscript") { Do.key("f", [.maskCommand, .maskAlternate]) },
        .button("Copy Style", "paintbrush") { Do.key("c", [.maskCommand, .maskAlternate]) },
        .button("Paste Style", "paintbrush.fill") { Do.key("v", [.maskCommand, .maskAlternate]) }.join,
        .button("Paste as Text", "text.page") { Do.key("v", [.maskCommand, .maskShift]) },
        .button("Find", NSImage.touchBarSearchTemplateName) { Do.key("f", .maskCommand) },
        .button("Ribbon", "menubar.rectangle") { Do.key("r", [.maskCommand, .maskAlternate]) }.lit { Ticks.on("com.microsoft.Word", "r", [.maskCommand, .maskAlternate]) },
        .button("Save", "square.and.arrow.down") { Do.key("s", .maskCommand) },
    ])
    private static func style(_ name: String, _ word: String, _ i: Int, _ width: Double = 46, _ run: @escaping () -> Void) -> Control {
        .word(name, word, width: width, run).with { $0.read = { Reading(on: text.on(i), by: text.text(16)) } }.choice   // on half a paragraph it only changes how the words look
    }
    static let text = Ask("com.microsoft.Word", """
        if (count of documents) is 0 then return {}
        set {b, i, u, t, n, l} to {false, false, false, false, false, 0}
        try
            set f to font object of selection
            set {b, i, u} to {bold of f, italic of f, underline of f is not underline none}
        on error number e
            if e is -1712 then error number e
        end try
        try
            set t to track revisions of active document
        on error number e
            if e is -1712 then error number e
        end try
        try
            set l to outline level of paragraph format of selection
            set n to name local of style of paragraph format of selection is name local of Word style style normal of active document
        on error number e
            if e is -1712 then error number e
        end try
        set {o, s, a1, a2, a3, a4} to {false, false, false, false, false, false}
        try
            set o to list type of list format of text object of selection is list bullet
        on error number e
            if e is -1712 then error number e
        end try
        try
            set s to strike through of font object of selection
        on error number e
            if e is -1712 then error number e
        end try
        try
            set a to alignment of paragraph format of selection
            set {a1, a2, a3, a4} to {a is align paragraph left, a is align paragraph center, a is align paragraph right, a is align paragraph justify}
        on error number e
            if e is -1712 then error number e
        end try
        set {c, k} to {0, ""}
        try
            set c to (selection end of selection) - (selection start of selection)
            set f to font object of selection
            set k to (name of f as text) & "|" & (font size of f as text) & "|" & (bold of f as text) & "|" & (color of f as text) & "|" & (l as text)
        on error number e
            if e is -1712 then error number e
        end try
        return {b, i, u, t, n, l is outline level1, l is outline level2, l is outline level3, o, a1, a2, a3, a4, s, c, k}
        """)

    // --- powerpoint. while you're presenting, half of it turns into what you'd want up there ---
    static let powerpoint = AppBar(name: "PowerPoint", apps: [ppt], controls: [
        show("Present", NSImage.touchBarPlayTemplateName, "End Show", "stop.fill", { Do.key(36, .maskCommand) }, then: { during("exit slide show v") }, width: 60),
        .picker("Slides", width: 430, get: slides) { r in
            if Peek.looking, presenting { return }   // everybody would see it
            let n = r.index + 1
            guard presenting else { _ = Do.script(ppt, slide(n)); return }
            // going to the one you're on would start its animations over
            guard deck.at(2) != n else { return }
            during("go to slide v number \(n)")
            Thread.sleep(forTimeInterval: 0.2)
            deck.again()
            // didn't budge? the number and return then, same as you'd do it. but not if you're in your notes, it'd type it there
            guard presenting, deck.at(2) != n, there, !Do.typing else { return }
            for c in String(n) { Do.key(Do.pad[c.wholeNumberValue!]) }
            Do.key(36)
        },
        show("New Slide", "plus.rectangle", "Black Screen", "eye.slash", { Do.key("n", [.maskCommand, .maskShift]) }, then: {
            during("if slide state of v is slide show state black screen then\nset slide state of v to slide show state running\nelse\nset slide state of v to slide show state black screen\nend if")
        }, lit: { deck.on(5) }),
        show("Duplicate Slide", "plus.rectangle.on.rectangle", "Laser Pointer", "wand.and.rays", { Do.key("d", [.maskCommand, .maskShift]) }, then: { if !Do.typing { Do.key("l", .maskCommand) } }).join,
        show("Comment", "plus.bubble", "Pen", "pencil.tip", { Do.key("m", [.maskCommand, .maskShift]) }, then: {
            during("if pointer type of v is slide show pointer pen then\nset pointer type of v to slide show pointer arrow\nelse\nset pointer type of v to slide show pointer pen\nend if")
        }, lit: { deck.on(6) }).join,
    ], extras: [
        edit("From Start", "play.square.stack") { Do.key(36, [.maskCommand, .maskShift]) },
        edit("Presenter View", "rectangle.inset.filled.and.person.filled") { Do.key(36, .maskAlternate) },
        .button("Previous Slide", "chevron.left") { Do.key(116) },
        .button("Next Slide", "chevron.right") { Do.key(121) }.join,
        edit("Bold", NSImage.touchBarTextBoldTemplateName) { Do.key("b", .maskCommand) }.lit { words.on(1) }.peeks(.undoText),
        edit("Italic", NSImage.touchBarTextItalicTemplateName) { Do.key("i", .maskCommand) }.lit { words.on(2) }.join.peeks(.undoText),
        edit("Underline", NSImage.touchBarTextUnderlineTemplateName) { Do.key("u", .maskCommand) }.lit { words.on(3) }.join.peeks(.undoText),
        edit("Align Left", NSImage.touchBarTextLeftAlignTemplateName) { Do.key("l", .maskCommand) }.lit { words.on(4) }.choice("align").peeks(.undo),
        edit("Center", NSImage.touchBarTextCenterAlignTemplateName) { Do.key("e", .maskCommand) }.lit { words.on(5) }.choice("align").join.peeks(.undo),
        edit("Align Right", NSImage.touchBarTextRightAlignTemplateName) { Do.key("r", .maskCommand) }.lit { words.on(6) }.choice("align").join.peeks(.undo),
        edit("Group", "square.on.square.squareshape.controlhandles") { Do.key("g", [.maskCommand, .maskAlternate]) },
        edit("Ungroup", "square.on.square.dashed") { Do.key("g", [.maskCommand, .maskAlternate, .maskShift]) }.join,
        edit("Bring to Front", "square.3.layers.3d.top.filled") { Do.key("f", [.maskCommand, .maskShift]) },
        edit("Send to Back", "square.3.layers.3d.bottom.filled") { Do.key("b", [.maskCommand, .maskShift]) }.join,
        edit("Format", "slider.horizontal.3") { Do.key("1", [.maskCommand, .maskShift]) },
        edit("Normal View", "rectangle.leftthird.inset.filled") { Do.key("1", .maskCommand) }.lit { !presenting && Ticks.on(ppt, "1") }.choice,
        edit("All Slides", "square.grid.3x2") { Do.key("2", .maskCommand) }.lit { !presenting && Ticks.on(ppt, "2") }.choice.join,
        .jog("Zoom", "plus.magnifyingglass", width: 200) { Do.key($0 > 0 ? "=" : "-", .maskCommand) },
        edit("Find", NSImage.touchBarSearchTemplateName) { Do.key("f", .maskCommand) },
    ])
    private static let ppt = "com.microsoft.Powerpoint"
    private static func show(_ name: String, _ icon: String, _ onName: String, _ onIcon: String, _ run: @escaping () -> Void, then: @escaping () -> Void, lit: @escaping () -> Bool = { false }, width: Double = 52) -> Control {
        .button(name, icon, onIcon: onIcon, width: width, isOn: { presenting }) {
            let on = presenting
            guard there else { return }
            on ? then() : run()
        }.with { $0.onName = onName; $0.mode = true; $0.read = { let on = presenting; return Reading(on: on, lit: on && lit()) } }
    }
    // mid show these would do something else altogether. ⌘L's the laser
    private static func edit(_ name: String, _ icon: String, _ run: @escaping () -> Void) -> Control { .button(name, icon) { if !presenting, there { run() } } }
    // asking takes a moment, and you could be in another app by now
    private static var there: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == ppt }
    // v = the show. asks for it by name instead of typing b, or it ends up in your notes
    private static func during(_ s: String) { _ = Do.script(ppt, live(s)) }
    private static func live(_ s: String) -> String { "tell application id \"\(ppt)\"\nset v to slideshow view of slide show window 1\n\(s)\nend tell" }

    // if we're not sure there's a show on, there isn't
    private static var presenting: Bool { deck.on(1) && deck.sure }
    private static let deck = Ask(ppt, """
        if (count of presentations) is 0 then return {}
        set i to 0
        if (count of slide show windows) > 0 then
            set w to slide show window 1
            set {n, d} to {0, ""}
            try
                set n to count of slides of presentation of w
                set d to name of presentation of w
            on error number e
                if e is -1712 then error number e
            end try
            try
                set i to current show position of slideshow view of w
            on error number e
                if e is -1712 then error number e
            end try
            try
                set i to slide index of slide of slideshow view of w
            on error number e
                if e is -1712 then error number e
            end try
            set {k, q} to {false, false}
            try
                set k to slide state of slideshow view of w is slide show state black screen
                set q to pointer type of slideshow view of w is slide show pointer pen
            on error number e
                if e is -1712 then error number e
            end try
            return {true, i, n, d, k, q}
        end if
        if (count of document windows) is 0 then return {false, 0, 0, ""}
        try
            set i to slide index of slide of view of active window
        on error number e
            if e is -1712 then error number e
        end try
        return {false, i, count of slides of presentation of active window, name of presentation of active window}
        """)
    // the words you've got selected
    private static let words = Ask(ppt, """
        if (count of document windows) is 0 then return {}
        set {b, i, u, a1, a2, a3} to {false, false, false, false, false, false}
        try
            set r to text range of selection of active window
            set {b, i, u} to {bold of font of r, italic of font of r, underline of font of r}
            set a to alignment of paragraph format of r
            set {a1, a2, a3} to {a is paragraph align left, a is paragraph align center, a is paragraph align right}
        on error number e
            if e is -1712 then error number e
        end try
        return {b, i, u, a1, a2, a3}
        """)
    private static var titled = (deck: "", slide: 0, title: "", at: 0.0)
    private static func slides() -> Reading {
        guard let d = deck(), let n = d.atIndex(3).map({ Int($0.int32Value) }), n > 0 else { return Reading(title: deck.denied ? Do.needsOK : "No slides") }
        let at = max(Int(d.atIndex(2)?.int32Value ?? 1), 1)
        // reading every title takes ages on a big deck, so just the one you're on, when you get there and every few seconds
        let name = d.atIndex(4)?.stringValue ?? ""
        if deck.sure, titled.deck != name || titled.slide != at || now() - titled.at > 3 {
            titled = (name, at, (Do.script(ppt, title(of: at)).0?.stringValue ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " "), now())
        }
        return Reading(items: (1...n).map { $0 == at && !titled.title.isEmpty ? titled.title : "Slide \($0)" }, sites: (1...n).map { "#\($0)" }, index: min(at, n) - 1)
    }
    private static func slide(_ n: Int) -> String { "tell application id \"\(ppt)\" to go to slide (view of active window) number \(n)" }
    // the first few shapes. a slide can have hundreds, and the title's hardly ever last
    private static func title(of n: Int) -> String { """
        tell application id "\(ppt)"
            if (count of slide show windows) > 0 then
                set p to presentation of slide show window 1
            else
                set p to presentation of active window
            end if
            set n to count of shapes of slide \(n) of p
            if n > 20 then set n to 20
            repeat with i from 1 to n
                try
                    if placeholder type of shape i of slide \(n) of p is in {placeholder type title placeholder, placeholder type center title placeholder, placeholder type vertical title placeholder} then return content of text range of text frame of shape i of slide \(n) of p
                on error number e
                    if e is -1712 then error number e
                end try
            end repeat
            return ""
        end tell
        """
    }

    // --- excel ---
    static let excel = AppBar(name: "Excel", apps: [xl], controls: [
        .picker("Sheets", width: 290, get: sheets) { r in
            _ = Do.script(xl, sheet(r.items[r.index]))
        },
        .button("AutoSum", "sum", width: 54) { Do.key("t", [.maskCommand, .maskShift]) },
        .button("Currency", "dollarsign", width: 48, isOn: { format == .currency }) { Do.key("$", .maskControl) }.choice.peeks(.undo),
        .button("Percent", "percent", width: 48, isOn: { format == .percent }) { Do.key("%", .maskControl) }.choice.join.peeks(.undo),
        .button("Number", "number", width: 48, isOn: { format == .number }) { Do.key("!", .maskControl) }.choice.join.peeks(.undo),
        .button("Filter", "line.3.horizontal.decrease", width: 50, isOn: { cell.on(5) }) { Do.key("f", [.maskCommand, .maskShift]) },
        .button("Sort", "arrow.up.arrow.down", width: 50) { Do.key("r", [.maskCommand, .maskShift]) }.join,
    ], extras: [
        .button("Bold", NSImage.touchBarTextBoldTemplateName, isOn: { cell.on(1) }) { Do.key("b", .maskCommand) }.peeks(.undo),
        .button("Italic", NSImage.touchBarTextItalicTemplateName, isOn: { cell.on(2) }) { Do.key("i", .maskCommand) }.join.peeks(.undo),
        .button("Underline", NSImage.touchBarTextUnderlineTemplateName, isOn: { cell.on(3) }) { Do.key("u", .maskCommand) }.join.peeks(.undo),
        .button("Borders", "square.dashed") { Do.key("0", [.maskCommand, .maskAlternate]) },
        .button("Date", "calendar", isOn: { format == .date }) { Do.key("#", .maskControl) }.choice.peeks(.undo),
        .button("Function", "function") { Do.key(99, .maskShift) },
        .button("Lock Reference", "lock.square") { Do.key("t", .maskCommand) },
        .button("Table", "tablecells") { Do.key("t", .maskControl) },
        .button("Fill Down", "arrow.down.square") { Do.key("d", .maskControl) },
        .button("Fill Right", "arrow.right.square") { Do.key("r", .maskControl) }.join,
        .button("Insert Cells", "plus.square") { Do.key("=", [.maskControl, .maskShift]) },
        .button("Delete Cells", "minus.square") { Do.key("-", .maskControl) }.join,
        .button("Format Cells", "slider.horizontal.3") { Do.key("1", .maskCommand) },
        .button("Today", "calendar.badge.clock") { Do.key(";", .maskControl) },
        .button("Note", "note.text") { Do.key(120, .maskShift) },
        .button("Paste Special", "list.clipboard") { Do.key("v", [.maskCommand, .maskControl]) },
        .button("Go To", "arrow.turn.down.right") { Do.key("g", .maskControl) },
        .button("Find", NSImage.touchBarSearchTemplateName) { Do.key("f", .maskControl) },
        .button("Recalculate", "arrow.clockwise") { Do.key(101) },
        .button("Ribbon", "menubar.rectangle") { Do.key("r", [.maskCommand, .maskAlternate]) }.lit { Ticks.on(xl, "r", [.maskCommand, .maskAlternate]) },
        .button("Save", "square.and.arrow.down") { Do.key("s", .maskCommand) },
    ])
    private static let xl = "com.microsoft.Excel"
    private static let cell = Ask(xl, """
        set f to font object of active cell
        set a to false
        try
            set a to autofilter mode of active sheet
        on error number e
            if e is -1712 then error number e
        end try
        return {bold of f, italic of f, underline of f is not underline style none, number format of active cell, a}
        """)
    enum Format { case currency, percent, number, date, other }
    private static var format: Format { kind(cell.text(4)) }
    static func kind(_ f: String) -> Format {
        if f.contains(where: { "$€£¥₹".contains($0) }) { return .currency }
        if f.contains("%") { return .percent }
        if f.lowercased().contains("yy") || f.lowercased().contains("d-mmm") { return .date }
        return f.contains("#,##0.00") ? .number : .other
    }
    // funny names, but excel thinks some of the normal ones are its own
    private static let book = Ask(xl, """
        if (count of workbooks) is 0 then return {"", {}}
        set nn to name of sheets of active workbook
        set vv to visible of sheets of active workbook
        set tt to {}
        repeat with i from 1 to count of nn
            if item i of vv is sheet visible then set end of tt to item i of nn
        end repeat
        return {name of active sheet, tt}
        """)
    private static func sheet(_ name: String) -> String {
        let n = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return "tell application id \"\(xl)\" to activate object sheet \"\(n)\" of active workbook"
    }
    private static func sheets() -> Reading {
        guard let b = book(), let l = b.atIndex(2), l.numberOfItems > 0 else { return Reading(title: book.denied ? Do.needsOK : "No sheets") }
        let names = (1...l.numberOfItems).map { l.atIndex($0)?.stringValue ?? "" }
        return Reading(items: names, sites: names, index: names.firstIndex(of: b.atIndex(1)?.stringValue ?? "") ?? 0)
    }

    // for --check
    static let asked = [("Word", text.script), ("PowerPoint", deck.script), ("PowerPoint", words.script), ("PowerPoint", slide(2)), ("PowerPoint", title(of: 2)), ("PowerPoint", live("go to slide v number 2")), ("PowerPoint", live("exit slide show v")), ("Excel", cell.script), ("Excel", book.script), ("Excel", sheet("5\" pipe \\ stock"))]
}
