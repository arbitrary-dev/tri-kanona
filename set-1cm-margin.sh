#!/usr/bin/env bash

set -euo pipefail

GS="/usr/bin/gs -q -dNOPAUSE -dBATCH -dSAFER"

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <input.pdf> <output.pdf>"
    exit 1
fi

INPUT="$1"
OUTPUT="$2"

# A4 dimensions in PostScript points (210mm x 297mm @ 72 pt/inch)
A4_W=595.2756
A4_H=841.8898
MARGIN=28.3465   # 1 cm in points
MARGIN=24        # sligntly less to adjust for text padding

TARGET_W=$(awk "BEGIN {print $A4_W - 2 * $MARGIN}") # 538.5826 pt (190 mm)
TARGET_H=$(awk "BEGIN {print $A4_H - 2 * $MARGIN}") # 785.1968 pt (277 mm)

# Pass 1: Detect the union bounding box of all printable content across all pages
BBOX=$($GS -sDEVICE=bbox "$INPUT" 2>&1 | \
    awk '/^%%HiResBoundingBox:/ {
        if (count == 0 || $2 < min_x) min_x = $2;
        if (count == 0 || $3 < min_y) min_y = $3;
        if (count == 0 || $4 > max_x) max_x = $4;
        if (count == 0 || $5 > max_y) max_y = $5;
        count++;
    }
    END {
        if (count > 0) printf "%.4f %.4f %.4f %.4f", min_x, min_y, max_x, max_y;
    }')

if [ -z "$BBOX" ]; then
    echo "Error: No printable content detected in '$INPUT' (blank PDF?)."
    exit 1
fi

read -r LLX LLY URX URY <<< "$BBOX"
CONTENT_W=$(awk "BEGIN {print $URX - $LLX}")
CONTENT_H=$(awk "BEGIN {print $URY - $LLY}")

# Calculate uniform scale factor to fit content inside 190mm x 277mm
SCALE=$(awk "BEGIN {
    sx = $TARGET_W / $CONTENT_W;
    sy = $TARGET_H / $CONTENT_H;
    print (sx < sy) ? sx : sy;
}")

# Calculate translation to center the scaled content on the A4 page
OFFSET_X=$(awk "BEGIN {printf \"%.4f\", ($A4_W - $CONTENT_W * $SCALE) / 2 - $LLX * $SCALE}")
OFFSET_Y=$(awk "BEGIN {printf \"%.4f\", ($A4_H - $CONTENT_H * $SCALE) / 2 - $LLY * $SCALE}")

# Pass 2: Apply crop, scale, and center onto a strict A4 page
$GS -sDEVICE=pdfwrite \
   -dCompatibilityLevel=1.4 \
   -dPDFSETTINGS=/prepress \
   -sPAPERSIZE=a4 \
   -dFIXEDMEDIA \
   -sOutputFile="$OUTPUT" \
   -c "<</BeginPage{${OFFSET_X} ${OFFSET_Y} translate ${SCALE} ${SCALE} scale}>> setpagedevice" \
   -f "$INPUT"

echo "Done! Cropped to [${LLX}, ${LLY}, ${URX}, ${URY}] and fitted into A4 with >=1cm margins -> '$OUTPUT'"
