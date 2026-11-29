# NCT — Graphics rendering: three-mode vector engine plan

Status: DECIDED PLAN (2026-11-29). Decisions taken by the user in
the ThorVG/Godot discussion chat of 2026-11-29 (this directory's
RATIONALE.md records the discussion, including why Exact mode is
believed to be of value). Not built. Local files, unpushed.

Companions: src/plans/BOOT-EXPERIENCE.md (ThorVG pin, D1–D7 —
this plan extends that pin into the Godot app kit, it does not
supersede it), the displayhouse audit of 2026-11-27 (app-kit
GDExtension shape), POSITIONING.md (the project's thesis: quality
apps, built fast, key-clicks, AI in the OS).

## 0. Decisions (user, 2026-11-29)

| # | Decision |
|---|---|
| G1 | **Requirement: no baked-tolerance error at any zoom.** Vector content must never be stored or served from a representation whose geometric error was fixed at bake/import time. Delivered as rendering MODES (G2) over a spline-native data model (G3), not as a single renderer. |
| G2 | **Three rendering modes, all first-class, all to be built:** **Exact** (per-pixel spline evaluation in a shader), **Tessellation** (GPU, adaptive per render scale), **CPU** (software raster). Selectable per view/surface and by shell policy; fallback Exact → Tessellation → CPU where a mode's prerequisites are absent (e.g. no RenderingDevice on Compatibility / software rungs). |
| G3 | **Spline-native data model.** Paths are stored as Béziers (the form ThorVG's parser hands out: Close / MoveTo / LineTo / CubicTo). No mode ever writes flattened geometry back into the model. Flattening, where a mode does it, is a per-render act inside that mode only. This invariant is what makes runtime mode-switching lossless. |
| G4 | **Exact mode's value case is continuous zoom of content** — PDFs, documents, maps, design canvases — where incumbent pipelines are visibly blurry during a zoom gesture and sharpen only on settle (see RATIONALE.md §3). Exact renders sharp during the motion with zero geometry churn. It is not a static-correctness claim: screen-space-tolerance tessellation is pixel-identical to exact when the view is still. |
| G5 | **The vector engine lives inside nct-displayhouse** as a layered internal vector core, exposed as `VectorPicture` / `VectorCanvas` classes usable by any app WITHOUT adopting the displayhouse item graph; displayhouse path items render through the same core. NOT a separate GDExtension (the boundary would sit inside the rendering hot path, and two extensions would either statically link two ThorVG copies or need shared-library packaging between extensions). App-kit extension count stays TWO: nct-displayhouse + nct-pdf. |
| G6 | **The Tessellation mode is a RenderingDevice (RD) engine for ThorVG**, carried as an additive patch series on the pinned ThorVG (v1.1.4), applied only in the Godot build. ThorVG's engines are compile-time (Meson `-Dengines=`), selected from a fixed set of canvas classes; there is no runtime plugin registration, and the `RenderMethod` backend interface is an internal header — so a source-level addition is the only route. An additive patch (new `rd_engine/` directory + registration lines) rebases mechanically over pin bumps and is invisible to the other pin consumers (labwc titlebar, boot renderer build `engines=cpu` only). Model for the port: ThorVG's WebGPU engine (explicit pipelines/compositor), not its GL engine. |

## 1. The three modes

| Mode | Engine | Error behaviour | Intended surfaces |
|---|---|---|---|
| **Exact** | Slug-family per-pixel curve evaluation, CanvasItem shader (quadratic path first; cubics = the research item, §4) | No tolerance anywhere: coverage computed from the spline per pixel. Error does not scale with zoom (crossing counts are topological, not distances). Bounded only by float32 precision (~2^24 relative magnification) | Content surfaces that zoom continuously: document/PDF readers, maps, design canvas, glyph/font work, deep-zoom inspection |
| **Tessellation** | ThorVG fork, RD engine (G6) | Curves tessellated at render time with tolerance in DEVICE pixels (target ≤ 0.25 px, Wang's-formula-style derivation from the current transform). Subpixel at every zoom, never baked; costs re-tessellation during zoom motion | General UI vector content, imported SVG, Lottie — the full ThorVG feature set (gradients, masks, clips, blends) on Godot's own GPU |
| **CPU** | ThorVG SW engine, same pin | Same adaptive behaviour on CPU; dirty-only re-raster, cached at displayed size | Compatibility renderer, software rungs of the render ladder, headless, fallback for any surface |

Mode selection:
- **Per view, explicitly** — an app declares its surface's mode (a
  reader lives in Exact; a settings panel never leaves
  Tessellation).
- **By policy** — the shell may engage Exact past a zoom threshold
  or for text/glyph layers without the app asking.
- **By availability** — the fallback chain (G2) drops a surface
  down a mode rather than breaking it, mirroring the render
  ladder's discipline.

## 2. Architecture

```
nct-displayhouse (one GDExtension binary)
├── vector core      ThorVG pin + RD patch series · SW engine ·
│                    Exact shader path · classes: VectorPicture,
│                    VectorCanvas (the three modes live here)
└── displayhouse     item graph · hit-testing · editing ·
                     key-click addressing (items sit outside
                     Godot's focus chain by construction)
                     path items render through the vector core
```

Supporting facts, checked 2026-11-29:
- Godot's built-in ThorVG is a subset build: SVG rasterized at
  import (or DPITexture at runtime), limited features, SVG text
  never renders. It serves icons only; it is not this plan's
  engine.
- RenderingDevice is fully exposed to GDExtensions (SPIR-V,
  render/compute pipelines, draw lists, full depth/stencil state
  incl. per-face stencil ops), but is render-thread-only and
  absent in headless mode and the Compatibility renderer — hence
  the CPU fallback mode is structural, not optional.
- Raw Vulkan is NOT reachable from a GDExtension; only an engine
  module/fork gets it. Not pursued: it would break the
  stock-shared-runtime model (.pck packs + GDExtensions on the
  pinned 4.7.2 mono runtime).
- ThorVG path API: `Shape::pathCommands()` / `pathCoords()`
  expose the normalized path data (arcs, quadratics, H/V,
  shorthands already resolved to cubics/lines by the loader);
  tree traversal into a loaded Picture is via the C++ `Accessor`
  callback, not the C API used in the labwc fork — first spike
  must prove this seam.

## 3. Build order

Each step leaves a working system behind it.

1. **Vector core skeleton + CPU mode.** ThorVG SW engine is
   already proven in the labwc build (same pin, same recipe
   family). Delivers: core classes, mode-switching machinery,
   real content rendering end to end.
2. **Tessellation mode.** The RD patch series: port the WG
   engine's pipeline/compositor model to RD; shaders compiled to
   SPIR-V at build time. Includes the render-thread marshalling
   design (RD calls only via the render thread; ThorVG's
   draw/sync semantics reworked accordingly) — the fiddliest
   part of the whole plan.
3. **Exact mode.** Slug quadratic path first (fonts /
   TrueType-derived content; published math, patent dedicated to
   the public domain 2026-03, reference shaders MIT — credit
   Eric Lengyel on distribution). Cubic generalization (§4) as
   the research item inside this step, gated by the diff
   campaign in §5.

Out of scope for this plan: the hand-rolled flatten-to-Polygon2D
conversion (Scalable Vector Shapes 2D plugin pattern) — retained
only as an EDITOR/import tool for turning an SVG into editable
displayhouse items, never as a rendering mode. Curve2D is an
interchange/editable format, never a rendering input (its
`tessellate()` is a recursive angular-tolerance subdivision,
expensive and uncached — not used in any render path).

## 3A. Work per stage (what we have to do)

### Stage 0 — Proofs (spikes, throwaway code, each with a verdict)

1. **Accessor traversal proof.** Load an SVG through ThorVG's
   C++ API in a test GDExtension; walk the Picture tree with
   `Accessor`; print every shape's path commands/coords, fill,
   stroke, gradient, transform. Verdict needed: the parsed scene
   is fully reachable — every later stage consumes this seam.
2. **RD-in-GDExtension smoke test.** From a GDExtension, obtain
   the RenderingDevice on the render thread, draw one triangle
   into an RD texture, present it in a Control via Texture2DRD.
   Verdict needed: render-thread marshalling + texture
   presentation work on the pinned 4.7.2 runtime, Forward+ and
   (by its absence, correctly detected) Compatibility.
3. **Ground-truth harness.** A script that renders a given SVG
   with ThorVG's SW engine at an arbitrary requested size and
   writes a PNG; plus an image-diff tool. Every stage's
   acceptance tests (§5) run on this.

### Stage 1 — Vector core + CPU mode

1. **Build integration.** Add the ThorVG pin as a subproject of
   the nct-displayhouse extension build (Meson, static,
   `engines=cpu`, svg+lottie loaders, C++ API this time — the
   core needs Accessor, which the C API lacks). Confirm the
   other pin consumers' builds are untouched.
2. **Core classes.** `VectorPicture` (loads SVG/Lottie via
   ThorVG, owns the spline-native scene) and `VectorCanvas`
   (a Control that renders a VectorPicture in a chosen mode).
   GDScript-facing API: load, set_mode, get_mode, redraw.
3. **CPU renderer.** SwCanvas target management: allocate the
   pixel buffer at displayed size × contents scale, dirty-only
   re-raster (track scene/view changes; no re-render for
   unchanged frames), upload to an ImageTexture only on change.
4. **Mode machinery.** Mode enum, per-view selection, the
   availability check + fallback chain (Exact → Tessellation →
   CPU) with the active mode queryable and logged.
5. **Exit gate:** test scene (§5) rendering in CPU mode;
   zoom re-rasters at the new size and stays sharp at rest;
   no per-frame uploads when idle.

### Stage 2 — Tessellation mode (ThorVG RD engine)

1. **Patch-series scaffolding.** Create the patch set against
   pinned ThorVG v1.1.4: new `src/renderer/rd_engine/`
   directory, canvas registration, Meson wiring
   (`engines=rd`), build flag so only the Godot build applies
   it. Document the pin-bump rebase procedure next to the
   patches.
2. **RdCanvas skeleton.** Canvas class + renderer class
   implementing ThorVG's internal `RenderMethod` interface;
   obtains Godot's RenderingDevice from the extension host
   (passed in at canvas creation — ThorVG itself stays ignorant
   of godot-cpp beyond the RD handle types it is handed).
3. **Render-thread marshalling.** Redesign draw/sync around
   `RenderingServer.call_on_render_thread`: scene updates
   recorded on the main thread, RD work submitted on the render
   thread, completion signalled back. ThorVG's own task
   scheduler disabled or confined for this engine.
4. **Feature port, in order** (each landed + diffed against the
   Stage 0 ground truth before the next): solid fills
   (nonzero + even-odd) → strokes (cap/join/dash) → linear/
   radial gradients → transforms/nesting → clip paths → masks
   → blend modes → Lottie animation playback. Port the WG
   engine's pipeline/compositor structure; compile its shader
   set to SPIR-V at build time (glslang step in the build).
5. **Presentation.** Render into an RD texture owned by the
   extension; `VectorCanvas` presents it (Texture2DRD) with
   correct sizing/contents-scale handling.
6. **Exit gate:** §5 zoom + animation tests pass in
   Tessellation mode; segment counts logged at two zooms prove
   tolerance is re-derived from the transform; fallback to CPU
   mode is automatic and visible in the log when RD is absent.

### Stage 3 — Exact mode

1. **Slug quadratic core.** Study the reference implementation
   (MIT shaders, public-domain patent — credit Lengyel);
   implement curve+band texture packing from ThorVG path data
   (quadratics native; degree-raised quadratics from cubics
   detected and kept exact); CanvasItem shader performing
   ray-cast winding + coverage; render one shape (shade glyph)
   inside the live 2D scene among Controls.
2. **Acceptance at quadratic scope:** §5 zoom ladder on the
   glyph + radial-12 (stroke-heavy: centreline-distance stroke
   evaluation in the same shader); buffers provably unchanged
   across zooms.
3. **Cubic research (the §4 decision).** Prototype the
   generalized cubic ray-cast solver offline (CPU reference
   implementation first, where it can be diffed exhaustively
   against ground truth on adversarial cases: tangencies,
   cusps, loops, near-degenerate control points). Only if the
   CPU reference holds: port to shader. If it does not hold
   within the stage's effort budget, take the Loop-Blinn route
   (Exact renders into a per-surface RD target) — the mode's
   contract to callers is unchanged either way.
4. **Feature completion for content surfaces:** fill rules,
   gradients (shader-side), clips (conservative: fall back to
   Tessellation per-shape where a construct is unsupported —
   mode is per-surface, but a surface may internally demote
   individual exotic shapes, logged, never silent).
5. **Exit gate:** a real document page (vector PDF content via
   nct-pdf's extraction, or an SVG page) zoomed continuously
   1× → 1000× stays sharp in motion and matches ground truth
   at rest at every sampled level.

### Stage 4 — Integration and policy

1. **Shell policy defaults:** which built-in surfaces use which
   mode (shell chrome: Tessellation/CPU; reader, maps, canvas
   apps: Exact available, default-on for content views).
2. **App-facing guidance:** mode selection documented for app
   authors building on the kit; the VectorCanvas API frozen.
3. **Demo surfaces:** the PDF/document reader path (with
   nct-pdf) and a map-style pan/zoom surface exercising all
   three modes on the same content, switchable live — the
   mode-switch itself is a test (G3's invariant made visible).
4. **Rig proof:** full §5 suite in the VirtualBox guest
   (software rung → CPU mode) and on a GPU path (Tessellation +
   Exact), results filed with the build log, claims scoped to
   the rigs exercised.

## 4. The cubic problem (Exact mode's one research item)

Slug evaluates QUADRATIC Béziers per pixel: ray–curve crossings
from the quadratic formula, with a published eligibility rule
that counts vertex/tangency crossings exactly once. SVG and
ThorVG speak CUBIC. Options:

| Route | Status |
|---|---|
| Cut cubics into quadratics within a tolerance (what existing Slug pipelines do) | REJECTED for Exact mode: it reintroduces a fixed object-space deviation — baked tolerance through the side door. (Acceptable in Tessellation mode, where tolerance is device-space and re-derived.) |
| Generalize Slug's ray-cast to cubic roots | Keeps Exact as a CanvasItem shader (best integration). Risk concentrated in one place: cubic root-solving that stays robust (Cardano cancellation, three-real-root cases) plus a new eligibility rule for cubic-only events (double roots/tangencies, cusps). Unpublished — ours to derive and prove. |
| Loop-Blinn implicit evaluation | Cubic-native, published and proven (2005): classify each cubic (serpentine/loop/cusp), split at inflections (splitting is exact), shader evaluates the implicit equation. But filling needs stencil-then-cover, which CanvasItem cannot do — Exact would render into an RD target per surface. Heavier integration. |

Decision between the two live routes is deferred to the Exact
spike; it gates Exact mode only. Strokes are a separate
sub-problem in every mode: a stroked Bézier's outline is an
offset curve, which is not itself a Bézier — no renderer is
truly exact for strokes; the field's practice (and ours) is
centreline-based evaluation/expansion with device-space error
budgets.

## 5. Acceptance tests

- Test scene: radial-12 logo, a cubic-heavy glyph, one gradient
  icon — in all three modes.
- Zoom 1× → 100× → 1000×, at rest AND in continuous motion.
  At each level, diff against a ThorVG CPU raster generated at
  exactly that size (ground truth per zoom).
- Exact mode: same GPU buffers across all zooms (no re-upload,
  no re-bake between levels); crossing-count correctness proven
  by the diff campaign, especially on tangency/cusp cases.
- Tessellation mode: no ImageTexture updates in the frame path;
  60 fps animated vector scene on the VBox software rung's
  Forward+ equivalent and on real GPU; tolerance demonstrably
  re-derived from transform (log segment counts at two zooms).
- CPU mode: dirty-only re-raster (no full-screen re-upload for a
  one-item change).
- All modes run on Forward+ and Compatibility (with fallback),
  and in the VirtualBox guest (software rung).

## 6. Open items

- Cubic route for Exact (see §4) — decision at the Exact spike.
- Accessor traversal proof (see §2) — first spike, before any
  mode work depends on ThorVG-parsed scene structure.
- RD engine patch-series mechanics: where the patch set lives
  (alongside the labwc fork's patch discipline), pin-bump rebase
  procedure.
- Mode policy defaults: which shell surfaces start in which
  mode; the zoom threshold, if any, for policy engagement of
  Exact.
- Text: glyph rendering in Exact mode vs displayhouse text items
  standing on Godot's TextServer (audit position) — how the two
  meet for content surfaces (PDF text is glyph runs, not items).
