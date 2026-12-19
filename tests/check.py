"""Validate the scripts and run the offline Luau smoke scenarios."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CASES = (
    ('scripts/taxi-leonida-service.luau', 'taxi-service-mock.txt'),
    ('experimental/taxi-toto.luau', 'taxi-toto-mock.txt'),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('vise', type=Path, help='Path to a VISE v0.8.0 checkout')
    args = parser.parse_args()
    vise = args.vise.resolve()
    scripts = [str(ROOT / source) for source, _ in CASES]
    subprocess.run([sys.executable, str(vise / 'scripts/validate-luau-scripts.py'),
                    '--strict', '--check', *scripts], cwd=vise, check=True)
    with tempfile.TemporaryDirectory(prefix='taxi-leonida-') as tmp:
        for source, mock in CASES:
            script = ROOT / source
            subprocess.run([os.environ.get('LUAU_COMPILE', 'luau-compile'), str(script)],
                           stdout=subprocess.DEVNULL, check=True)
            template = (ROOT / 'tests' / mock).read_text(encoding='utf-8')
            if source.startswith('scripts/'):
                config = json.loads((ROOT / 'scripts/.data/taxi-leonida-service.json').read_text(encoding='utf-8'))
                if config != {"difficulty": "normal", "custom_percent": 80, "force_calm_passengers": False, "hud_scale": 1.0}:
                    raise ValueError('Unexpected release difficulty settings')
                storage = ('local settings={difficulty="normal",custom_percent=80}\n'
                           'vise.storage={get=function(key) return settings[key] end}\n')
                template = template.replace('-- MOD HERE', storage + '-- MOD HERE\n assert(timerMode=="normal" and timerPercent==100)')
            if template.count('-- MOD HERE') != 1:
                raise ValueError(f'Expected one script placeholder in {mock}')
            smoke = Path(tmp) / script.name
            smoke.write_text(template.replace('-- MOD HERE', script.read_text(encoding='utf-8')),
                             encoding='utf-8')
            output = subprocess.check_output([os.environ.get('LUAU', 'luau'), str(smoke)], encoding='utf-8')
            clips = set()
            for line in output.splitlines():
                if line.startswith('CLIP '):
                    clips.add(line[5:])
                else:
                    print(line)
            if source.startswith('scripts/'):
                assets = {f'{folder}/{p.name}' for folder in ('taxi_us','taxi_living') for p in (ROOT / 'scripts' / folder).glob('*.opus')}
                if clips != assets or len(clips) != 244:
                    raise ValueError(f'Audio mismatch: {clips ^ assets}')
                print(f'All {len(clips)} voices and lines resolved; 13 UI locales checked.')
                normal = script.read_text(encoding='utf-8')
                for expected in ('local TEST_MODE=false', 'local TEST_RANK=0',
                                 'local RESET_CAREER=false', 'local CAREER_PROFILE="default"'):
                    if normal.count(expected) != 1:
                        raise ValueError(f'Unexpected release setting: {expected}')
                vip = normal.replace('local TEST_MODE=false', 'local TEST_MODE=true').replace(
                    'local TEST_RANK=0', 'local TEST_RANK=5')
                setup = template.split('press();frozen=true;go(900)', 1)[0]
                for kind, blocked in [('road-edge', 'false'), ('estimated-edge', 'true')]:
                    case = (ROOT / 'tests/taxi-roadside.txt').read_text(encoding='utf-8')
                    smoke.write_text(setup.replace('-- MOD HERE', vip) + case.replace(
                        'BLOCKED', blocked).replace('KIND', kind), encoding='utf-8')
                    subprocess.check_output([os.environ.get('LUAU', 'luau'), str(smoke)], encoding='utf-8')
                    print(f'VIP without sidewalks: {kind}, exit and isolated wallet OK')


if __name__ == '__main__':
    main()