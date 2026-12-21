"""dl.py <job_id> <outdir|outfile.png> [n]  -- download a finished job's images (retries on 423)."""
import sys, time, urllib.request, os
job, out = sys.argv[1], sys.argv[2]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 1
def get(i):
    url = f'https://api.pixellab.ai/mcp/images/{job}/download' + (f'?index={i}' if n > 1 else '')
    for _ in range(60):
        try:
            return urllib.request.urlopen(url, timeout=60).read()
        except urllib.error.HTTPError as e:
            if e.code == 423: time.sleep(10); continue
            raise
    raise SystemExit('timeout')
if n == 1 and out.endswith('.png'):
    open(out, 'wb').write(get(0)); print(out)
else:
    os.makedirs(out, exist_ok=True)
    for i in range(n): open(f'{out}/f{i}.png', 'wb').write(get(i))
    print(out, n)
