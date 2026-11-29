# Rationale — why three modes, and why Exact

Companion to README.md (the plan). This file records the
discussion of 2026-11-29 that produced the plan: what the
incumbent systems do, what was claimed and corrected along the
way, and the reasoning the decisions rest on. Written so a
reader who was not in the chat can re-derive the plan — and
challenge it on the same evidence.

## 1. How the question arose

Godot's built-in ThorVG support rasterizes SVG at import time.
For a desktop whose interface is vector throughout — and whose
defining interaction is continuous zoom (ZUI frames) — that
raises the question: how should vector content render inside
Godot apps? The discussion worked through, in order: a ThorVG
GDExtension on CPU (cost = rasterization + texture upload,
~250–500 MB/s for a full-screen 60 fps re-raster; mitigated by
dirty-only caching); converting SVG to Godot-native geometry
(tessellation — the Scalable Vector Shapes 2D plugin's pattern);
using ThorVG's GPU engines (blocked: they own a second GPU
device/context, and Godot does not enable the Vulkan
external-memory sharing that would bridge it); and finally the
user's two moves that settled the design — a ThorVG fork whose
new engine renders through Godot's own RenderingDevice, and
spline-exact rendering adopted as a requirement.

## 2. The requirement, and what "baked" means

The requirement (plan G1): **no baked-tolerance error at any
zoom.** Three different things were called "tessellation"
during the discussion; keeping them apart is the whole
argument:

| Variant | When tolerance is chosen | Verdict |
|---|---|---|
| Bake at import (flatten once into Polygon2D/mesh, possibly with a few cached LODs) | At import, in object space | Error is a fixed distance in the drawing's own units; magnification enlarges it linearly. This is the baked error the requirement forbids. |
| Adaptive tessellation (Skia, ThorVG GPU engines) | Per render, in DEVICE pixels (≤ 0.25 px, derived from the current transform — Wang's formula in Skia's case) | Error is subpixel at every zoom because it is re-derived, never stored. Pixel-identical to exact evaluation when the view is STILL. Costs geometry rebuild whenever the transform changes. |
| Exact evaluation (Slug family) | Never — there is no tolerance | Coverage computed from the spline per pixel. Nothing to re-derive; zoom is a transform change only. |

Curve2D's `tessellate()` belongs to none of these as a render
path: it is a recursive angular-tolerance subdivision,
uncached, priced per call — fine as an editor interchange
format, disqualified as a renderer (the user's own observation
that prompted demoting it).

## 3. Why Exact could be of value (the user's case, adopted)

The static-correctness argument for Exact is WEAK, and the
record should say so plainly: against adaptive tessellation,
an exact edge and a 0.25-device-pixel edge produce the same
pixels at rest, at any zoom. If that were the whole case,
Exact would be an expensive indulgence — which is presumably
why no mainstream system ships it (§4).

The real case is **continuous zoom of content**, and it is
the user's:

- Zoom a PDF, a document, or a map on any incumbent system.
  During the gesture you are looking at a magnified cached
  raster — visibly blurry — and the content snaps sharp only
  after you stop, when the viewer re-rasterizes or
  re-tessellates at the new scale. "Sharp when still,
  approximate while moving" is the industry model's accepted
  behaviour, because its renderers make sharp-while-moving
  expensive: every intermediate scale is a full geometry or
  raster rebuild.
- In Exact mode the curve data already sits on the GPU; a zoom
  changes only a transform. The page is as sharp mid-gesture
  as at rest, at 10× or 1000×, with no rebuild storm — zoom
  feels like a camera, not a photocopier.
- The surfaces where this matters are not exotic: document and
  PDF readers, maps, design/drawing canvases, font and glyph
  inspection. These are core "quality apps" — and the
  project's thesis (POSITIONING.md) is that Linux's problem is
  precisely the absence of quality apps. A rendering core that
  makes the reader/maps/canvas class of app feel categorically
  better is aligned with the project's reason to exist.
- The environment multiplies the effect: this desktop's own
  frames zoom continuously (ZUI), so content surfaces live
  under moving transforms far more than on a conventional
  desktop, where the adaptive model's rebuild cost is mostly
  hidden by zoom being rare and stepwise.
