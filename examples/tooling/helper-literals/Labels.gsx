import helpers from "./helpers";

fn App() {
    let labels = helpers::labels(1);
    return
    <p>{labels.file_label}|{labels.shader_label}|{labels.embed_label}|{
        labels.compile_label
    }|{labels.eof}|{labels.open}|{labels.close}|{labels.unicode}
    </p>
    ;
}
