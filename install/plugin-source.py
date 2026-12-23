#!/usr/bin/env python3
"""Check or migrate only the local Noctalia source."""
import json
import re
import shutil
import sys
import tempfile
import tomllib
from pathlib import Path

home = Path.home()
plugins = Path(__file__).resolve().parents[1] / 'dots/noctalia/plugins'
settings = (home / '.local/state/noctalia/settings.toml').resolve()
if not settings.is_file() or not plugins.is_dir():
    sys.exit('Нет настроек Noctalia или каталога плагинов')
raw = settings.read_text()
def source(text):
    for item in tomllib.loads(text).get('plugins', {}).get('source', []):
        if item.get('name') == 'niri-config' and item.get('kind') == 'path':
            return Path(item['location']).expanduser().resolve()
    sys.exit(f'Добавьте источник через noctalia msg plugins source add niri-config path {plugins}')

if source(raw) == plugins:
    sys.exit(0)
if sys.argv[1:] != ['--repair']:
    sys.exit(f'Устаревший путь к плагинам Noctalia. Нужен {plugins}')
parts = re.split(r'(?m)(?=^[ \t]*\[)', raw)
for i, block in enumerate(parts):
    if block.strip().startswith('[[plugins.source]]') and re.search(r'(?m)^\s*name\s*=\s*"niri-config"', block):
        parts[i] = re.sub(r'(?m)^([ \t]*location\s*=\s*)"[^"]*"', lambda m: m[1]+json.dumps(str(plugins), ensure_ascii=False), block)
fixed = ''.join(parts)
if source(fixed) != plugins:
    sys.exit('Не удалось заменить путь к плагинам')
backups = home / '.local/share/dotfiles/backups'
backups.mkdir(parents=True, exist_ok=True)
shutil.copy2(settings, tempfile.mkdtemp(prefix='plugins-', dir=backups))
with tempfile.NamedTemporaryFile('w', dir=settings.parent, delete=False) as f:
    f.write(fixed)
Path(f.name).replace(settings)
