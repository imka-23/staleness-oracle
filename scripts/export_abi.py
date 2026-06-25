#!/usr/bin/env python3
'''Compile the oracle and write a JSON ABI artifact.'''
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTRACT = ROOT / 'StalenessPriceOracle.sol'
OUT_DIR = ROOT / 'artifacts'


def main() -> int:
    OUT_DIR.mkdir(exist_ok=True)
    cmd = ['solc', '--combined-json', 'abi,bin', str(CONTRACT)]
    completed = subprocess.run(cmd, check=True, capture_output=True, text=True)
    payload = json.loads(completed.stdout)
    contracts = payload.get('contracts', {})
    if not contracts:
        raise SystemExit('solc returned no contracts')
    qualified, data = next(iter(contracts.items()))
    abi = data['abi']
    if isinstance(abi, str):
        abi = json.loads(abi)
    artifact = {
        'contract': qualified.rsplit(':', 1)[-1],
        'abi': abi,
        'bytecode': data['bin'],
    }
    target = OUT_DIR / 'StalenessPriceOracle.json'
    target.write_text(json.dumps(artifact, indent=2) + chr(10), encoding='utf-8')
    print(f'wrote {target.relative_to(ROOT)}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
