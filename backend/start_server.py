import subprocess
import sys
import time
import os
import threading
import platform

# --- Configuration ---
PORT = 8000
SUBDOMAIN = "scrollsafe-sharmila"
IS_WINDOWS = platform.system() == "Windows"

def kill_process(process):
    """Cross-platform: kill a process AND all its children (important on Windows)."""
    try:
        if IS_WINDOWS:
            subprocess.call(
                ["taskkill", "/F", "/T", "/PID", str(process.pid)],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
            )
        else:
            process.terminate()
    except Exception:
        pass

def stream_output(process, prefix):
    """Stream output from a subprocess to the console."""
    for line in iter(process.stdout.readline, b''):
        output = line.decode('utf-8', errors='replace').strip()
        if output:
            print(f"[{prefix}] {output}")
            sys.stdout.flush()

def start_uvicorn():
    """Start the FastAPI backend server."""
    print("[BACKEND] Starting FastAPI server on port", PORT)
    backend_dir = os.path.dirname(os.path.abspath(__file__))
    flags = subprocess.CREATE_NEW_PROCESS_GROUP if IS_WINDOWS else 0
    process = subprocess.Popen(
        [sys.executable, "-m", "uvicorn", "main:app", "--host", "0.0.0.0", "--port", str(PORT), "--reload"],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        cwd=backend_dir,
        shell=False,
        creationflags=flags if IS_WINDOWS else 0,
    )
    return process

def start_tunnel():
    """Start the localtunnel."""
    print(f"[TUNNEL] Starting localtunnel on port {PORT} with subdomain '{SUBDOMAIN}'...")
    time.sleep(3)  # Give uvicorn time to start first
    process = subprocess.Popen(
        ["npx", "localtunnel", "--port", str(PORT), "--subdomain", SUBDOMAIN],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        shell=True
    )
    return process

if __name__ == "__main__":
    print("=" * 60)
    print("  ScrollSafe Backend + Tunnel Launcher")
    print("=" * 60)

    backend_proc = start_uvicorn()
    tunnel_proc = start_tunnel()

    # Stream both outputs in separate threads
    backend_thread = threading.Thread(target=stream_output, args=(backend_proc, "BACKEND"), daemon=True)
    tunnel_thread = threading.Thread(target=stream_output, args=(tunnel_proc, "TUNNEL"), daemon=True)

    backend_thread.start()
    tunnel_thread.start()

    print(f"\n[OK] Both services started!")
    print(f"   Backend: http://localhost:{PORT}")
    print(f"   Tunnel:  https://{SUBDOMAIN}.loca.lt")
    print(f"\n   Flutter app URL: https://{SUBDOMAIN}.loca.lt")
    print("\nPress Ctrl+C to stop both services.\n")

    try:
        while True:
            # Restart backend if it crashes
            if backend_proc.poll() is not None:
                print("\n[BACKEND] ⚠️  Server crashed! Restarting in 3s...")
                time.sleep(3)
                backend_proc = start_uvicorn()
                backend_thread = threading.Thread(target=stream_output, args=(backend_proc, "BACKEND"), daemon=True)
                backend_thread.start()

            # Restart tunnel if it crashes
            if tunnel_proc.poll() is not None:
                print("\n[TUNNEL] ⚠️  Tunnel crashed! Restarting in 5s...")
                time.sleep(5)
                tunnel_proc = start_tunnel()
                tunnel_thread = threading.Thread(target=stream_output, args=(tunnel_proc, "TUNNEL"), daemon=True)
                tunnel_thread.start()

            time.sleep(2)

    except KeyboardInterrupt:
        print("\n\nShutting down...")
        kill_process(backend_proc)
        kill_process(tunnel_proc)
        print("Done.")
