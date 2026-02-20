#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import math
import numpy as np
import gdstk
from pathlib import Path

# -----------------------------
# Parameters
# -----------------------------
FIELD_SIZE = 1000.0      # µm total area
EDGE_MARGIN = 50.0       # µm margin from edges
RECT_W = 100.0           # µm rectangle width
RECT_H = 100.0           # µm rectangle height
NUM_X = 4                # columns
NUM_Y = 4                # rows
ROT_STEP = 0.5           # deg per rectangle

# -----------------------------
# Output
# -----------------------------
SCRIPT_DIR = Path(__file__).parent
OUTPUT_DIR = SCRIPT_DIR
TOP_CELL_NAME = "RECT_ARRAY"
GDS_FILENAME = "rectangle_array_rotated_labels.gds"
GDS_FILEPATH = OUTPUT_DIR / GDS_FILENAME
RECT_LAYER = 1

# -----------------------------
# Main build
# -----------------------------
lib = gdstk.Library(unit=1e-6, precision=1e-9)
cell = lib.new_cell(TOP_CELL_NAME)

# Outer boundary box
field_box = gdstk.rectangle((0.0, 0.0), (FIELD_SIZE, FIELD_SIZE), layer=RECT_LAYER)
cell.add(field_box)

# Compute centers for grid
x_coords = np.linspace(EDGE_MARGIN + RECT_W/2, FIELD_SIZE - EDGE_MARGIN - RECT_W/2, NUM_X)
y_coords = np.linspace(EDGE_MARGIN + RECT_H/2, FIELD_SIZE - EDGE_MARGIN - RECT_H/2, NUM_Y)

# Draw rectangles with labels
rect_index = 0
for j, cy in enumerate(y_coords):
    for i, cx in enumerate(x_coords):
        # Rectangle geometry
        x0 = cx - RECT_W / 2
        y0 = cy - RECT_H / 2
        x1 = cx + RECT_W / 2
        y1 = cy + RECT_H / 2
        rect = gdstk.rectangle((x0, y0), (x1, y1), layer=RECT_LAYER)

        # Rotation calculation
        angle_deg = rect_index * ROT_STEP
        rect.rotate(-math.radians(angle_deg), (cx, cy))  # clockwise
        cell.add(rect)

        # Add text label
        label_text = f"{angle_deg:.0f}°"
        text_polys = gdstk.text(
            label_text,
            10.0,
            (cx - 15.0, cy - RECT_H/2 - 15.0),  # position below rectangle
            layer=RECT_LAYER
        )
        for poly in text_polys:
            cell.add(poly)

        rect_index += 1

# Title
title = f"{NUM_X}x{NUM_Y} rotated rectangles {RECT_W:.0f}x{RECT_H:.0f} µm (step {ROT_STEP}°)"
for poly in gdstk.text(title, 20.0, (20.0, FIELD_SIZE + 40.0), layer=RECT_LAYER):
    cell.add(poly)

# Write file
lib.write_gds(str(GDS_FILEPATH))
print(f"Wrote {GDS_FILEPATH}")