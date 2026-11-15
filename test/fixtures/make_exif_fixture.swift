import Foundation
import ImageIO
import UniformTypeIdentifiers
// Usage: swift make_exif_fixture.swift <in.jpg> <out.jpg> (see README.md)
// Re-encodes the image's pixels unchanged and tags it EXIF orientation 6.
let args = CommandLine.arguments
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, nil)!
let image = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
let props: [CFString: Any] = [kCGImagePropertyOrientation: 6]
CGImageDestinationAddImage(dest, image, props as CFDictionary)
precondition(CGImageDestinationFinalize(dest))
