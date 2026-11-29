#ifndef LEXBOR_MIRROR_H
#define LEXBOR_MIRROR_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

namespace godot {

// Spike binding for the document-browser direction (decisions
// 2026-11-29): lexbor parses HTML in native code; this class
// walks lexbor's DOM once and mirrors it into plain Godot data
// (nested Dictionaries) — the "DOM as data tree" the rest of the
// browser, all scripted, will work against. lexbor's own tree is
// destroyed before parse() returns; nothing above this class
// ever sees a lexbor type.
class LexborMirror : public RefCounted {
    GDCLASS(LexborMirror, RefCounted)

protected:
    static void _bind_methods();

public:
    // Returns { ok, tree, stats, ms } — stats carries element /
    // text / comment / total node counts, max depth, and a
    // per-tag histogram, all counted during the mirror walk.
    Dictionary parse(const String &html);
};

} // namespace godot

#endif // LEXBOR_MIRROR_H
