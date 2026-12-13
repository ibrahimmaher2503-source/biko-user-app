from pathlib import Path
from hashlib import sha256
import re
import sys

def inspect(files):
    seen = {}
    duplicates = set()
    for path, source in sorted(files.items()):
        if not path.startswith(('lib/', 'src/', 'supabase/functions/', 'packages/app_core/lib/')):
            continue
        if not path.endswith(('.dart', '.ts', '.tsx')) or '.test.' in path:
            continue
        if path.startswith('lib/') and ('codeUnitAt(' in source and '0x1f' in source or 'class DriverService {' in source):
            raise SystemExit('Use shared polyline decoding or a focused repository in ' + path)
        if path.startswith('src/lib/') and not path.endswith('dashboard-values.ts') and re.search(r'^function (record|stringValue|numberValue)\(', source, re.M):
            raise SystemExit('Reuse dashboard-values in ' + path)
        if path.startswith('supabase/functions/') and path.endswith('/index.ts') and 'const json =' in source:
            raise SystemExit('Reuse shared response helpers in ' + path)
        if path.endswith(('/order_status_page.dart', '/create_order_page.dart', '/driver_home_screen.dart', '/active_order_screen.dart', '/verification_screen.dart')):
            if re.search(r'\.(acceptOffer|cancelOrder|createOrder|createRouteQuote|loadOffers|loadWaitingOffers|setOnline|advanceOrder|completeDelivery|submitDriverDocument|submitMotorcycleDocument|rpc)\(|Supabase\.instance', source):
                raise SystemExit('Move service calls to controllers in ' + path)
        lines = [' '.join(line.split()) for line in source.splitlines()
                 if len(line.strip()) > 4 and not line.strip().startswith(('//', 'import ', 'export '))]
        for i in range(len(lines) - 15):
            key = sha256(' '.join(lines[i:i+16]).encode()).hexdigest()[:20]
            other = seen.setdefault(key, path)
            if other != path:
                duplicates.add(key + ' ' + other + ' ' + path)
    return duplicates

if __name__ == '__main__':
    files = {p.as_posix(): p.read_text(encoding='utf8') for root in ('lib','src','supabase/functions','packages/app_core/lib')
             for p in Path(root).rglob('*') if p.suffix in ('.dart','.ts','.tsx')}
    new = inspect(files) - set(Path('tools/duplicates.txt').read_text().splitlines())
    if new:
        sys.exit('New duplicate blocks:\n' + '\n'.join(sorted(new)))
