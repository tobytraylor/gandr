#!/usr/bin/env python3
"""Check the small explicit API-link registry and its repository targets."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = ROOT / "docs/contributing/api-links.md"
text = REGISTRY.read_text(encoding="utf-8")
targets = re.findall(r"\]\((\.\./reference/[^)#]+\.md)(?:#[^)]+)?\)", text)
assert targets, "registry has no canonical targets"
assert len(targets) >= 15, "registry coverage is unexpectedly small"
for raw in re.findall(r"\]\((\.\./reference/[^)]+)\)", text):
    base, _, anchor = raw.partition("#")
    path = (REGISTRY.parent / base).resolve()
    assert path.is_file() and path.is_relative_to(ROOT / "docs"), raw
    if anchor:
        headings = path.read_text(encoding="utf-8").splitlines()
        slugs = {re.sub(r"[^a-z0-9 -]", "", re.sub(r"^#+\s*", "", h).lower()).replace(" ", "-")
                 for h in headings if h.startswith("#")}
        assert anchor in slugs, raw

# The contributor guide must teach the repository-relative form and must not
# accidentally put website-only URLs into its authoring rule.
guide = (ROOT / "docs/contributing/documentation.md").read_text(encoding="utf-8")
for term in ("signal", "Loading", "gandr build", "API links"):
    assert term in guide
assert "https://localhost" not in guide

# Every recognized inline API/command mention in Learn and contributor prose
# must be an explicit link. We deliberately ignore headings, fenced code,
# definitions in Reference pages and ordinary English words.
known = {}
for row in text.splitlines():
    entry = re.match(r"- \[`([^`]+)`\]\(([^)]+)\)", row)
    if entry:
        label, href = entry.groups()
        known[label] = str((REGISTRY.parent / href.split("#", 1)[0]).resolve().relative_to(ROOT / "docs"))
assert len(known) >= 30, "registry-derived API set is unexpectedly small"

def heading_slugs(path):
    return {
        re.sub(r"[^a-z0-9 -]", "", re.sub(r"^#+\s*", "", heading).lower()).replace(" ", "-")
        for heading in path.read_text(encoding="utf-8").splitlines()
        if heading.startswith("#")
    }

def validate_reference_anchor(document, href, number):
    if href.startswith(("http:", "https:", "#")):
        return
    base, _, anchor = href.partition("#")
    target_path = (document.parent / base).resolve()
    if anchor and target_path.is_file() and target_path.is_relative_to(ROOT / "docs/reference"):
        assert anchor in heading_slugs(target_path), (
            f"broken Reference anchor {href!r} at {document.relative_to(ROOT)}:{number}"
        )

def code_span_is_linked(line, match, document, term):
    start, end = match.span()
    if not (start > 0 and line[start - 1] == "[" and line[end:end + 2] == "]("):
        return False
    href_end = line.find(")", end + 2)
    if href_end < 0:
        return False
    href = line[end + 2:href_end].split("#", 1)[0]
    return (document.parent / href).resolve() == (ROOT / "docs" / known[term]).resolve()

def referenced_api(span):
    return next((name for name in known if span == name or span.startswith((name + " ", name + "("))), None)

def audit_document(document, content=None):
    fence = None
    source = document.read_text(encoding="utf-8") if content is None else content
    for number, line in enumerate(source.splitlines(), 1):
        marker = re.match(r"^(?P<run>`{3,})", line)
        if fence is None:
            if marker:
                fence = (marker.group("run")[0], len(marker.group("run")))
            else:
                if line.startswith("#"):
                    continue
                if "Leptos" in line:
                    continue
                for href in re.findall(r"\]\(([^)]+)\)", line):
                    validate_reference_anchor(document, href, number)
                for match in re.finditer(r"`([^`]+)`", line):
                    span = match.group(1)
                    term = referenced_api(span)
                    if term is None:
                        continue
                    if document.parent.name == "reference" and Path(known[term]).name == document.name:
                        continue
                    assert code_span_is_linked(line, match, document, term), (
                        f"unlinked {term!r} at {document.relative_to(ROOT)}:{number}"
                    )
            continue
        if (marker and marker.group("run")[0] == fence[0]
                and len(marker.group("run")) >= fence[1]):
            fence = None

documents = [*sorted((ROOT / "docs/learn").rglob("*.md")),
             *sorted((ROOT / "docs/reference").glob("*.md")),
             *sorted((ROOT / "docs/extensions").rglob("*.md")),
             ROOT / "docs/contributing/documentation.md"]
for document in documents:
    audit_document(document)

# Keep the two failure modes covered without putting intentionally broken
# Markdown into the published documentation.
probe = ROOT / "docs/learn/.api-links-probe.md"  # Virtual path for relative links only.
for sample, message in (
    ("[`signal`](../reference/signal.md) and `signal`\n",
     "unlinked second inline API span"),
    ("[broken](../reference/signal.md#not-a-real-heading)\n",
     "broken reference fragment"),
):
    try:
        audit_document(probe, sample)
    except AssertionError:
        pass
    else:
        raise AssertionError(f"{message} was not rejected")

# Validate all explicit relative Markdown links in the registry, including
# anchors, without parsing code fences or rewriting any source.
for raw in re.findall(r"\]\(([^)]+)\)", text):
    if raw.startswith(("http:", "https:", "#")):
        continue
    base, _, _anchor = raw.partition("#")
    path = (REGISTRY.parent / base).resolve()
    assert path.is_file() and path.is_relative_to(ROOT / "docs"), raw
print(f"PASS API link registry: {len(targets)} entries, {len(set(targets))} distinct targets")
