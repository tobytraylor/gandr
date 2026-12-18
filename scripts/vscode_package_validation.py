"""Shared strict validation for the private Gandr VSIX artifact."""
from __future__ import annotations

import json
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

REQUIRED = {
    'extension/package.json', 'extension/language-configuration.json',
    'extension/README.md', 'extension/LICENSE.txt',
    'extension/extension.cjs', 'extension/formatting.cjs', 'extension/lsp.cjs',
    'extension/syntaxes/goose.tmLanguage.json',
    'extension/syntaxes/gsx.tmLanguage.json',
    'extension/syntaxes/markdown.tmLanguage.json',
    'extension.vsixmanifest', '[Content_Types].xml',
}


def validate_archive(path: Path, source: Path, package: dict) -> None:
    with ZipFile(path) as archive:
        listed = archive.namelist()
        names = set(listed)
        if len(listed) != len(names):
            raise ValueError('VSIX contains duplicate archive entries')
        missing = REQUIRED - names
        if missing:
            raise ValueError('VSIX is missing required entries: ' + ', '.join(sorted(missing)))
        extra = names - REQUIRED
        if extra:
            raise ValueError('VSIX contains unknown entries: ' + ', '.join(sorted(extra)))
        forbidden = [name for name in names if '/node_modules/' in name or name.endswith('.map')]
        if forbidden:
            raise ValueError('VSIX contains development payload: ' + ', '.join(sorted(forbidden)))
        manifest_package = json.loads(archive.read('extension/package.json'))
        if manifest_package != package:
            raise ValueError('VSIX package metadata does not match source manifest')
        manifest = ET.fromstring(archive.read('extension.vsixmanifest'))
        namespace = {'v': 'http://schemas.microsoft.com/developer/vsx-schema/2011'}
        identity = manifest.find('v:Metadata/v:Identity', namespace)
        if identity is None or any(identity.get(key) != package[field] for key, field in
                                   [('Id', 'name'), ('Version', 'version'), ('Publisher', 'publisher')]):
            raise ValueError('VSIX XML identity does not match source manifest')
        types = ET.fromstring(archive.read('[Content_Types].xml'))
        defaults = {entry.get('Extension'): entry.get('ContentType') for entry in types}
        if defaults.get('cjs') != 'application/javascript' or defaults.get('json') != 'application/json':
            raise ValueError('VSIX lacks executable adapter or JSON content types')
        for path_in_source in [source/'package.json', source/'language-configuration.json', source/'README.md', source/'LICENSE.txt', source/'extension.cjs', source/'formatting.cjs', source/'lsp.cjs', *sorted((source/'syntaxes').glob('*.json'))]:
            entry = 'extension/' + path_in_source.relative_to(source).as_posix()
            if archive.read(entry) != path_in_source.read_bytes():
                raise ValueError('VSIX payload is stale: ' + entry)
