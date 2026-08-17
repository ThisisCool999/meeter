import AppKit

guard CommandLine.arguments.count >= 3 else {
    FileHandle.standardError.write("usage: rasterize_svg <input.svg> <output.png> [size]\n".data(using: .utf8)!)
    exit(2)
}
let inPath = CommandLine.arguments[1]
let outPath = CommandLine.arguments[2]
let size = CommandLine.arguments.count > 3 ? (Int(CommandLine.arguments[3]) ?? 1024) : 1024

guard let img = NSImage(contentsOfFile: inPath) else {
    FileHandle.standardError.write("cannot load SVG \(inPath)\n".data(using: .utf8)!)
    exit(1)
}
guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: size * 4, bitsPerPixel: 32) else { exit(1) }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
img.draw(in: NSRect(x: 0, y: 0, width: size, height: size), from: .zero, operation: .copy, fraction: 1.0)
NSGraphicsContext.restoreGraphicsState()
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: outPath))
FileHandle.standardError.write("rasterized \(inPath) -> \(outPath) @\(size)\n".data(using: .utf8)!)
