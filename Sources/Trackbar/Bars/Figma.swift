extension AppBar {
    static let figma = AppBar(name: "Figma", apps: ["com.figma.Desktop"], controls: [
        .button("Undo", "arrow.uturn.backward") { Do.key("z", .maskCommand) },
        .button("Redo", "arrow.uturn.forward") { Do.key("z", [.maskCommand, .maskShift]) }.join,
        .jog("Zoom", "plus.magnifyingglass") { Do.key($0 > 0 ? "=" : "-", .maskCommand) },
        .button("Show or Hide Panels", "sidebar.squares.left") { Do.key("\\", .maskCommand) },
    ])
}
