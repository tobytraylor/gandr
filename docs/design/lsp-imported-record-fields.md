# Imported record field navigation

The B312 field-navigation slice reuses the compiler's imported-record metadata.
When the cursor is on a qualified constructor field, hover reports the nominal
field as helpers::Profile.count: i64 (or its supported bounded text label), and
definition points to the exact field token in the defining Goose module.
The same field queries are covered in the existing standalone async and shared
async-view profile inputs; this does not expand profile admission or introduce
a separate async symbol index.

Ranges use the original source and UTF-16 positions, including CRLF input and
non-BMP text before the expression. Names inside comments, strings, unknown
fields, local records and the token boundary after a complete field return no
result. This is navigation for admitted imported record declarations, not a
general Goose symbol index or record-editing API.
