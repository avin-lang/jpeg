# jpeg

JPEG for avin: decoding an image to packed pixels, and reading its size, density and orientation
without decoding it. It is written in avin alone, with no C library.

## Decoding

`jpeg.decode(bytes)` reads an image, baseline or progressive, into RGB:

```
import avin.fs
import dev.avinlang.jpeg

val bytes = fs.readBytes("photo.jpg").ok.get
jpeg.decode(bytes) match
  Ok(image) ->
    println(s"${image.width} by ${image.height}")
    println(image.pixel(0, 0))
  Err(e) -> println(e)
```

`image.pixels` is an `Array[byte]` of `image.height` rows from the top, each beginning `image.stride`
bytes after the one before. `DecodeOptions` (imported from `dev.avinlang.jpeg`) says how they are laid
out:

| Option | Default | Meaning |
| --- | --- | --- |
| `format` | `PixelFormat.Rgb` | `Rgb` is 3 bytes a pixel; `Rgba` and `Bgra` are 4, with an alpha of 255 |
| `rowAlignment` | `1` | Each row's length in bytes is rounded up to a multiple of it |
| `applyOrientation` | `false` | Turn the pixels upright as the image's Exif orientation says |
| `maxPixels` | `100000000` | A larger image is refused before anything is allocated for it |
| `maxScans` | `500` | An image of more scans is refused at the first beyond them |

`Bgra` is the layout of cairo's `Argb32` and `Rgb24` on a little-endian machine, and its stride is one
cairo takes:

```
import dev.avinlang.jpeg.{DecodeOptions, PixelFormat}

val upright = jpeg.decode(bytes, DecodeOptions(PixelFormat.Bgra, applyOrientation = true))
```

## The header

`jpeg.readInfo(bytes)` reads as far as the first scan's header and decodes nothing, so the start of a
file is enough for it. An `Info` holds:

- `width` and `height`, as the image is stored, and `uprightWidth` and `uprightHeight`, as it is shown
- `components` and `colorSpace`: `Gray`, `YCbCr`, `Rgb`, `Cmyk` or `Ycck`
- `progressive`
- `density`, from the JFIF segment or the Exif data; `density.dotsPerInch` gives it across and down, or
  `None` where it says only what shape a pixel is
- `orientation`, Exif's number from 1 to 8, and 1 where there is none

A decoded image has the same in `image.info`.

## What it reads

- Baseline, extended sequential and progressive images of 8-bit samples, with Huffman coding
- Greyscale, YCbCr, RGB, CMYK and YCCK, all decoded to RGB. CMYK is converted by what each ink lets
  through, with no colour profile
- Every sampling factor. A colour difference sampled half as often across, down or both is smoothed,
  and any other ratio repeats the nearest sample
- Restart intervals, one scan or several, and a height given after the first scan (DNL)

Arithmetic coding, 12-bit samples, lossless and hierarchical images are `ErrorKind.Unsupported`.

## Broken images

The bytes need not be trusted. What cannot be decoded is an `Err` of a `JpegError`, never a trap: its
`kind` is `NotJpeg`, `Truncated`, `Corrupt`, `Unsupported` or `TooLarge`, its `message` says what is
wrong, and its `offset` where that was noticed.

```
println(jpeg.decode(bytes.slice(0, 1000)).err.get)
```

prints `the image ends inside a scan at byte 1000` for a photograph cut short there. An image that
ends early is an error even where some of it could be shown. Broken Exif data is the exception: it
counts as absent, since the image does not need it.

## Speed

`avin run bench/decode -O2 -- photo.jpg` times decoding a file.
