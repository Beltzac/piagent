#!/bin/sh
# PiAgent start script - keeps the HTTP bridge running on the LG TV
# Usage: ./start_agent.sh

TV_IP="192.168.18.248"
TV_PORT="9922"
TV_USER="prisoner"
KEY="$HOME/.ssh/lgtv/webos_rsa_nopass"
AGENT_PORT="9999"
LOCAL_PORT="19999"  # local port to forward

SSH_OPTS="-i $KEY -o IdentitiesOnly=yes -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -o ConnectTimeout=10 -o ServerAliveInterval=30"

echo "[PiAgent] Starting agent on TV..."
# Copy latest agent script
ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP 'cat > /tmp/piagent.js' < ~/com.pi.agent/piagent_v3.js

# Kill any existing agent
ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP 'kill $(pidof node) 2>/dev/null; sleep 1; node /tmp/piagent.js &' 2>/dev/null

sleep 2

# Test it's running
STATUS=$(ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP "curl -s --max-time 3 http://127.0.0.1:$AGENT_PORT/status" 2>/dev/null)
if echo "$STATUS" | grep -q '"ok"'; then
    echo "[PiAgent] Agent running on TV port $AGENT_PORT"
else
    echo "[PiAgent] WARNING: Agent may not have started. Status: $STATUS"
fi

# Create SSH tunnel
echo "[PiAgent] Creating SSH tunnel $LOCAL_PORT -> TV:$AGENT_PORT..."
ssh $SSH_OPTS -p $TV_PORT -N -L ${LOCAL_PORT}:127.0.0.1:${AGENT_PORT} $TV_USER@$TV_IP &
TUNNEL_PID=$!
echo "[PiAgent] Tunnel PID: $TUNNEL_PID"

sleep 1

# Test via tunnel
TUNNEL_STATUS=$(curl -s --max-time 3 http://127.0.0.1:$LOCAL_PORT/status 2>/dev/null)
if echo "$TUNNEL_STATUS" | grep -q '"ok"'; then
    echo "[PiAgent] Tunnel working! TV API available at http://127.0.0.1:$LOCAL_PORT"
else
    echo "[PiAgent] WARNING: Tunnel test failed"
fi

echo "[PiAgent] PID file: /tmp/piagent_tunnel.pid"
echo $TUNNEL_PID > /tmp/piagent_tunnel.pid

echo ""
echo "Endpoints (via localhost:$LOCAL_PORT):"
echo "  GET  /status              - Health check"
echo "  GET  /audio/volume         - Get volume (0-100)"
echo "  POST /audio/setVolume      - Set volume {\"volume\": N}"
echo "  POST /app/launch           - Launch app {\"id\": \"APP_ID\"}"
echo "  GET  /settings/get         - Get system settings"
echo "  POST /call/SERVICE/METHOD  - Generic Luna call"
echo ""
echo "Stop: kill $TUNNEL_PID"
