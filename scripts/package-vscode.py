#!/usr/bin/env python3
"""Package the local VS Code extension without downloaded build tools."""
import json
import hashlib
import shutil
import sys
from pathlib import Path
import xml.etree.ElementTree as ET
from zipfile import ZipFile, ZIP_DEFLATED
from vscode_package_validation import validate_archive

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from website.buildtools.editor_downloads import build_downloads
SOURCE = ROOT/'editors/vscode'
package = json.loads((SOURCE/'package.json').read_text())
ns = 'http://schemas.microsoft.com/developer/vsx-schema/2011'
ET.register_namespace('', ns)
def element(parent, tag, text=None, **attrs):
    child = ET.SubElement(parent, '{'+ns+'}'+tag, attrs)
    child.text = text
    return child
manifest = ET.Element('{'+ns+'}PackageManifest', {'Version': '2.0.0'})
metadata = element(manifest, 'Metadata')
element(metadata, 'Identity', Language='en-US', Id=package['name'], Version=package['version'], Publisher=package['publisher'])
element(metadata, 'DisplayName', package['displayName'])
element(metadata, 'Description', package['description'])
element(metadata, 'Tags', ','.join(package['keywords']))
element(metadata, 'Categories', ','.join(package['categories']))
properties = element(metadata, 'Properties')
for key, value in {
    'Microsoft.VisualStudio.Code.Engine': package['engines']['vscode'],
    'Microsoft.VisualStudio.Code.ExtensionKind': ','.join(package['extensionKind']),
    'Microsoft.VisualStudio.Code.ExecutesCode': 'true' if package.get('main') else 'false',
}.items():
    element(properties, 'Property', Id=key, Value=value)
installation = element(manifest, 'Installation')
element(installation, 'InstallationTarget', Id='Microsoft.VisualStudio.Code')
element(manifest, 'Dependencies')
assets = element(manifest, 'Assets')
element(assets, 'Asset', Type='Microsoft.VisualStudio.Code.Manifest', Path='extension/package.json', Addressable='true')
element(assets, 'Asset', Type='Microsoft.VisualStudio.Services.Content.Details', Path='extension/README.md', Addressable='true')
element(assets, 'Asset', Type='Microsoft.VisualStudio.Services.Content.License', Path='extension/LICENSE.txt', Addressable='true')

types_ns = 'http://schemas.openxmlformats.org/package/2006/content-types'
types = ET.Element('Types', xmlns=types_ns)
for ext, mime in [('json', 'application/json'), ('md', 'text/markdown'), ('txt', 'text/plain'), ('cjs', 'application/javascript'), ('vsixmanifest', 'text/xml')]:
    ET.SubElement(types, 'Default', Extension=ext, ContentType=mime)

output = ROOT/'build'/f"{package['publisher']}-{package['name']}-{package['version']}.vsix"
staged_output = output.with_name(output.name + '.tmp')
output.parent.mkdir(parents=True, exist_ok=True)
files = [SOURCE/'package.json', SOURCE/'language-configuration.json', SOURCE/'README.md', SOURCE/'LICENSE.txt',
         SOURCE/'extension.cjs', SOURCE/'formatting.cjs', SOURCE/'lsp.cjs',
         *sorted((SOURCE/'syntaxes').glob('*.json'))]
# Syntax/config JSON must be valid before the artifact can be installed.
for path in files:
    if path.suffix == '.json':
        json.loads(path.read_text())
def write_reproducible(archive, name, data):
    # ZIP metadata otherwise embeds source mtimes, making unchanged site builds
    # appear changed and invalidating the generated hash manifest.
    from zipfile import ZipInfo
    info = ZipInfo(name, (1980, 1, 1, 0, 0, 0))
    info.compress_type = ZIP_DEFLATED
    info.external_attr = 0o100644 << 16
    archive.writestr(info, data)

with ZipFile(staged_output, 'w', compression=ZIP_DEFLATED) as archive:
    write_reproducible(archive, 'extension.vsixmanifest', ET.tostring(manifest, encoding='utf-8', xml_declaration=True))
    write_reproducible(archive, '[Content_Types].xml', ET.tostring(types, encoding='utf-8', xml_declaration=True))
    for path in files:
        write_reproducible(archive, 'extension/'+path.relative_to(SOURCE).as_posix(), path.read_bytes())
def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


# Verify the artifact before publishing download metadata. This keeps the
# website from exposing a package missing executable adapters or grammars.
try:
    validate_archive(staged_output, SOURCE, package)
except (ValueError, OSError) as error:
    raise SystemExit(str(error))
staged_output.replace(output)
build_downloads(SOURCE, package, output)
print(output)
print(ROOT/'build/vscode-downloads/manifest.json')
