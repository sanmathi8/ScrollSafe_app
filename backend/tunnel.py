import subprocess
import sys
import time

print("Starting stable localtunnel via npx...")
while True:
    try:
        # Using scrollsafe-app to match the api_client.dart
        process = subprocess.Popen(
            ["npx", "localtunnel", "--port", "8000", "--subdomain", "scrollsafe-app"],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            shell=True
        )
        for line in iter(process.stdout.readline, b''):
            output = line.decode('utf-8').strip()
            print(output)
            sys.stdout.flush()
            if "your url is" in output:
                print(">>> Tunnel is ACTIVE and STABLE.")
    except Exception as e:
        print(f"Tunnel crashed: {e}")
    
    print("Restarting tunnel in 5 seconds...")
    time.sleep(5)

