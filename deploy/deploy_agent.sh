#!/bin/bash
# PiAgent deploy script - Transfers and starts the HTTP bridge on LG TV
# Usage: ./deploy_agent.sh [start|stop|status]

TV_IP="192.168.18.248"
TV_PORT="9922"
TV_USER="prisoner"
KEY="$HOME/.ssh/lgtv/webos_rsa_nopass"
AGENT_PORT="9999"
SSH_OPTS="-i $KEY -o IdentitiesOnly=yes -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new"

AGENT_LOCAL="$HOME/.agents/skills/skills/beltzac-home-integration/piagent.js"

deploy() {
    echo "[PiAgent] Transferring agent to TV..."
    B64=$(base64 -w0 "$AGENT_LOCAL" 2>/dev/null || base64 "$AGENT_LOCAL" | tr -d '\n')
    
    ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP "
        python -c \"
import base64
data = base64.b64decode('$B64')
with open('/tmp/piagent.js', 'w') as f:
    f.write(data.decode())
print('OK:', len(data), 'bytes')
\"
    " 2>&1

    echo "[PiAgent] Starting agent..."
    ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP "
        kill \$(ps | grep 'node /tmp/piagent' | grep -v grep | awk '{print \$1}') 2>/dev/null
        sleep 1
        nohup node /tmp/piagent.js > /tmp/piagent.log 2>&1 &
        sleep 2
        ps | grep 'node /tmp/piagent' | grep -v grep
    " 2>&1

    echo "[PiAgent] Testing..."
    STATUS=$(ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP "curl -s --max-time 5 http://127.0.0.1:$AGENT_PORT/status" 2>/dev/null)
    if echo "$STATUS" | grep -q '"ok"'; then
        echo "[PiAgent] ✅ Agent running on TV port $AGENT_PORT"
        echo "  Volume: $(echo "$STATUS" | grep -o '"volume":[0-9]*')"
    else
        echo "[PiAgent] ❌ Agent not responding: $STATUS"
    fi
}

stop() {
    echo "[PiAgent] Stopping agent..."
    ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP "kill \$(ps | grep 'node /tmp/piagent' | grep -v grep | awk '{print \$1}') 2>/dev/null; echo 'Stopped'"
}

status() {
    echo "[PiAgent] Checking status..."
    ssh $SSH_OPTS -p $TV_PORT $TV_USER@$TV_IP "curl -s --max-time 5 http://127.0.0.1:$AGENT_PORT/status" 2>/dev/null
}

case "${1:-deploy}" in
    start|deploy) deploy ;;
    stop) stop ;;
    status) status ;;
    *) echo "Usage: $0 {start|stop|status}"; exit 1 ;;
esac
