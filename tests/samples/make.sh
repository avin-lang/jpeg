#!/bin/sh
# Makes the samples from a drawn picture, and with each `name.jpg` the `name.ppm` another decoder
# (djpeg of libjpeg-turbo) makes of it. Needs cjpeg, djpeg and ImageMagick's magick. The samples are
# kept in the repository, so the tests need none of them.
set -e
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

magick -size 35x27 gradient:'#ff4020'-'#1060ff' -fill '#20c040' -draw 'circle 12,12 12,4' \
  -fill white -draw 'line 0,26 34,3' -fill black -draw 'rectangle 24,15 31,22' -depth 8 "$work/pic.ppm"

expect() { djpeg -ppm -dct int -outfile "$1.ppm" "$1.jpg"; }

make() {
  name=$1
  shift
  cjpeg "$@" -outfile "$name.jpg" "$work/pic.ppm"
  expect "$name"
}

make s444 -quality 90 -sample 1x1
make s422 -quality 90 -sample 2x1
make s420 -quality 90 -sample 2x2
make s440 -quality 90 -sample 1x2
make s411 -quality 90 -sample 4x1
make s410 -quality 90 -sample 4x2
make s441 -quality 90 -sample 1x4
make chroma_finer -quality 90 -sample 1x1,2x2,1x1
make gray -quality 90 -grayscale
make rgb -quality 90 -rgb
make quality100 -quality 100 -sample 1x1
make quality5 -quality 5 -sample 2x2
make optimized -quality 85 -optimize
make restart_blocks -quality 85 -restart 1B
make restart_rows -quality 85 -restart 1
make progressive420 -quality 90 -progressive -sample 2x2
make progressive444 -quality 95 -progressive -sample 1x1
make progressive_gray -quality 90 -progressive -grayscale
make progressive_restart -quality 90 -progressive -restart 2B
make progressive_rgb -quality 90 -progressive -rgb

printf '0;\n1;\n2;\n' > "$work/separate"
make separate_scans -quality 90 -sample 2x2 -scans "$work/separate"

for size in 1x1 8x8 16x16 17x1 1x17 9x33; do
  magick "$work/pic.ppm" -resize "$size!" -depth 8 "$work/$size.ppm"
  cjpeg -quality 90 -sample 2x2 -outfile "size$size.jpg" "$work/$size.ppm"
  expect "size$size"
  cjpeg -quality 90 -sample 2x2 -progressive -outfile "progressive$size.jpg" "$work/$size.ppm"
  expect "progressive$size"
done

magick "$work/pic.ppm" -colorspace CMYK -quality 90 -sampling-factor 1x1 -strip ycck444.jpg
expect ycck444
magick "$work/pic.ppm" -colorspace CMYK -quality 90 -sampling-factor 2x2 -strip ycck420.jpg
expect ycck420

# The same data with the Adobe segment's transform, its last byte, saying the inks are not transformed.
cp ycck444.jpg cmyk.jpg
printf '\000' | dd of=cmyk.jpg bs=1 seek=17 conv=notrunc 2>/dev/null
expect cmyk

# Forms the decoder refuses: no picture to compare.
cjpeg -arithmetic -outfile arithmetic.jpg "$work/pic.ppm"
cjpeg -precision 12 -outfile twelve_bits.jpg "$work/pic.ppm"
cjpeg -lossless 1,0 -outfile lossless.jpg "$work/pic.ppm"
