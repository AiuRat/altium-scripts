<p align="center">
  <a href="README.md">Русский</a> | <b>English</b> | <a href="README.de.md">Deutsch</a>
</p>

# Altium Designer Automation Scripts

<p align="center">
  <img src="docs/images/rf_taper_pcb_full_view.png" alt="Smooth microstrip taper transition in Altium Designer" width="85%">
</p>

## Project Overview

This repository contains a dedicated collection of DelphiScript / Pascal scripts for **Altium Designer**, developed to automate PCB layout workflows, geometric optimization, and RF/microwave microstrip transition synthesis.

The primary capability provided in this release focuses on the automated merging of discrete geometric primitives (Fills, Tracks) and the synthesis of impedance-matching microstrip transitions (stepped and smooth continuous tapers) into unified copper **Solid Region** (`IPCB_Region`) objects while preserving electrical net assignments (`Nets`) and target layer properties (`Layers`).

---

## Project Structure

```text
├── .gitignore
├── LICENSE
├── README.de.md
├── README.en.md
├── README.md
├── docs/
│   └── images/
│       ├── rf_taper_discrete_slices_selected.png  # Selected discrete slice primitives in PCBDoc
│       ├── rf_taper_stepped_solid_region.png      # Output of exact 1:1 stepped region merge
│       ├── rf_taper_smooth_solid_region.png       # Output of continuous linear tapered region merge
│       └── rf_taper_pcb_full_view.png             # Full PCB layout overview with synthesized taper
└── scripts/
    └── rf_transitions/
        ├── merge_slices_to_exact_region.pas       # Merges discrete steps into exact stepped Solid Region
        └── merge_slices_to_smooth_region.pas      # Synthesizes continuous linear tapered Solid Region
```

---

## Script Architecture and Mathematical Operation

In microwave and high-frequency design, stepped and tapered impedance transitions are frequently computed in numerical calculation environments (Mathcad, MATLAB) or 3D electromagnetic field solvers (CST Studio Suite, HFSS) and subsequently transferred into PCB CAD environments as arrays of discrete rectangular elements. Manually handling and stitching these elements inside Altium Designer is time-consuming and prone to design rule check (DRC) violations and visual rendering artifacts.

The scripts in `rf_transitions` resolve these issues by interacting directly with the Altium Designer object model via `PCBServer`.

### 1. Exact Stepped Region Merge (`merge_slices_to_exact_region.pas`)
This script merges all selected primitive segments (`eFillObject`, `eTrackObject`) into a single monolithic polygon, maintaining exact 1:1 geometric dimensions and orthogonal step boundaries.

* **Algorithmic Procedure**:
  1. Traverses selected primitives using `IPCB_BoardIterator` and calculates absolute bounding coordinates $[X_1, X_2, Y_1, Y_2]$, accounting for track conductor widths for `eTrackObject`.
  2. Sorts segments monotonically along the longitudinal propagation axis ($X$-axis).
  3. Reconstructs a closed mathematical polygon contour `IPCB_Contour` using `PCBServer.PCBContourFactory`:
     - Sets left boundary $(X_{1,0}, Y_{1,0}) \rightarrow (X_{1,0}, Y_{2,0})$.
     - Generates upper stepped perimeter profile, inserting vertex points at width discontinuities.
     - Sets right boundary $(X_{2,N}, Y_{1,N})$.
     - Generates lower stepped perimeter profile in reverse direction.
  4. Instantiates an `IPCB_Region` object (`eRegionObject`), transfers original net (`TargetNet`) and layer (`TargetLayer`), removes obsolete discrete primitives, and invokes a viewport redraw.

<p align="center">
  <img src="docs/images/rf_taper_stepped_solid_region.png" alt="Stepped monolithic Solid Region" width="70%">
</p>

### 2. Continuous Linear Taper Synthesis (`merge_slices_to_smooth_region.pas`)
This script transforms a discrete stepped approximation into a smooth, continuous linear microstrip taper (tapered transformer), eliminating parasitic reactive discontinuities associated with sharp orthogonal step junctions.

* **Algorithmic Procedure**:
  1. Extracts and sorts the geometry of the source slices along the $X$-axis.
  2. Synthesizes a continuous perimeter contour without right-angle step recesses: diagonal segments are generated between adjacent step endpoints.
  3. Preserves orthogonal terminal edges at input and output ports for planar alignment with connecting transmission lines.
  4. Generates the final `eRegionObject`, preserves connectivity metadata, and cleans up the source objects.

<p align="center">
  <img src="docs/images/rf_taper_smooth_solid_region.png" alt="Smooth linear tapered Solid Region" width="70%">
</p>

---

## Execution Guide for Altium Designer

### Installation
1. Clone the repository locally:
   ```bash
   git clone https://github.com/AiuRat/altium-designer-scripts.git
   ```
2. Open the target PCB document (`*.PcbDoc`) in Altium Designer.

### Running a Script
1. In the PCB editor, select the discrete elements (`Fills` or `Tracks`) representing the transition:
   <p align="center">
     <img src="docs/images/rf_taper_discrete_slices_selected.png" alt="Selecting source primitives in PCB document" width="75%">
   </p>
2. Navigate to **File** $\rightarrow$ **Run Script...** (or press `Alt + F11` / access via DXP menu).
3. Click **Browse...** and select the required script (`merge_slices_to_exact_region.pas` or `merge_slices_to_smooth_region.pas`).
4. Select the target execution procedure:
   - `MergeSelectedSlicesToRegion` — for exact stepped polygon synthesis.
   - `MergeSelectedSlicesToSmoothRegion` — for smooth continuous taper synthesis.
5. Click **OK**. The script will generate the unified Solid Region, assign the electrical net, and refresh the display.

---

## License

Copyright (c) 2026 Airat Yalaletdinov

This source describes Open Hardware and is licensed under the CERN-OHL-P v2. 
You may redistribute and modify this source and make products using it under 
the terms of the CERN-OHL-P v2 (https://cern.ch/cern-ohl).

This source is distributed WITHOUT ANY EXPRESS OR IMPLIED WARRANTY, 
INCLUDING OF MERCHANTABILITY, SATISFACTORY QUALITY AND FITNESS FOR A 
PARTICULAR PURPOSE. Please see the CERN-OHL-P v2 for applicable conditions.