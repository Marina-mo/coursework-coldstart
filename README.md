# Cold Start Research - Coursework Setup

This repository contains a local environment for cold start experiments in
serverless functions based on **Apache OpenWhisk standalone**.

The project is now documented for the target runtime used here:

- **Windows 10/11**
- **WSL2 + Ubuntu**
- **Docker Desktop with WSL integration**
- **Java 21**

`openwhisk-standalone.jar` runs as one JVM process on the WSL host, while
function containers are started through Docker via `/var/run/docker.sock`.

## Recommended environment

Use the instructions in [WINDOWS_SETUP.md](WINDOWS_SETUP.md) as the primary
setup guide. The repository assumes:

- WSL Ubuntu, not macOS
- regular Docker Desktop, not Colima
- x86_64/amd64 containers, without Apple Silicon emulation steps

## Requirements

- Java 21
- Docker Desktop with WSL integration enabled for your Ubuntu distro
- `wsk` CLI
- Python 3.10+
- `zip`, `curl`, `tar`

## Quick start on WSL Ubuntu

```bash
# 1. Verify Docker inside WSL
docker info
sudo ls -l /var/run/docker.sock

# 2. Start OpenWhisk standalone
./scripts/start_openwhisk.sh

# 3. Configure wsk once
~/bin/wsk property set \
    --apihost http://localhost:3233 \
    --auth "23bc46b1-71f6-4ed5-8c54-816aa4f8c502:123zO3xZCLrMN6v2BKK1dXYFpXlPkccOFqm12CdAsMgRU4VrNZ9lyGVCGuMDGIwP"

# 4. Build zip artifacts and custom images
./scripts/package_functions.sh

# 5. Push custom images to local registry
./scripts/push_images.sh

# 6. Deploy actions
IMG_PREFIX=localhost:5000/coldstart ./scripts/deploy_functions.sh

# 7. Smoke test
./scripts/invoke_test.sh
```

## Repository layout

```text
coursework-coldstart/
|-- functions/              # Functions used in experiments
|-- standalone/             # openwhisk-standalone.jar
|-- experiments/            # Experiment runners
|-- scripts/                # Start/stop/build/deploy helpers
`-- build/                  # Generated zip artifacts
```

## Functions

| Function       | Cold start | Exec   | Purpose |
|----------------|------------|--------|---------|
| `light`        | ~150 ms    | ~1 ms  | Baseline |
| `heavy-init`   | ~2-5 s     | ~10 ms | Expensive initialization |
| `cpu-burn`     | ~150 ms    | ~1 s   | Execution-heavy workload |
| `memory-heavy` | ~400 ms    | ~5 ms  | Memory pressure / eviction tests |
| `mixed`        | ~1-2 s     | ~100 ms| More realistic mixed workload |

## Operational notes

- OpenWhisk standalone requires **at least 128 MB** per action in this setup.
- Blackbox actions (`heavy-init`, `mixed`) must be pushed to a registry first,
  because standalone performs `docker pull` for custom images.
- The Docker socket used by OpenWhisk must be available at
  `/var/run/docker.sock`.
- On WSL + Docker Desktop, the start script forces standalone to use
  `localhost` for the API and `host.docker.internal` for container-to-host
  access, avoiding broken `172.17.0.1` auto-detection.

## Useful commands

```bash
# Follow OpenWhisk logs
tail -f /tmp/openwhisk-standalone.log

# Stop standalone
./scripts/stop_openwhisk.sh

# Restart standalone
./scripts/stop_openwhisk.sh
./scripts/start_openwhisk.sh

# Remove old function containers
docker ps -aq --filter "name=wsk0_" | xargs -r docker rm -f
```
