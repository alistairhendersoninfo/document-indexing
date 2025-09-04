#!/usr/bin/env python3

import subprocess
import sys
import time
import signal
from multiprocessing import Process

def run_app():
    subprocess.run([sys.executable, 'app.py'])

def run_api():
    subprocess.run([sys.executable, 'api.py'])

if __name__ == '__main__':
    print("Starting Document Indexing Application...")
    print("Web App: http://localhost:5005")
    print("API: http://localhost:5006")
    print("Press Ctrl+C to stop both services")
    
    # Start both processes
    app_process = Process(target=run_app)
    api_process = Process(target=run_api)
    
    try:
        app_process.start()
        api_process.start()
        
        # Wait for both processes
        app_process.join()
        api_process.join()
        
    except KeyboardInterrupt:
        print("\nShutting down...")
        app_process.terminate()
        api_process.terminate()
        app_process.join()
        api_process.join()