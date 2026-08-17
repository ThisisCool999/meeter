import AppKit
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count >= 3 else {
    FileHandle.standardError.write("usage: prepare_icon <input.png> <output.png>\n".data(using: .utf8)!)
    exit(2)
}
let inPath = CommandLine.arguments[1]
let outPath = CommandLine.arguments[2]

guard let img = NSImage(contentsOfFile: inPath),
      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    FileHandle.standardError.write("cannot load \(inPath)\n".data(using: .utf8)!)
    exit(1)
}
let w = cg.width, h = cg.height, bpr = w * 4
var buf = [UInt8](repeating: 0, count: w * h * 4)
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: bpr, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }
ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

@inline(__always) func idx(_ x: Int, _ y: Int) -> Int { (y * w + x) * 4 }
@inline(__always) func chMax(_ i: Int) -> Int { max(Int(buf[i]), max(Int(buf[i+1]), Int(buf[i+2]))) }
@inline(__always) func chMin(_ i: Int) -> Int { min(Int(buf[i]), min(Int(buf[i+1]), Int(buf[i+2]))) }
@inline(__always) func sat(_ i: Int) -> Int { chMax(i) - chMin(i) }

if buf[3] < 128 {
    FileHandle.standardError.write("input already has a transparent background — use make_appicon.sh directly\n".data(using: .utf8)!)
    exit(3)
}

let bgMax = chMax(0)
let bgSat = sat(0)
let satTol = bgSat + 16
let hiBand = bgMax + 8
let loBand = bgMax - 64
@inline(__always) func isBg(_ i: Int) -> Bool { sat(i) < satTol && chMax(i) >= loBand && chMax(i) <= hiBand }

var region = [Bool](repeating: false, count: w * h)
var stack = [Int]()
@inline(__always) func push(_ x: Int, _ y: Int) {
    if x < 0 || y < 0 || x >= w || y >= h { return }
    let c = y * w + x
    if region[c] { return }
    if isBg(idx(x, y)) { region[c] = true; stack.append(c) }
}
for x in 0..<w { push(x, 0); push(x, h-1) }
for y in 0..<h { push(0, y); push(w-1, y) }
while let c = stack.popLast() { let x = c % w, y = c / w; push(x-1, y); push(x+1, y); push(x, y-1); push(x, y+1) }

let bgMaxD = Double(bgMax), bgSatD = Double(bgSat)
for y in 0..<h { for x in 0..<w {
    let c = y * w + x, i = idx(x, y)
    if region[c] {
        let s = Double(sat(i)), m = Double(chMax(i))
        let satTerm = (s - bgSatD - 4) / 16.0
        let brightTerm = (m - bgMaxD) / 10.0
        let darkTerm = (bgMaxD - 60 - m) / 24.0
        let a = max(0.0, min(1.0, max(satTerm, max(brightTerm, darkTerm))))
        buf[i+3] = UInt8(a * 255)
    } else { buf[i+3] = 255 }
}}

FileHandle.standardError.write("bg=\(buf[0]),\(buf[1]),\(buf[2]) satTol=\(satTol) band=[\(loBand),\(hiBand)]\n".data(using: .utf8)!)

let provider = CGDataProvider(data: Data(buf) as CFData)!
let out = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bpr, space: cs, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, out, nil)
if !CGImageDestinationFinalize(dest) { exit(1) }
FileHandle.standardError.write("wrote \(outPath)\n".data(using: .utf8)!)
