extension AppBar {
    static let figma = AppBar(name: "Figma", apps: ["com.figma.Desktop"], controls: [
        .button("Undo", "arrow.uturn.backward") { Do.key(6, .maskCommand) },
        .button("Redo", "arrow.uturn.forward") { Do.key(6, [.maskCommand, .maskShift]) },
        .jog("Zoom", "plus.magnifyingglass") { Do.key($0 > 0 ? 24 : 27, .maskCommand) },   // cmd + and cmd -
        .button("Show or Hide Panels", "sidebar.squares.left") { Do.key(42, .maskCommand) },   // cmd \
    ])
}
