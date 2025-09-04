#!/bin/bash

echo "Restarting production services..."
./stop_production.sh && ./start_production.sh