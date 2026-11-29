# lexbor spike — the document browser's parsing leaf, proven

A spike, not a module: it proves one leaf of the document
browser direction decided 2026-11-29 and then stops.

**The decisions it serves.** (1) The DOM is mirrored as a data
tree; the scene tree only hosts the paint view. (2) The first
browser target is a document browser — HTML + CSS subset, no
JS. (YouTube-class accuracy was assessed separately: a JS pass
is necessary but not sufficient — Web API bindings, near-full
CSS, a media stack and YouTube's DRM/attestation gates stand
behind it; app-class sites hand off to the hosted Firefox.)
(3) HTML parsing is lexbor, bound as a GDExtension — the solved
problem ported, not hand-written. Everything above the binding
(the DOM classes, cascade, box generation, the browser UI) is
scripted GDScript; the GDExtension is a leaf, not the project.

## Shape

- `ext/` — the GDExtension. One class, `LexborMirror`
  (RefCounted): `parse(html) -> {ok, tree, stats, ms}`. It
  parses with lexbor, walks lexbor's DOM once, mirrors it into
  nested Dictionaries (elements `{tag, attrs, children}`;
  `#text` / `#comment` records; `#other` for the doctype and
  anything else), counts during the walk (elements, texts,
  comments, others, total, max depth, per-tag histogram), then
  destroys lexbor's tree before returning. No lexbor type
  crosses the binding.
- `project/` — a minimal Godot project and `spike_test.gd`
  (SceneTree script): parses two fetched real pages
  (`example.html`, `w3.html` — the fixtures the proof ran on),
  then **recounts the mirrored tree from GDScript** and
  requires exact agreement with the C++ counts.
- `build.sh` — fetches lexbor @ b2ca101 (3.1.0) and godot-cpp
  @ godot-4.5-stable (both gitignored), builds lexbor static
  and the extension. The built `.so` (3.0 MB; links only
  libm/libc — lexbor is fully static inside) is committed
  under `project/bin/`, per the grid extension's precedent.

## Results (pinned Godot 4.7.2 mono, headless, 2026-11-29)

| page | bytes | elements | texts | comments | total | depth | tags | parse+mirror |
|---|---|---|---|---|---|---|---|---|
| example.com | 577 | 10 | 4 | 0 | 16 | 4 | 9 | <1 ms |
| w3.org home | 49,155 | 369 | 553 | 1 | 925 | 13 | 29 | 3 ms |

`SPIKE_OK` — the GDScript recount matched the C++ counts on
all six measures for both pages.

## Gotchas found

- lexbor 3.x names the attribute-name accessor
  `lxb_dom_attr_qualified_name` (there is no
  `lxb_dom_attr_name`).
- A fresh Godot project must be editor-scanned once
  (`godot --headless --editor --path project --quit`) so
  `.godot/extension_list.cfg` exists; before that, `--script`
  runs cannot see GDExtension classes and GDScript fails with
  "Could not find type" at parse time.

## Not yet

CSS parsing/cascade (lexbor carries the modules; the binding
does not expose them), box generation, the browser itself.
Where this lands as a real module is a separate decision.
