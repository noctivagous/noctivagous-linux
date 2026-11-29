#include "lexbor_mirror.h"

#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/char_string.hpp>

extern "C" {
#include <lexbor/html/html.h>
#include <lexbor/dom/dom.h>
}

using namespace godot;

namespace {

struct MirrorStats {
    int64_t elements = 0;
    int64_t texts = 0;
    int64_t comments = 0;
    int64_t others = 0;
    int64_t total = 0;
    int64_t max_depth = 0;
    Dictionary tags;
};

String lx_str(const lxb_char_t *data, size_t len) {
    if (data == nullptr || len == 0) {
        return String("");
    }
    return String::utf8((const char *)data, (int)len);
}

// One recursive walk: lexbor node -> data-tree Dictionary.
// Node records: elements {tag, attrs, children}; character data
// {tag:"#text"|"#comment", text}; anything else {#other, name}.
Dictionary mirror_node(lxb_dom_node_t *node, int64_t depth,
                       MirrorStats &stats) {
    Dictionary out;
    stats.total += 1;
    if (depth > stats.max_depth) {
        stats.max_depth = depth;
    }

    switch (node->type) {
    case LXB_DOM_NODE_TYPE_ELEMENT: {
        stats.elements += 1;
        size_t name_len = 0;
        const lxb_char_t *name = lxb_dom_node_name(node, &name_len);
        String tag = lx_str(name, name_len).to_lower();
        out["tag"] = tag;
        int64_t seen = int64_t(stats.tags.get(tag, 0));
        stats.tags[tag] = seen + 1;

        Dictionary attrs;
        lxb_dom_element_t *el = lxb_dom_interface_element(node);
        for (lxb_dom_attr_t *attr = lxb_dom_element_first_attribute(el);
             attr != nullptr;
             attr = lxb_dom_element_next_attribute(attr)) {
            size_t an_len = 0, av_len = 0;
            const lxb_char_t *an = lxb_dom_attr_qualified_name(attr, &an_len);
            const lxb_char_t *av = lxb_dom_attr_value(attr, &av_len);
            attrs[lx_str(an, an_len).to_lower()] = lx_str(av, av_len);
        }
        out["attrs"] = attrs;
        break;
    }
    case LXB_DOM_NODE_TYPE_TEXT:
    case LXB_DOM_NODE_TYPE_CDATA_SECTION: {
        stats.texts += 1;
        lxb_dom_text_t *text = lxb_dom_interface_text(node);
        out["tag"] = "#text";
        out["text"] = lx_str(text->char_data.data.data,
                             text->char_data.data.length);
        break;
    }
    case LXB_DOM_NODE_TYPE_COMMENT: {
        stats.comments += 1;
        lxb_dom_comment_t *comment = lxb_dom_interface_comment(node);
        out["tag"] = "#comment";
        out["text"] = lx_str(comment->char_data.data.data,
                             comment->char_data.data.length);
        break;
    }
    default: {
        stats.others += 1;
        size_t name_len = 0;
        const lxb_char_t *name = lxb_dom_node_name(node, &name_len);
        out["tag"] = "#other";
        out["name"] = lx_str(name, name_len);
        break;
    }
    }

    Array children;
    for (lxb_dom_node_t *child = node->first_child; child != nullptr;
         child = child->next) {
        children.push_back(mirror_node(child, depth + 1, stats));
    }
    out["children"] = children;
    return out;
}

} // namespace

void LexborMirror::_bind_methods() {
    ClassDB::bind_method(D_METHOD("parse", "html"),
                         &LexborMirror::parse);
}

Dictionary LexborMirror::parse(const String &html) {
    Dictionary result;
    CharString bytes = html.utf8();

    uint64_t t0 = Time::get_singleton()->get_ticks_msec();

    lxb_html_document_t *document = lxb_html_document_create();
    if (document == nullptr) {
        result["ok"] = false;
        result["error"] = "lxb_html_document_create failed";
        return result;
    }
    lxb_status_t status = lxb_html_document_parse(
            document, (const lxb_char_t *)bytes.get_data(),
            (size_t)bytes.length());
    if (status != LXB_STATUS_OK) {
        lxb_html_document_destroy(document);
        result["ok"] = false;
        result["error"] = "lxb_html_document_parse failed";
        return result;
    }

    MirrorStats stats;
    Dictionary tree = mirror_node(lxb_dom_interface_node(document), 0,
                                  stats);
    lxb_html_document_destroy(document);

    uint64_t t1 = Time::get_singleton()->get_ticks_msec();

    Dictionary stats_dict;
    stats_dict["elements"] = stats.elements;
    stats_dict["texts"] = stats.texts;
    stats_dict["comments"] = stats.comments;
    stats_dict["others"] = stats.others;
    stats_dict["total"] = stats.total;
    stats_dict["max_depth"] = stats.max_depth;
    stats_dict["tags"] = stats.tags;

    result["ok"] = true;
    result["tree"] = tree;
    result["stats"] = stats_dict;
    result["ms"] = int64_t(t1 - t0);
    return result;
}
