# MAW Deploy Checklist

## Prerequisites

- [ ] Bun >= 1.x installed on target server
- [ ] PM2 installed globally (`npm i -g pm2`)
- [ ] tmux installed
- [ ] SSH access to target server configured

## Pre-deploy

- [ ] `bun install` dependencies are up to date
- [ ] `bun run build` succeeds (outputs `dist/maw`)
- [ ] `.env` created from `.env.example` with correct values
- [ ] `maw.config.json` configured in `~/.config/maw/` on target
- [ ] No secrets committed (check `.gitignore` covers `.env`, `*.pem`, `fleet/*.json`)

## PM2 Configuration (`ecosystem.config.cjs`)

| App | Entry | Purpose |
|-----|-------|---------|
| `maw` | `src/server.ts` | Main HTTP server (port `MAW_PORT`, default 3456) |
| `maw-boot` | `src/cli.ts wake all --resume` | One-shot fleet wake after server starts |
| `maw-broker` | `src/broker.ts` | MQTT broker process |

- [ ] Verify `interpreter` path matches Bun location on target (currently `/home/nat/.bun/bin/bun`)
- [ ] Adjust `MAW_HOST` / `MAW_PORT` env in ecosystem config if needed

## Deploy Steps

```bash
# 1. Pull latest code
git pull origin main

# 2. Install dependencies
bun install

# 3. Build
bun run build

# 4. Start / Restart with PM2
pm2 start ecosystem.config.cjs    # first time
pm2 restart maw maw-broker        # subsequent deploys

# Or use the deploy script:
bun run deploy
```

## Post-deploy

- [ ] `pm2 status` shows all apps online
- [ ] `curl http://localhost:3456/health` responds (or equivalent)
- [ ] `pm2 logs maw --lines 20` shows no errors
- [ ] Fleet agents resume correctly (`maw-boot` exits with code 0)
- [ ] MQTT broker accepts connections (if using federation)

## Rollback

```bash
git checkout <previous-commit>
bun install && bun run build
pm2 restart maw maw-broker
```

## Notes

- `bun run deploy` runs build + fleet sync + pm2 restart in one command
- Watch mode is enabled for `maw` in dev — disable `watch` in ecosystem config for production
- `maw-boot` has `autorestart: false` — it's a one-shot process, expected to exit after fleet wake
