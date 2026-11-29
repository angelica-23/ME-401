# ME-401# Spatial Layout and Wake Interaction Optimization for a Utility-Scale Wind Farm Concept

**Course:** ME 401: Engineering Systems and Applications (Boise State University)  
**Author:** Angelica Carhuas
**Date:** November 29, 2026  

---

## 1. Project Overview
This repository contains the MATLAB computational model and engineering documentation for optimizing the spatial layout of a 16-turbine, 40 MW utility-scale wind farm sited in the Boise foothills, Idaho (z = 830m elevation) within a 2,500 m × 2,500 m parcel. 

The model couples 2D directional wind-rose coordinate rotations, the 1D Jensen kinematic wake decay model, Root-Sum-of-Squares (RSS) multi-wake superposition, and a constrained evolutionary search algorithm enforcing a strict 5D (500m) inter-turbine clearance. Compared to a uniform 4 x 4 Cartesian grid (138.93GWh/yr, 17.95% wake loss), the optimized staggered layout increases Annual Energy Production (AEP) by +16.21% to 161.45GWh/yr (4.66% wake loss) at zero additional turbine capital cost.

---

## 2. Repository Structure
```text
├── wind_farm_optimization.m      # Main MATLAB simulation, optimization, and plotting script
├── README.md                     # Repository documentation and execution instructions
├── AI_Documentation.md           # Structured AI usage log and verification workflow
├── Final_Report.pdf              # ME 401 Technical Report (PDF)
└── figures/                      # High-resolution (300 DPI) output visualizations
    ├── system_map.png            # 5-tier computational architecture diagram
    ├── fig1_spatial_layout.png   # Baseline 4x4 grid vs. optimized staggered layout
    ├── fig2_wake_heatmap.png     # 2D effective wind speed contour field
    ├── fig3_directional_rose.png # 16-sector directional power comparison (polar plot)
    └── fig4_convergence_curve.png# Optimization AEP convergence trajectory
