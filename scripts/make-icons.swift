#!/usr/bin/env swift
// Regenerates every icon image from the SVGs in Resources/icons. Run it after changing one:
//   ./scripts/make-icons.swift
// It needs only Xcode or its Command Line Tools. Commit the results; the build scripts just copy them.
import AppKit
import WebKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let sources = root.appending(path: "Resources/icons")
let assets = root.appending(path: "docs/assets")

func source(_ name: String) throws -> String {
    try String(contentsOf: sources.appending(path: name), encoding: .utf8)
}

/// Draws SVGs in a WebKit canvas: exact pixel sizes on any display, with filters and web fonts.
@MainActor func png(_ svg: String, _ width: Int, _ height: Int? = nil) async throws -> Data {
    let script = """
        const image = new Image();
        image.src = "data:image/svg+xml;base64," + svg;
        await image.decode();
        const canvas = document.createElement("canvas");
        canvas.width = width; canvas.height = height;
        const context = canvas.getContext("2d");
        // WebKit can miss an embedded font or image on the first draw.
        for (let i = 0; i < 3; i++) {
            context.clearRect(0, 0, width, height);
            context.drawImage(image, 0, 0, width, height);
            await new Promise(done => setTimeout(done, wait));
        }
        return canvas.toDataURL("image/png").split(",")[1];
        """
    let arguments: [String: Any] = [
        "svg": Data(svg.utf8).base64EncodedString(), "width": width, "height": height ?? width,
        "wait": svg.contains("data:") ? 300 : 0,
    ]
    let result = try await web.callAsyncJavaScript(script, arguments: arguments, contentWorld: .page)
    return Data(base64Encoded: result as! String)!
}

/// Fills the canvas to its edges, for places that add no margin of their own.
func cropped(_ svg: String) -> String {
    svg.replacing("viewBox=\"0 0 1024 1024\"", with: "viewBox=\"100 100 824 824\"")
}

@MainActor func makeAll() async throws {
    let icon = try source("app-icon.svg"), icon32 = try source("app-icon-32.svg"), icon16 = try source("app-icon-16.svg")

    // App icon
    let iconset = FileManager.default.temporaryDirectory.appending(path: "AeroMouse-\(UUID().uuidString).iconset")
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: iconset) }
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let pixels = points * scale
            let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
            let drawing = pixels == 16 ? icon16 : pixels == 32 ? icon32 : icon
            try await png(drawing, pixels).write(to: iconset.appending(path: name))
        }
    }
    let iconutil = try Process.run(URL(filePath: "/usr/bin/iconutil"), arguments: [
        "-c", "icns", iconset.path, "-o", root.appending(path: "Resources/AppIcon.icns").path,
    ])
    iconutil.waitUntilExit()
    guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }

    // Menu bar icons: vector PDFs, sharp at every scale
    for name in ["MenuReady", "MenuOff", "MenuAttention"] {
        let image = NSImage(contentsOf: sources.appending(path: "\(name).svg"))!
        var box = CGRect(origin: .zero, size: image.size)
        let pdf = CGContext(root.appending(path: "Resources/\(name).pdf") as CFURL, mediaBox: &box, nil)!
        pdf.beginPDFPage(nil)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: pdf, flipped: false)
        image.draw(in: box)
        pdf.endPDFPage()
        pdf.closePDF()
    }

    // Website and README
    try cropped(icon32).write(to: assets.appending(path: "icon.svg"), atomically: true, encoding: .utf8)
    try await png(icon, 256).write(to: assets.appending(path: "app-icon.png"))
    // iOS rounds the corners itself, so this one is a plain square without the edge light.
    let square = cropped(icon)
        .replacing(try Regex("<path id=\"body\"[^>]*>"), with: "<path id=\"body\" d=\"M100 100H924V924H100Z\"/>")
        .replacing(try Regex("<use id=\"rim\"[^>]*>"), with: "")
    try await png(square, 180).write(to: assets.appending(path: "apple-touch-icon.png"))
    let font = try Data(contentsOf: assets.appending(path: "anybody.woff2")).base64EncodedString()
    let preview = try await source("social-preview.svg")
        .replacing("FONT", with: "data:font/woff2;base64,\(font)")
        .replacing("ICON", with: "data:image/png;base64,\(png(icon, 1024).base64EncodedString())")
    try await png(preview, 1280, 640).write(to: assets.appending(path: "social-preview.png"))
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
Task { @MainActor in
    do {
        try await makeAll()
        print("Updated Resources and docs/assets")
        exit(0)
    } catch {
        print("error: \(error)")
        exit(1)
    }
}
app.run()
