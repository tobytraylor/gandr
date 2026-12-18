# Gandr project templates

These are the canonical source trees used by `gandr new`. They are kept as
ordinary Goose, GSX, CSS and Markdown files so the installed tool can copy the
same files that contributors inspect here.

`minimal` is the default resumable starter. `filesystem-site` is the first
optional profile and demonstrates routes, layouts, a named index, Markdown and
one shared stylesheet. Generated `build/` output is deliberately excluded.

The CLI integration supplies the template selection and copies one of these
trees into an empty destination. It must validate the selection before writing
anything and must not add unselected extension packages.
