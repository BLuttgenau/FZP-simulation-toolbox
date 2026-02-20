#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Mon Nov  3 11:16:01 2025

@author: BJLuttgenau
"""

import math
import numpy as np
import gdstk
import os
from pathlib import Path

# -----------------------------
# Parameters (user units = µm)
# -----------------------------
FIELD_SIZE = 2000.0        # total field size (µm) in x and y
EDGE_MARGIN = 50.0         # distance from edge of main field (µm)
SUBFIELD_DIAM = 50.0       # circular subfield diameter (µm)
R = SUBFIELD_DIAM / 2.0
USABLE_FIELD = FIELD_SIZE - 2 * EDGE_MARGIN
"""
# Alignment circle sizes
ALIGN_SIZES = np.arange(40.0, 100.1, 20.0)  # 20, 40, ..., 100 µm
N_ALIGN_CIRCLES = len(ALIGN_SIZES)
"""
# Grating sweep
PITCH_MIN = 0.10           # µm (100 nm)
PITCH_STEP = 0.15         # µm (150 nm)
PITCH_MAX = 1.30           # µm (1300 nm)
# Calculate number of different pitches needed
N_PITCHES = int((PITCH_MAX - PITCH_MIN) / PITCH_STEP) + 1
pitches = np.arange(PITCH_MIN, PITCH_MAX + PITCH_STEP/2, PITCH_STEP)

# Calculate optimal grid sizing and spacing
#TOTAL_ELEMENTS = N_ALIGN_CIRCLES + len(pitches)  # alignment circles + gratings
#TOTAL_ELEMENTS = N_ALIGN_CIRCLES  # alignment circles only for now
TOTAL_ELEMENTS = len(pitches)  # grating circles only for now

# Find the next perfect square that can fit all elements
N = math.ceil(math.sqrt(TOTAL_ELEMENTS))  # This gives us N for the N×N grid
NUM_PER_AXIS = N  # Grid will be N×N

# Calculate spacing using the formula:
# largest_diameter + (N-1)*spacing = usable_field
# Therefore: spacing = (usable_field - largest_diameter) / (N-1)
#LARGEST_DIAM = ALIGN_SIZES[-1]  # 100µm (the last/largest alignment circle)
#SUBFIELD_SPACING = (USABLE_FIELD - LARGEST_DIAM) / (NUM_PER_AXIS - 1)

# Update dependent parameters
N_SUBFIELDS = NUM_PER_AXIS * NUM_PER_AXIS

print(f"Grid dimensions: {N}x{N} (need to fit {TOTAL_ELEMENTS} elements)")

# Duty cycle and orientation for the lines
DUTY_CYCLE = 0.5           # fraction of pitch used as line width
ORIENTATION = "vertical"   # "vertical" or "horizontal"

# Output
SCRIPT_DIR = Path(__file__).parent  # Get the directory containing this script
OUTPUT_DIR = SCRIPT_DIR  # You can change this if you want to save elsewhere
TOP_CELL_NAME = "Grating_ARRAY"
GDS_FILENAME = "Grating_array_100um_0x1um_to_1um_pitch.gds"
GDS_FILEPATH = OUTPUT_DIR / GDS_FILENAME
TEXT_LAYER = 10
GRATING_LAYER = 1
CIRCLE_LAYER = 2
ALIGN_LAYER = 3

# -----------------------------
# Helpers
# -----------------------------

def circle_polygon(center: tuple[float, float], radius: float, tolerance: float = 0.01, layer: int = CIRCLE_LAYER) -> gdstk.Polygon:
    """Create an approximated circle polygon."""
    return gdstk.ellipse(center, radius=radius, tolerance=tolerance, layer=layer)


def grating_in_box(xmin: float, xmax: float, ymin: float, ymax: float,
                   pitch: float, duty: float, orientation: str,
                   layer: int = GRATING_LAYER) -> list[gdstk.Polygon]:
    """Generate an array of rectangular line stripes filling the given box.
    orientation: 'vertical' => lines extend along y (vary in x)
                 'horizontal' => lines extend along x (vary in y)
    """
    polys: list[gdstk.Polygon] = []
    duty = float(np.clip(duty, 0.0, 1.0))
    if duty <= 0 or pitch <= 0:
        return polys

    if orientation == "vertical":
        line_w = duty * pitch
        k0 = math.floor((xmin) / pitch) - 1
        k1 = math.ceil((xmax) / pitch) + 1
        for k in range(k0, k1 + 1):
            x0 = k * pitch
            x1 = x0 + line_w
            if x1 < xmin or x0 > xmax:
                continue
            x0c = max(x0, xmin)
            x1c = min(x1, xmax)
            polys.append(gdstk.rectangle((x0c, ymin), (x1c, ymax), layer=layer))
    else:  # horizontal lines
        line_w = duty * pitch
        k0 = math.floor((ymin) / pitch) - 1
        k1 = math.ceil((ymax) / pitch) + 1
        for k in range(k0, k1 + 1):
            y0 = k * pitch
            y1 = y0 + line_w
            if y1 < ymin or y0 > ymax:
                continue
            y0c = max(y0, ymin)
            y1c = min(y1, ymax)
            polys.append(gdstk.rectangle((xmin, y0c), (xmax, y1c), layer=layer))
    return polys


def add_grating_circle(cell: gdstk.Cell, center: tuple[float, float], radius: float,
                        pitch: float, duty: float = DUTY_CYCLE, orientation: str = ORIENTATION,
                        label: bool = True):
    """Create a circular subfield and fill it with a line grating of given pitch."""
    cx, cy = center
    circle = circle_polygon(center, radius)

    # Local bounding box for stripe generation (tight around the circle)
    xmin, xmax = cx - radius - pitch, cx + radius + pitch
    ymin, ymax = cy - radius - pitch, cy + radius + pitch

    stripes = grating_in_box(xmin, xmax, ymin, ymax, pitch, duty, orientation)
    if stripes:
        clipped = gdstk.boolean(stripes, [circle], operation="and", precision=1e-3)
        # Add resulting polygons to cell
        if isinstance(clipped, list):
            for poly in clipped:
                poly.layer = GRATING_LAYER
                cell.add(poly)
        elif clipped is not None:
            clipped.layer = GRATING_LAYER
            cell.add(clipped)

    # Add the circle outline for reference
    cell.add(circle)

    # Label with pitch below the circle
    if label:
        txt = f"p={pitch:.3f}µm"
        text_poly = gdstk.text(txt, 5.0, (cx - 15.0, cy - radius - 8.0), layer=TEXT_LAYER, vertical=False)
        for poly in text_poly:
            cell.add(poly)


def add_alignment_circles(cell: gdstk.Cell, x_coords: np.ndarray, y_coords: np.ndarray):
    """Add empty circles with diameters from 20µm to 100µm in 10µm steps"""
    positions = []
    
    # Calculate how many circles can fit in each row
    circles_per_row = len(x_coords)
    
    # Place alignment circles row by row
    for i, size in enumerate(ALIGN_SIZES):
        # Calculate row and column indices
        row = i // circles_per_row
        col = i % circles_per_row
        
        # Get coordinates
        cx = x_coords[col]
        cy = y_coords[row]
        radius = size / 2.0
        positions.append((cx, cy))
        
        # Create the empty circle
        circle = circle_polygon((cx, cy), radius, layer=ALIGN_LAYER)
        cell.add(circle)
        
        # Add label with size below the circle
        txt = f"Ø{size:.0f}µm"
        text_poly = gdstk.text(txt, 5.0, (cx - 15.0, cy - radius - 8.0), layer=TEXT_LAYER)
        for poly in text_poly:
            cell.add(poly)
    
    # Return the used positions to skip them in the grating pattern
    return positions


# -----------------------------
# Main build
# -----------------------------
lib = gdstk.Library(unit=1e-6, precision=1e-9)
cell = lib.new_cell(TOP_CELL_NAME)

# Boundary box of the full field
field_box = gdstk.rectangle((0.0, 0.0), (FIELD_SIZE, FIELD_SIZE), layer=TEXT_LAYER)
cell.add(field_box)

# Create coordinate grids
x_coords = np.linspace(EDGE_MARGIN + R, FIELD_SIZE - EDGE_MARGIN - R, NUM_PER_AXIS)
y_coords = np.linspace(EDGE_MARGIN + R, FIELD_SIZE - EDGE_MARGIN - R, NUM_PER_AXIS)

# Add alignment circles and get their positions
#align_positions = add_alignment_circles(cell, x_coords, y_coords)

# Generate pitches with 50nm steps
pitches = np.arange(PITCH_MIN, PITCH_MAX + PITCH_STEP/2, PITCH_STEP)  # +PITCH_STEP/2 to include PITCH_MAX
pitch_idx = 0

# Place grating circles, skipping positions used by alignment circles
for j, y in enumerate(y_coords):
    for i, x in enumerate(x_coords):
        current_pos = (x, y)
        # Skip if this position is used by an alignment circle
        #if any(abs(x - ax) < 1e-6 and abs(y - ay) < 1e-6 for ax, ay in align_positions):
        #    continue
        
        # Only add grating if we haven't used all pitches
        if pitch_idx < len(pitches):
            p = float(pitches[pitch_idx])
            add_grating_circle(cell, current_pos, R, p,
                             duty=DUTY_CYCLE,
                             orientation=ORIENTATION,
                             label=True)
            pitch_idx += 1

# Update title block with step size information
title = (f"Grating array {FIELD_SIZE:.0f}x{FIELD_SIZE:.0f} µm | Edge margin {EDGE_MARGIN:.0f} µm | "
         f"p={PITCH_MIN:.2f}..{PITCH_MAX:.2f} µm (Δp={PITCH_STEP*1000:.0f}nm)")
#title = (f"OAM array {FIELD_SIZE:.0f}x{FIELD_SIZE:.0f} µm | Edge margin {EDGE_MARGIN:.0f} µm | "
#         f"subfields Ø{SUBFIELD_DIAM:.0f} µm | step {SUBFIELD_SPACING:.0f} µm" )

for poly in gdstk.text(title, 20.0, (20.0, FIELD_SIZE + 40.0), layer=TEXT_LAYER):
    cell.add(poly)

# Write out GDSII with full path
lib.write_gds(str(GDS_FILEPATH))
#print(f"Wrote {GDS_FILEPATH} with {N_SUBFIELDS} subfields (grid {NUM_PER_AXIS}x{NUM_PER_AXIS}) "
#      f"and 4 OAM circles (Ø{ALIGN_SIZES[0]}-{ALIGN_SIZES[-1]}µm).")
#print(f"Grid size: {NUM_PER_AXIS}x{NUM_PER_AXIS} with {SUBFIELD_SPACING:.1f}µm spacing")
print(f"Total elements: {TOTAL_ELEMENTS} ({len(pitches)} gratings).")
#print(f"Total elements: {TOTAL_ELEMENTS} ({N_ALIGN_CIRCLES} OAMs).")
if GDS_FILEPATH.exists():
    print(f"Successfully verified file creation at {GDS_FILEPATH}")
else:
    print(f"Warning: File was not created at {GDS_FILEPATH}")
