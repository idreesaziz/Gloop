# Gloop - Soft Body Blob Physics Game

> **Note**: This project was developed as a component exploration for a larger game I'm working on. I found the soft-body physics implementation interesting enough to extract and share as a standalone demo. The techniques demonstrated here—particularly the spring-mass system and procedural mesh deformation—may be useful for others working on similar physics simulations.

## Overview

Gloop is a 2D platformer tech demo featuring a deformable blob character with real-time soft-body physics simulation. The implementation uses a spring-mass system with internal pressure modeling, Catmull-Rom spline interpolation for smooth rendering, and a custom PBR shader. Built with Godot 4.5.

The soft-body simulation maintains structural integrity through position-based constraints while allowing natural deformation during movement. Each vertex in the blob's perimeter is connected via springs to its neighbors and the center point, with an internal pressure system that maintains volume consistency.

![Gameplay](screenshots/gameplay-01.png)

## Features

### Gameplay
- **Smooth 2D Platformer Controls** - Move left/right with A/D or arrow keys
- **Jump Mechanics** - Press Space or Enter to make the blob bounce
- **Physics-Based Movement** - The blob deforms naturally as it rolls and jumps
- **Responsive Controls** - Real-time physics simulation with configurable parameters

### Soft-Body Physics System

The core physics implementation uses a spring-mass model where each vertex on the blob's perimeter is connected to:
- Adjacent vertices via springs (neighbor constraints)
- The blob's center point via radial springs
- An internal pressure system that simulates volume conservation

Key features:
- **Spring-Mass Deformation** - Configurable stiffness and damping for realistic squash and stretch
- **Internal Pressure Modeling** - Maintains blob volume while allowing natural deformation
- **Per-Vertex Ground Collision** - Multiple contact points for stable ground interaction
- **Velocity Damping** - Separate friction coefficients for ground and air states
- **Position-Based Constraints** - Iterative solver maintains structural integrity during extreme deformation
- **Physics Substeps** - Multiple iterations per frame for stability

### Visual Rendering
- **Procedural Mesh Generation** - Real-time mesh rebuilding using Catmull-Rom splines
- **Smooth Curve Rendering** - Subdivided and smoothed silhouette for organic appearance
- **Custom Shader** - PBR-based shader with toon shading, rim lighting, and glossy highlights
- **Animated Googly Eyes** - Eyes that track body rotation and blink periodically
- **Grid Background** - World-space aligned grid for visual feedback

### 🛠️ Developer Tools
- **Real-Time Physics Tuning UI** - Adjust parameters on the fly without restarting
  - Vertex count (6-48)
  - Spring stiffness
  - Internal pressure
  - Damping
  - Roll force
  - Curve smoothing
- **Two Roll Modes** - Tangential (classic rolling) and Gradient (height-based force)
- **Clean, Documented Codebase** - Well-organized with comprehensive comments

## Screenshots

### Gameplay in Action
<table>
  <tr>
    <td><img src="screenshots/gameplay-01.png" width="400"/></td>
    <td><img src="screenshots/gameplay-02.png" width="400"/></td>
  </tr>
  <tr>
    <td><img src="screenshots/gameplay-03.png" width="400"/></td>
    <td><img src="screenshots/tuning-ui.png" width="400"/></td>
  </tr>
</table>

*Clockwise from top-left: Rolling motion, mid-jump deformation, squash on landing, physics tuning overlay*

## Controls

| Input | Action |
|-------|--------|
| `A` or `←` | Roll Left |
| `D` or `→` | Roll Right |
| `Space` or `Enter` | Jump |

## Getting Started

### Prerequisites
- [Godot Engine 4.5+](https://godotengine.org/download)

### Installation
1. Clone the repository:
   ```bash
   git clone https://github.com/yourusername/gloop.git
   cd gloop
   ```

2. Open the project in Godot:
   ```bash
   godot project.godot
   ```
   Or open Godot and import the `project.godot` file.

3. Press `F5` or click the Play button to run!

### Running from Command Line
```bash
godot res://scenes/PlayableBlob2D.tscn
```

## Project Structure

```
Gloop/
├── scenes/
│   └── PlayableBlob2D.tscn       # Main game scene
├── scripts/
│   ├── blob_player_controller.gd # Player input and movement controller
│   ├── soft_body_blob.gd         # Soft-body physics simulation
│   ├── physics_tuning_ui.gd      # Debug UI for parameter tuning
│   └── grid_background.gd        # Procedural grid background shader
├── ui/
│   └── theme/
│       └── game_theme.tres       # UI theme resource
├── screenshots/                  # Game screenshots
├── icon.svg                      # Project icon
├── project.godot                 # Godot project file
└── README.md                     # You are here!
```

## Physics Parameters

The blob's behavior can be tuned in real-time using the overlay UI (top-left during gameplay):

- **Vertices** (6-48): Number of points defining the blob's perimeter
- **Spring Stiffness** (0-800): How rigid the springs connecting vertices are
- **Internal Pressure** (0-80): Force pushing vertices outward to maintain shape
- **Damping** (0-20): Resistance to velocity (higher = less bouncy)
- **Roll Force** (0-120): Strength of rolling input
- **Roll Mode**: 
  - *Tangential*: Classic rolling physics (torque-like)
  - *Gradient*: Height-based horizontal force
- **Curve Smoothing** (0-8 passes, 0.0-1.0 strength): Post-processing for silhouette smoothness

## Technical Implementation Details

### Soft-Body Physics Implementation
The blob uses a spring-mass system where:
- Each vertex is connected to its neighbors and the center with springs
- Internal pressure simulates volume conservation
- Ground collision is per-vertex with bounce and friction
- Multiple physics substeps ensure stability

### Procedural Rendering
- **Skeleton Generation**: Equally-spaced vertices around a circle
- **Curve Interpolation**: Catmull-Rom splines between skeleton points
- **Subdivision**: Configurable points between each vertex
- **Smoothing**: Multiple Laplacian smoothing passes
- **Mesh Building**: Triangle fan from center to perimeter

### Custom Shader Features
- Distance field-based rendering for clean edges
- Toon shading with configurable light direction
- Multiple highlight spots for glossy appearance
- Inner stroke (outline) for definition
- Emission and PBR roughness/specular

## Contributing

Contributions are welcome! Feel free to:
- Report bugs
- Suggest new features
- Submit pull requests
- Share your physics parameter presets!

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Acknowledgments

- Built with [Godot Engine](https://godotengine.org/)
- Inspired by classic blob platformers and soft-body physics demos
- Physics simulation based on spring-mass and pressure systems

## Contact

For questions, suggestions, or technical discussions about the physics implementation, feel free to open an issue on GitHub.
