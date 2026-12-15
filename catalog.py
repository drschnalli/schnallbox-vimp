"""Public server directory and selection checks."""
import ipaddress, json, subprocess, unicodedata
stable = '0.3.2'
legacy = '0.3.1'
beta = '0.3.2-beta.1'

def clean(x):
    return ''.join((c for c in str(x) if unicodedata.category(c)[0] != 'C'))[:100]

def catalog():
    raw = subprocess.check_output(['/usr/bin/curl', '-q', '-fsS', '--max-time', '10', '--max-filesize', '1048576', 'https://masterlist.vimp.app/servers?all=1'])
    rows = {}
    for s in json.loads(raw)['servers']:
        try:
            ip = ipaddress.IPv4Address(s['ip'])
            port = int(s['port'])
            if not ip.is_global or ip.is_multicast or (not 1 <= port <= 65535):
                continue
            addr = f'{ip}:{port}'
            v = s['version']
            (n, m) = (int(s['players']), int(s['max_players']))
            if not 0 <= n <= m <= 100000:
                continue
            reason = 'Unbestätigt' if s.get('verified') is not True else 'Gesperrt' if s.get('locked') is not False else 'Voll' if n == m else 'Andere Version' if v not in (stable, beta, legacy) else 'Port gesperrt' if port < 1024 else ''
            rows[addr] = dict(id=addr, name=clean(s['name']) or addr, version=clean(v), players=n, capacity=m, official=s.get('official') is True, reason=reason)
        except (KeyError, ValueError, TypeError, AttributeError):
            continue
    return list(rows.values())

def select(rows, address, version):
    row = next((x for x in rows if x['id'] == address and x['version'] == version), None)
    if not row or row['reason']:
        raise SystemExit('Server oder Version nicht mehr verfügbar. Bitte aktualisieren.')
    return row
if __name__ == '__main__':
    print(json.dumps(catalog()))
