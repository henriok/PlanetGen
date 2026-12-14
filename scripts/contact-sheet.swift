// Contact sheet of JPEG/PNG images for quick visual review.
// Usage: swift scripts/contact-sheet.swift <out.png> <cols> <images...>
import AppKit

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args[1])
let cols = Int(args[2])!
let files = Array(args.dropFirst(3))
let cell = 240
let rows = (files.count + cols - 1) / cols
let img = NSImage(size: NSSize(width: cols * cell, height: rows * (cell + 18)))
img.lockFocus()
NSColor.black.setFill()
NSRect(origin: .zero, size: img.size).fill()
for (i, f) in files.enumerated() {
    guard let im = NSImage(contentsOfFile: f) else { continue }
    let x = (i % cols) * cell, y = Int(img.size.height) - (i / cols + 1) * (cell + 18)
    im.draw(in: NSRect(x: x, y: y + 18, width: cell, height: cell))
    let name = (f as NSString).lastPathComponent
    (name as NSString).draw(at: NSPoint(x: x + 4, y: y + 2),
                            withAttributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 11)])
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: out)
