import subprocess
import sys
import time

print("Starting localtunnel via npx...")
try:
    process = subprocess.Popen(
        ["npx", "localtunnel", "--port", "8000", "--subdomain", "scrollsafe"],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        shell=True
    )
    for line in iter(process.stdout.readline, b''):
        print(line.decode('utf-8').strip())
        sys.stdout.flush()
except Exception as e:
    print(f"Tunnel crashed: {e}")

while True:
    time.sleep(1)
