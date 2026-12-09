#!/usr/bin/env python3
"""Simulated Opensearch mapping generator.

Mimics igvfd's `generate-mappings` / `diff-opensearch-mappings.sh`:

* every schema in src/mqdemo/schemas/<type>.json produces
  src/mqdemo/mappings/<type>.json
* each mapping starts with a content-derived "hash" and an
  "index_name": "<type>_<hash8>" (lines 2-3, like igvfd), so any two
  branches that change the same mapping always conflict textually
* "embedded" entries ("<other_type>.<field>") copy the field's mapping
  type from the other schema, so a mapping can go stale when a
  *different* schema changes

Usage:
    python scripts/generate_mappings.py                 # (re)write mappings
    python scripts/generate_mappings.py --raise-on-diff # exit 1 if stale
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMAS = ROOT / 'src' / 'mqdemo' / 'schemas'
MAPPINGS = ROOT / 'src' / 'mqdemo' / 'mappings'


def load_schemas():
    return {
        path.stem: json.loads(path.read_text())
        for path in sorted(SCHEMAS.glob('*.json'))
    }


def build_mapping(item_type, schemas):
    schema = schemas[item_type]
    properties = {
        name: {'type': field_type}
        for name, field_type in sorted(schema['properties'].items())
    }
    embedded = {}
    for ref in schema.get('embedded', []):
        other_type, field = ref.split('.', 1)
        try:
            field_type = schemas[other_type]['properties'][field]
        except KeyError:
            raise SystemExit(f'{item_type}: cannot embed unknown field {ref!r}')
        embedded.setdefault(other_type, {'properties': {}})
        embedded[other_type]['properties'][field] = {'type': field_type}
    if embedded:
        properties['embedded'] = {'properties': embedded}
    body = {'item_type': item_type, 'mapping': {'properties': properties}}
    digest = hashlib.md5(
        json.dumps(body, sort_keys=True).encode()
    ).hexdigest()
    return {
        'hash': digest,
        'index_name': f'{item_type}_{digest[:8]}',
        **body,
    }


def render(mapping):
    return json.dumps(mapping, indent=4) + '\n'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--raise-on-diff', action='store_true')
    args = parser.parse_args()

    schemas = load_schemas()
    expected = {
        MAPPINGS / f'{item_type}.json': render(build_mapping(item_type, schemas))
        for item_type in schemas
    }
    existing = set(MAPPINGS.glob('*.json'))

    if args.raise_on_diff:
        stale = [
            path.name for path, text in expected.items()
            if not path.exists() or path.read_text() != text
        ]
        orphans = [path.name for path in existing - set(expected)]
        if stale or orphans:
            for name in stale:
                print(f'STALE MAPPING: {name}')
            for name in orphans:
                print(f'ORPHAN MAPPING (no schema): {name}')
            print('Run `python scripts/generate_mappings.py` and commit the result.')
            sys.exit(1)
        print(f'All {len(expected)} mappings up to date.')
        return

    MAPPINGS.mkdir(parents=True, exist_ok=True)
    for path in existing - set(expected):
        path.unlink()
    for path, text in expected.items():
        path.write_text(text)
    print(f'Wrote {len(expected)} mappings.')


if __name__ == '__main__':
    main()
