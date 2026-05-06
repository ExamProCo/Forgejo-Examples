# Ops Automation Spec — Forgejo on Hetzner CPX11

Automates three operational concerns via Ansible:
bootstrapping a fresh server, deploying the production stack, and running the dev stack locally.

## Target Environment

- **Provider:** Hetzner CPX11 (2 vCPU, 4 GB RAM, 40 GB NVMe)
- **OS:** Ubuntu 24.04 LTS
- **Container runtime:** Docker (Swarm mode for production)

---

## Files to Create

```
.
├── bin/
│   ├── bootstrap           # run bootstrap playbook against production server
│   ├── deploy              # run deploy playbook against production server
│   └── dev                 # run dev playbook against localhost
├── playbooks/
│   ├── bootstrap.yml       # provision fresh server: Docker + Swarm init
│   ├── deploy.yml          # deploy Docker Swarm stack to production
│   ├── dev.yml             # bring up docker-compose dev stack locally
│   └── vaults/
│       ├── prod.yml        # ansible-vault encrypted prod secrets
│       └── dev.yml         # ansible-vault encrypted dev secrets
├── inventory.ini           # Ansible host definitions
├── docker-compose.dev.yml  # local dev stack (rename from docker-compose.yml)
└── docker-compose.prod.yml # production Swarm stack
```

---

## Bin Scripts

All scripts are `chmod +x` bash scripts in `bin/`. They wrap `ansible-playbook` calls so
operators never need to remember flags.

### `bin/bootstrap`
```bash
#!/usr/bin/env bash
ansible-playbook -i inventory.ini playbooks/bootstrap.yml
```

### `bin/deploy`
```bash
#!/usr/bin/env bash
ansible-playbook -i inventory.ini playbooks/deploy.yml --ask-vault-pass
```

### `bin/dev`
```bash
#!/usr/bin/env bash
ansible-playbook playbooks/dev.yml --ask-vault-pass
```

---

## Inventory

`inventory.ini` maps the `vsc-server` host group to the Hetzner box:

```ini
[vsc-server]
<server-ip> ansible_user=root
```

---

## Playbooks

### `playbooks/bootstrap.yml`

Runs once against a fresh CPX11 to make it container-ready.

**Host group:** `vsc-server`  
**Privilege escalation:** `become: yes`

Tasks:
1. Install apt prerequisites (`ca-certificates`, `curl`, `python3-pip`, `python3-jsondiff`)
2. Add the official Docker GPG key to `/etc/apt/keyrings/docker.asc`
3. Add the Docker apt repository
4. Install Docker packages (`docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, `docker-compose-plugin`)
5. Create the `docker` group and add `ansible_user` to it
6. Reset SSH connection to pick up group membership
7. Verify Docker access (`docker info`)
8. Initialize Docker Swarm (`docker swarm init --advertise-addr <private_ip>`)
   - The server's private IP is read from `/etc/hosts` or passed as an extra var
   - `ignore_errors: yes` so re-running is idempotent if Swarm is already active

Reference: `hajimari/playbooks/bootstrap.yml` (same pattern, minus AWS CLI)

---

### `playbooks/deploy.yml`

Deploys the production Docker Swarm stack. Runs against `vsc-server`.

**Host group:** `vsc-server`  
**Privilege escalation:** `become: yes`  
**Secrets:** loaded from `playbooks/vaults/prod.yml`

Variables:
```yaml
stack_name: vsc
compose_file: ./../docker-compose.prod.yml
```

Tasks:
1. Assert Swarm is initialized (`docker info --format '{{.Swarm.LocalNodeState}}'`)
2. Copy `docker-compose.prod.yml` to `/tmp/docker-compose.prod.yml` on the remote
3. Deploy the stack via `docker_stack` module with all env vars from the vault injected
4. Print `docker service ls` and `docker stack ps` output for verification

Secrets passed as environment to `docker_stack`:
- `POSTGRES_PASSWORD`
- `FORGEJO_DOMAIN`
- `FORGEJO_SECRET_KEY`
- `FORGEJO_INTERNAL_TOKEN`
- `FORGEJO_RUNNER_REGISTRATION_TOKEN`

Reference: `hajimari/playbooks/deploy.yml`

---

### `playbooks/dev.yml`

Brings up the local dev stack. Runs against `localhost` (no SSH needed).

**Host group:** `localhost`  
**Connection:** `local`  
**Secrets:** loaded from `playbooks/vaults/dev.yml`

Variables:
```yaml
project_dir: "{{ playbook_dir }}/.."
compose_files:
  - docker-compose.dev.yml
```

Tasks:
1. Bring up all services via `community.docker.docker_compose_v2`
   - `state: present`
   - `build: policy` (rebuild only when source changes)
   - `pull: missing`
   - `remove_orphans: true`

Secrets passed as environment:
- `POSTGRES_PASSWORD`
- `FORGEJO_DOMAIN`
- `FORGEJO_SECRET_KEY`
- `FORGEJO_INTERNAL_TOKEN`
- `FORGEJO_RUNNER_REGISTRATION_TOKEN`

Reference: `hajimari/playbooks/dev.yml`

---

## Docker Compose Files

### `docker-compose.dev.yml`

Rename the existing `docker-compose.yml`. No changes needed — it already works for local dev.
All four services (`forgejo`, `postgres`, `redis`, `forgejo-runner`) run on a single bridge network.
Ports 80 and 222 are published to the host.

### `docker-compose.prod.yml`

Same services as dev but configured for Docker Swarm:

- Top-level `version` field removed (not needed with modern Docker)
- Each service gets a `deploy:` block:
  ```yaml
  deploy:
    replicas: 1
    restart_policy:
      condition: on-failure
  ```
- Named volumes and the `forgejo` network remain the same
- Secrets/env values are injected from the Swarm environment (set by the deploy playbook)

---

## Vault Files

Encrypted with `ansible-vault encrypt`. Never committed in plaintext.

**`playbooks/vaults/prod.yml`**
```yaml
POSTGRES_PASSWORD: ""
FORGEJO_DOMAIN: ""
FORGEJO_SECRET_KEY: ""
FORGEJO_INTERNAL_TOKEN: ""
FORGEJO_RUNNER_REGISTRATION_TOKEN: ""
```

**`playbooks/vaults/dev.yml`**  
Same keys, dev values (can use weaker secrets locally).

Create with:
```bash
ansible-vault create playbooks/vaults/prod.yml
ansible-vault create playbooks/vaults/dev.yml
```

---

## Implementation Order

1. Rename `docker-compose.yml` → `docker-compose.dev.yml`
2. Create `docker-compose.prod.yml`
3. Create `inventory.ini`
4. Create vault files
5. Write `playbooks/bootstrap.yml`
6. Write `playbooks/deploy.yml`
7. Write `playbooks/dev.yml`
8. Create `bin/` scripts and `chmod +x` each one

---

## Usage

```bash
# First time: provision a fresh server
bin/bootstrap

# Deploy or redeploy production
bin/deploy

# Run local dev stack
bin/dev
```
