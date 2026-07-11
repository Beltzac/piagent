# PiAgent — webOS TV Remote Control via HTTP API

App + JS service for **LG webOS 4.x TV** (tested on 55SM8600PSA, 2019) that exposes an HTTP API for remote control: volume, app launching, input switching, media playback, notifications, and more.

## What it does

| Endpoint | Function |
|---|---|
| `GET /audio/volume` | Read current volume |
| `POST /audio/setVolume` | Set volume `{"volume": 25}` |
| `GET /volume/up` | Volume +5 |
| `GET /volume/down` | Volume -5 |
| `POST /app/launch` | Launch app `{"id":"youtube.leanback.v4"}` |
| `GET /app/list` | List installed dev apps |
| `POST /app/close` | Close app |
| `GET /tv/inputs` | List all HDMI/AV inputs |
| `POST /tv/switch` | Switch input |
| `POST /notification` | Show toast on TV `{"message":"Hello"}` |
| `POST /media/play` | Media play |
| `POST /media/pause` | Media pause |
| `POST /media/stop` | Media stop |
| `POST /call/{SERVICE}/{METHOD}` | Raw Luna bus call |
| `GET /status` | Health check |

## Architecture

```
Pi/Phone ←→ HTTP :9999 ←→ Node.js service ←→ Luna Private Bus ←→ TV system
```

- **webOS app** (`type: "web"`) with embedded **JS service** (`com.pi.agent.service`)
- Service runs HTTP server on port 9999 (accessible on LAN: `http://TV_IP:9999`)
- Uses Luna private bus for full API access (volume, inputs, media, notifications)
- **Activity Manager** keeps service alive (restarts every 5 min + persists across reboots)
- **Standalone fallback**: `deploy_agent.sh` runs a plain Node.js script via SSH that stays alive indefinitely (no idle timeout)

## Deploy

### Prerequisites
- LG TV with **Developer Mode** enabled (Content Store → "Developer Mode" app)
- **Key Server** ON (shows passphrase on TV screen)
- PC with **@webos-tools/cli** (`npm install -g @webos-tools/cli`)

### Install as webOS app (recommended)

```bash
# 1. Package (on PC: Windows/Linux/macOS)
cd piagent
ares-package src/app src/services/com.pi.agent.service -o .

# 2. Copy to TV
scp -P 9922 -i ~/.ssh/webos_rsa_nopass \
  com.pi.agent_1.0.0_all.ipk \
  prisoner@TV_IP:/media/developer/temp/pi.ipk

# 3. Install
ssh -p 9922 -i ~/.ssh/webos_rsa_nopass prisoner@TV_IP \
  '/usr/bin/luna-send-pub -i luna://com.webos.appInstallService/dev/install \
   {"id":"com.pi.agent","ipkUrl":"/media/developer/temp/pi.ipk","subscribe":true}'

# 4. Start service + create persistent activity
ssh -p 9922 -i ~/.ssh/webos_rsa_nopass prisoner@TV_IP \
  '/usr/bin/luna-send-pub -n 1 luna://com.pi.agent.service/start {}'
ssh -p 9922 -i ~/.ssh/webos_rsa_nopass prisoner@TV_IP \
  '/usr/bin/luna-send-pub -n 1 luna://com.pi.agent.service/setup {}'

# 5. Test
curl http://TV_IP:9999/status
curl http://TV_IP:9999/audio/volume
```

### Install as standalone script (no idle timeout, survives forever)

```bash
# Copy and run standalone agent (runs in prisoner SSH session, uses luna-send-pub)
./deploy/deploy_agent.sh start
```

## SSH Setup (one-time)

```bash
# 1. Download encrypted RSA key from TV's Key Server (port 9991)
curl http://TV_IP:9991/webos_rsa -o webos_rsa

# 2. Decrypt with passphrase shown on TV screen
ssh-keygen -p -P 'PASSPHRASE' -N '' -f webos_rsa

# 3. Connect as prisoner (NOT root!)
ssh -i webos_rsa \
  -o IdentitiesOnly=yes \
  -o HostKeyAlgorithms=+ssh-rsa \
  -o PubkeyAcceptedAlgorithms=+ssh-rsa \
  -p 9922 prisoner@TV_IP
```

## Limitations

- **Dev Mode expires**: Developer Mode has a time limit (typically 50 hours of TV uptime). When it expires, the app is removed. Re-enable Dev Mode and reinstall.
- **Service idle timeout**: The webOS JS service framework kills idle processes after ~5 seconds. Activity Manager restarts it every 5 minutes. For 24/7 operation without gaps, use the standalone script instead.
- **Public vs Private bus**: The `ares.webos.cli` permission group (available to dev apps) gives access to `dev/listApps`, `dev/closeByAppId`, `dev/install`, but NOT to all system-level methods.
- **Root not available**: `prisoner` user only. No root SSH without rooting the TV.

## Files

```
src/
  app/                  # webOS web app (minimal HTML shell)
  services/
    com.pi.agent.service/
      services.json     # Luna service definition
      package.json      # Node.js package
      service.js        # Main service code
deploy/
  deploy_agent.sh       # Standalone agent deploy script
  piagent_standalone.js # Standalone agent (no idle timeout)
  com.pi.agent_*.ipk    # Pre-built IPK (from ares-package)
  *.ps1                 # Windows helper scripts
keys/
  webos_rsa             # Encrypted RSA key (from TV)
  webos_rsa_nopass      # Decrypted RSA key
```

## Luna Bus Discovery

Key files on the TV:
```
/usr/share/luna-service2/
  api-permissions.d/    # What methods each permission group can call
  client-permissions.d/ # What permissions each service/client has
  manifests.d/          # Service manifests
  roles.d/              # Role definitions
  devmode_certificate.json  # Dev mode permission groups

/var/run/luna-service2/
  com.palm.hub          # Luna bus Unix socket
```

The `luna-send-pub` CLI (without `-a` flag) gets `ares.webos.cli` + `public` permissions via wildcard match on `com.webos.lunasendpub-*`.
