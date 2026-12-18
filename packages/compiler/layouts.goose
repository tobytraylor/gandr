// Matched route files compose through the ordinary Children lowering.
namespace route_layouts;
import std;
import os;
import common;
import parser;

var signature: u8[>..] = [];
fn source(file: gs::Text, bytes: gs::Text) {
    gs::filename.clear(); gs::filename.append(gs::view(file)); gs::source.clear();
    // Own the input while the shared source buffer is replaced.
    var input: u8[>..] = []; input.append(gs::view(bytes));
    var i:     i64     = 0;
    while i < input.len {
        if input[i] == '\r' { gs::source.push('\n'); i++; if i < input.len && input[i] == '\n' { i++; } }
        else { gs::source.push(input[i]); i++; }
    }
    gs::position = 0; gs::validate_utf8();
}
fn attach(name: gs::Text, child: i64) -> i64 {
    var children = gs::List {}; gs::append(children, child);
    return gs::node(gs::Node { kind: gs::ELEMENT, text: name, list: children });
}
fn adopt(index: i64, layer: i64) -> gs::Text {
    let component = gs::components[index];
    if !gs::eq(component.name, "Layout") || component.props.count != 1 || gs::nodes[gs::edges[component.props.head].value].a != gs::CHILDREN_TYPE {
        gs::fail("GSX route layouts require fn Layout(children: Children); metadata page parameters require a Markdown leaf");
    }
    let name = gs::cat(gs::store("__GandrRouteLayout"), gs::number(layer));
    if gs::component_index(name) >= 0 { gs::fail("component name collides with generated route layout"); }
    gs::components[index].name = name;
    return name;
}
fn prepare(files: const gs::Text[:], root: gs::Text) {
    if files.len == 0 { return; }
    if files.len > 32 { gs::fail("route layout chain exceeds32 layouts"); }
    let original = gs::store(gs::source); let original_file = gs::store(gs::filename);
    let page = gs::component_index(root);
    if page < 0 { gs::fail("GSX route requires its selected page component"); }
    if gs::components[page].props.count != 0 { gs::fail("GSX route Page must not require props"); }
    let leaf_name = gs::store("__GandrRouteLeaf");
    if gs::component_index(leaf_name) >= 0 { gs::fail("component name collides with generated route leaf"); }
    gs::components[page].name = leaf_name;
    var tree = gs::node(gs::Node { kind: gs::ELEMENT, text: leaf_name });
    signature.append("gsx-route-layouts-v1\n");
    var layer = files.len;
    while layer > 0 {
        layer--; let file = files[layer]; var bytes: u8[>..] = [];
        if !read_file(gs::view(file), bytes) { gs::fail("cannot read GSX route layout"); }
        if bytes.len > 1024 * 1024 { gs::fail("GSX route layout exceeds1 MiB"); }
        format(signature, bytes.len, ":", bytes, "\n");
        let component = gs::components.len; let records = gs::records.len;
        source(file, gs::store(bytes)); gs::parse();
        if gs::components.len != component + 1 { gs::fail("GSX route layout file requires one Layout component; put shared definitions in the shared include"); }
        let name = adopt(component, layer);
        if gs::records.len != records { gs::fail("put GSX layout record definitions in the shared include"); }
        tree = attach(name, tree);
    }
    gs::components.push(gs::Component { name: root, props: gs::List {}, declarations: gs::List {}, tree: tree });
    gs::route_layout_count = files.len;
    source(original_file, original);
}