- Industry movement, read carefully, points the same way for
  the same reason: HarfBuzz's new GPU library implements
  Slug-style exact evaluation for TEXT — not because tessellated
  text was visibly wrong, but because text in games/VR/3D
  changes scale continuously and re-rasterizing glyphs per
  frame is the cost. GPU-resident curve evaluation (Vello and
  related work) is pursued for the same performance shape:
  upload once, transform freely. Exact's justification is
  performance-under-continuous-transform, not correctness —
  and on that ground it is defensible, not extreme.

What Exact is NOT claimed to do: beat adaptive tessellation on
a still screen; make strokes truly exact (offset curves are
not Béziers — nobody's strokes are exact); or exceed float32
precision limits (~2^24 relative magnification), which bound
every GPU approach.

## 4. What the incumbents do (checked 2026-11-29)

**Apple (macOS/iOS).** Quartz 2D's model is resolution-
independent (PDF imaging model), but rendering is a CPU
rasterizer producing a bitmap per graphics context at that
context's resolution; Core Animation layers hold those bitmaps
as GPU textures (`contentsScale` 1×/2×/3×) and the compositor
(WindowServer, Metal-backed since ~2015, as are Core
Animation's render server and Core Image) composites them.
`CAShapeLayer` keeps paths un-rasterized until composite time
and re-rasterizes at the layer's scale. Quartz 2D Extreme /
QuartzGL — the one attempt to GPU-accelerate the rasterizer
itself (2005) — shipped disabled by default and died.
visionOS's dynamic content scaling redraws at up to @8× where
the eyes look: higher-resolution re-rasterization, still not
exact evaluation. (Claims of a "Metal-backed Core Graphics
rasterizer" circulate in low-quality sources; no Apple
documentation supports them, and the CGBitmapContext API —
which hands apps a raw CPU pointer to the pixels — is
incompatible with one. Metal sits behind everything AROUND
Quartz 2D, not inside its rasterizer.)

**Skia (Chrome, Android, Flutter).** A portfolio of GPU path
renderers chosen per path: direct tessellation for convex
paths, stencil-then-cover (Kilgard & Bolz lineage) for complex
ones, mask-texture caching for small paths, distance-field
rendering in some configurations. Flattening segment counts
come from Wang's formula against a device-pixel tolerance
(~0.25 px typical). This is the adaptive model at its most
developed — and the benchmark our Tessellation mode is
designed against, including its one rule worth stealing:
tolerance lives in device pixels and is derived per render.

**ThorVG.** One scene model, compile-time engines (CPU/SW,
GL, WebGPU). Its GPU engines tessellate internally per render —
adaptive, like Skia. It has no per-pixel exact evaluator;
nothing in it evaluates a spline at a pixel. Hence Exact mode
is our own work, and the cubic problem (README §4) exists
only inside it: Slug is quadratic-only, SVG/ThorVG are cubic,
and cutting cubics into quadratics within a tolerance would
smuggle the forbidden baked error back in. ThorVG "having
cubics" is no contradiction — it renders them the adaptive
way, which Tessellation and CPU modes inherit for free.

## 5. Corrections recorded during the discussion

For the honesty of the record — claims made in the chat and
revised on evidence:

- "ThorVG is CPU-only" — wrong as stated. ThorVG ships SW, GL,
  WebGL and WebGPU engines; every USE in this project is
  CPU-only by build choice (labwc pin, boot renderer, Godot's
  subset build).
- "ThorVG has plugins, so an RD engine needs no fork" —
  imprecise wording in the chat ("plugin-style architecture").
  Engines are compile-time, the backend interface is an
  internal header, and there is no registration API; a
  source-level patch series is required (plan G6). Upstreaming
  is not realistic: the engine's dependency is Godot itself.
- "Exact mode's edge is right where tessellation's is wrong" —
  true only against BAKED tessellation. Against adaptive
  device-space tessellation the still-image outputs match;
  Exact's case is §3's, and the plan's acceptance tests are
  written accordingly (sharpness in motion + ground-truth diff
  at rest, not a claim of visible superiority at rest).
- "Raw Vulkan from a GDExtension" — not available; RD is the
  ceiling, and it is sufficient (it is what makes G6 possible
  without a Godot fork).
