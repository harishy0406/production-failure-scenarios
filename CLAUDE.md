# Production Failure Scenarios - Development Workflow Guide

This document provides comprehensive instructions for developing new failure scenarios in this repository. Follow this workflow exactly for every new scenario.

---

## Repository Structure Overview

```
production-failure-scenarios/
├── .github/                    # GitHub workflows, PR templates
├── cloud-infrastructure/       # Cloud/Infrastructure failure scenarios
│   ├── docker-container-crash-loop/
│   ├── k8s-pod-crash-loop/
│   ├── s3-object-deletion/
│   ├── pv-detachment/
│   └── vm-node-termination/    # ← Latest example
├── database-failures/
├── network-failures/
├── server-failures/
├── application-failures/
├── security-incidents/
├── monitoring-and-alerting/
├── shared-tools/
├── templates/
│   └── scenario-template.md    # Use this as reference
├── docs/
│   ├── contribution-guide.md
│   └── documentation-guide.md
├── README.md
└── LICENSE
```

---

## Scenario Directory Structure (MANDATORY)

Every scenario MUST follow this exact structure:

```
<category>/<scenario-name>/
├── README.md                   # Catalog entry (same as scenario.md)
├── scenario.md                 # Full scenario documentation
├── 01-simulation/
│   ├── docker-compose.yml      # Sandbox environment (LocalStack, kind, etc.)
│   ├── setup.sh                # Start sandbox, configure environment
│   ├── deploy-workload.sh      # Deploy test workloads (optional but recommended)
│   ├── reproduce-failure.sh    # Inject the failure
│   └── teardown.sh             # Cleanup everything
├── 02-root-cause-analysis/
│   └── analysis.md             # Incident timeline, root cause, evidence, corrective actions
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md          # Step-by-step manual recovery (multiple scenarios)
│   ├── automated-recovery/
│   │   └── recover_*.py        # Automated recovery script (Python, idempotent, --dry-run support)
│   └── scripts/
│       ├── *.sh                # Helper scripts for manual operations
├── 04-testing/
│   ├── test-cases.md           # Test cases (minimum 5)
│   └── validation.sh           # Automated validation script (exits 0 on success)
└── 05-prevention/
    └── preventive-measures.md  # Prevention measures with code examples (minimum 8)
```

---

## 5-Commit Workflow Per Scenario

**CRITICAL**: Every scenario requires exactly 5 commits in this order:

### Commit 1: Documentation & RCA
```bash
git add <category>/<scenario>/scenario.md <category>/<scenario>/README.md <category>/<scenario>/02-root-cause-analysis/analysis.md
git commit -m "feat(<category>): add documentation and RCA for <scenario>

- Add scenario.md with summary, metadata, quick start, impact, recovery approaches, prevention
- Add README.md with same content for catalog indexing
- Add 02-root-cause-analysis/analysis.md with incident timeline, root cause, evidence, corrective actions

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

### Commit 2: Simulation Environment
```bash
git add <category>/<scenario>/01-simulation/
git commit -m "feat(<category>): add simulation environment and failure injection

- Add 01-simulation/docker-compose.yml with sandbox services (LocalStack, kind, etc.)
- Add 01-simulation/setup.sh to start sandbox and configure environment
- Add 01-simulation/deploy-workload.sh to deploy test workloads (if applicable)
- Add 01-simulation/reproduce-failure.sh to inject the failure
- Add 01-simulation/teardown.sh for cleanup

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

### Commit 3: Recovery Solutions
```bash
git add <category>/<scenario>/03-solutions/
git commit -m "feat(<category>): implement manual and automated recovery solutions

- Add 03-solutions/manual-recovery/runbook.md with multiple recovery scenarios
- Add 03-solutions/automated-recovery/recover_<scenario>.py with detection, recovery, verification
- Add 03-solutions/scripts/*.sh for manual helper operations
- All scripts must support --dry-run and be idempotent

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

### Commit 4: Testing & Prevention
```bash
git add <category>/<scenario>/04-testing/ <category>/<scenario>/05-prevention/
git commit -m "test(<category>): add validation suite and prevention guardrails

- Add 04-testing/test-cases.md with minimum 5 test cases covering all scenarios
- Add 04-testing/validation.sh verifying service health, data integrity, config correctness
- Add 05-prevention/preventive-measures.md with minimum 8 measures with code examples

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

### Commit 5: Catalog Index Update
```bash
git add <category>/README.md
git commit -m "docs(<category>): update catalog index for <scenario>

- Add <scenario> to Scenario Index table in <category>/README.md

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

---

## Complete End-to-End Workflow

### Step 1: Choose Category & Scenario Name

**Categories available:**
- `cloud-infrastructure` - Docker, Kubernetes, AWS, GCP, Azure failures
- `database-failures` - PostgreSQL, MySQL, MongoDB, Redis failures
- `network-failures` - DNS, TLS, load balancer, connectivity failures
- `server-failures` - Disk, OOM, CPU, kernel failures
- `application-failures` - Timeouts, crash loops, dependency failures
- `security-incidents` - Credential leaks, unauthorized access, compliance
- `monitoring-and-alerting` - Alertmanager, Prometheus, logging failures

**Naming convention:** `kebab-case` (e.g., `vm-node-termination`, `dns-resolution-failure`)

### Step 2: Create Branch & Directory Structure

```bash
# Ensure on dev branch and up to date
git checkout dev
git pull origin dev

# Create feature branch
git checkout -b feature/<category>-<scenario-name>

# Create directory structure
mkdir -p <category>/<scenario-name>/{01-simulation,02-root-cause-analysis,03-solutions/{manual-recovery,automated-recovery,scripts},04-testing,05-prevention}
```

### Step 3: Write All Files (Follow Templates)

**Reference files to copy patterns from:**
- `templates/scenario-template.md` - Scenario structure
- `cloud-infrastructure/vm-node-termination/` - Complete working example
- `cloud-infrastructure/s3-object-deletion/` - Another complete example

**Key requirements for each file:**

#### scenario.md & README.md (identical content)
- Front matter with: title, category, severity, technologies, difficulty, estimated_time, status
- Sections: Summary, Metadata, Quick Start, Incident Impact, Recovery Approaches, Prevention

#### 01-simulation/docker-compose.yml
- Use pinned image versions (e.g., `localstack/localstack:3.5`, `kindest/node:v1.28.0`)
- Healthchecks for all services
- Named volumes for persistence
- Service dependencies with `depends_on` and `condition`

#### 01-simulation/setup.sh
- `set -euo pipefail`
- Start services with `docker compose up -d`
- Wait for health checks with timeout loops
- Configure environment (labels, namespaces, etc.)
- Output clear status messages

#### 01-simulation/reproduce-failure.sh
- Clear comments explaining what failure is being simulated
- Use the sandbox environment (LocalStack endpoint, kind cluster)
- Show before/after state
- Exit with clear success/failure message

#### 01-simulation/teardown.sh
- `docker compose down -v`
- Clean up any leftover containers/volumes
- Remove temp files

#### 02-root-cause-analysis/analysis.md
- Incident timeline table (Time | Event)
- Root Cause section (Primary + Contributing Factors)
- Evidence section (code blocks with actual commands/output)
- Corrective Actions Taken (Immediate, Short-term, Long-term)

#### 03-solutions/manual-recovery/runbook.md
- Prerequisites section
- Multiple scenarios (A, B, C, D) with clear headers
- Step-by-step commands with explanations
- Post-recovery actions

#### 03-solutions/automated-recovery/recover_*.py
- Shebang: `#!/usr/bin/env python3`
- argparse with `--dry-run` and `--force` flags
- Dataclasses for structured data
- Functions: detect, plan, execute, verify
- Clear logging output
- Exit codes: 0 = success, 1 = partial/failed

#### 03-solutions/scripts/*.sh
- `set -euo pipefail`
- Usage message if args missing
- `--dry-run` support
- Clear step-by-step output

#### 04-testing/test-cases.md
- Minimum 5 test cases
- Each: Setup, Steps, Expected
- Cover: happy path, edge cases, prevention validation

#### 04-testing/validation.sh
- `set -euo pipefail`
- Numbered steps with PASS/FAIL output
- Exit 1 on any failure
- Final summary

#### 05-prevention/preventive-measures.md
- Minimum 8 measures
- Each: Why, Implementation (code), Verification
- Summary checklist table with Priority/Effort/Implemented columns

### Step 4: Make Scripts Executable

```bash
chmod +x <category>/<scenario-name>/01-simulation/*.sh
chmod +x <category>/<scenario-name>/03-solutions/automated-recovery/*.py
chmod +x <category>/<scenario-name>/03-solutions/scripts/*.sh
chmod +x <category>/<scenario-name>/04-testing/*.sh
```

### Step 5: Execute 5 Commits (in order)

Follow the exact commit messages from the "5-Commit Workflow" section above.

### Step 6: Push Feature Branch

```bash
git push origin feature/<category>-<scenario-name>
```

### Step 7: Create Pull Request

```bash
gh pr create \
  --title "<type>(<category>): <description>" \
  --body "$(cat <<'EOF'
## Summary
Brief description of the scenario added.

### Scenario Details
- **Category**: <category>
- **Severity**: <P0|P1|P2>
- **Technologies**: <comma-separated>
- **Difficulty**: <Beginner|Intermediate|Advanced>
- **Estimated Time**: <X minutes>

### Changes Included
1. **Documentation & RCA** (3 files): ...
2. **Simulation Environment** (5 files): ...
3. **Recovery Solutions** (4 files): ...
4. **Testing & Prevention** (3 files): ...
5. **Catalog Index Update** (1 file): ...

### Testing
All scripts executable. End-to-end test:
\`\`\`bash
./01-simulation/setup.sh
./01-simulation/deploy-workload.sh  # if exists
./01-simulation/reproduce-failure.sh
python3 03-solutions/automated-recovery/recover_*.py --force
./04-testing/validation.sh
./01-simulation/teardown.sh
\`\`\`
EOF
)" \
  --base main \
  --head feature/<category>-<scenario-name>
```

**PR Title Convention:**
- `feat(<category>): add <scenario-name> scenario` - New scenario
- `fix(<category>): <description>` - Bug fixes
- `docs(<category>): <description>` - Documentation only
- `test(<category>): <description>` - Test additions

### Step 8: Merge PR

```bash
# Option 1: Merge via CLI (squash and merge recommended)
gh pr merge <pr-number> --squash --delete-branch

# Option 2: Merge via GitHub UI
# Go to PR page → "Squash and merge" → Confirm

# Option 3: Manual merge (if needed)
git checkout main
git pull origin main
git merge --squash feature/<category>-<scenario-name>
git commit -m "feat(<category>): add <scenario-name> scenario

<summary of changes>

Co-Authored-By: Claude Code <noreply@anthropic.com>"
git push origin main
git branch -d feature/<category>-<scenario-name>
```

### Step 9: Verify on Main

```bash
git checkout main
git pull origin main
# Verify files exist
ls -la <category>/<scenario-name>/
# Verify catalog index updated
grep "<scenario-name>" <category>/README.md
```

---

## Quality Standards (Definition of Done)

Every scenario MUST meet ALL criteria:

1. **Isolated & Safe**: Simulations run in Docker/kind only, never touch host
2. **Reproducible in Minutes**: 2-3 commands to reproduce
3. **Thorough RCA**: Observable evidence (logs, errors, metrics)
4. **Multiple Recovery Paths**: Manual runbook + automated script
5. **Idempotent Automation**: Safe to re-run, `--dry-run` support
6. **Integrity Validation**: Validation script asserts health + data consistency
7. **Prevention & Detection**: 8+ measures with code, monitoring alerts
8. **Clean Code**: ShellCheck (bash), Ruff (Python) - no warnings

---

## Linting Requirements

### Bash Scripts (ShellCheck)
```bash
# Install
# Windows: scoop install shellcheck
# Mac: brew install shellcheck
# Linux: apt-get install shellcheck

# Run on all scripts
shellcheck <category>/<scenario>/**/*.sh
```

**Common fixes:**
- `SC2337`: Use `find ... -exec` or `while read` instead of `$(command)`
- `SC2115`: Use `rm -rf` directly, not `rm -rf "$(dir)"`
- Quote all variables: `"$VAR"` not `$VAR`
- Use `local` for function variables

### Python Scripts (Ruff)
```bash
# Install
pip install ruff

# Run
ruff check <category>/<scenario>/**/*.py
ruff format <category>/<scenario>/**/*.py
```

---

## Common Patterns Reference

### LocalStack Service Simulation
```yaml
# docker-compose.yml
services:
  localstack:
    image: localstack/localstack:3.5
    ports: ["4566:4566"]
    environment:
      - SERVICES=s3,ec2,dynamodb
      - DEFAULT_REGION=us-east-1
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:4566/_localstack/health"]
```

### Kind Cluster with Workers
```yaml
services:
  kind-control:
    image: kindest/node:v1.28.0
    privileged: true
  kind-worker-1:
    image: kindest/node:v1.28.0
    privileged: true
    depends_on: [kind-control]
```

### AWS CLI with LocalStack
```bash
ENDPOINT="--endpoint-url=http://localhost:4566"
aws $ENDPOINT s3 mb s3://bucket-name
aws $ENDPOINT ec2 describe-instances
```

### Kubectl via Docker Exec
```bash
docker exec kind-control kubectl get pods -n namespace
docker exec -i kind-control kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
...
EOF
```

### Python Subprocess Pattern
```python
def run_cmd(cmd: list, capture=True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=capture, text=True, check=False)

def run_json(cmd: list) -> dict:
    result = run_cmd(cmd + ["-o", "json"])
    if result.returncode != 0:
        raise RuntimeError(result.stderr)
    return json.loads(result.stdout)
```

---

## Example: Creating a New Scenario (Checklist)

```bash
# 1. Setup
git checkout dev && git pull origin dev
git checkout -b feature/cloud-infrastructure/ebs-volume-stuck

# 2. Create structure
mkdir -p cloud-infrastructure/ebs-volume-stuck/{01-simulation,02-root-cause-analysis,03-solutions/{manual-recovery,automated-recovery,scripts},04-testing,05-prevention}

# 3. Write files (use vm-node-termination as reference)
# ... create all 16 files ...

# 4. Make executable
chmod +x cloud-infrastructure/ebs-volume-stuck/01-simulation/*.sh
chmod +x cloud-infrastructure/ebs-volume-stuck/03-solutions/automated-recovery/*.py
chmod +x cloud-infrastructure/ebs-volume-stuck/03-solutions/scripts/*.sh
chmod +x cloud-infrastructure/ebs-volume-stuck/04-testing/*.sh

# 5. Lint
shellcheck cloud-infrastructure/ebs-volume-stuck/**/*.sh
ruff check cloud-infrastructure/ebs-volume-stuck/**/*.py

# 6. Commit 1: Docs & RCA
git add cloud-infrastructure/ebs-volume-stuck/scenario.md cloud-infrastructure/ebs-volume-stuck/README.md cloud-infrastructure/ebs-volume-stuck/02-root-cause-analysis/analysis.md
git commit -m "feat(cloud-infrastructure): add documentation and RCA for ebs-volume-stuck

- Add scenario.md with summary, metadata, quick start, impact, recovery approaches, prevention
- Add README.md with same content for catalog indexing
- Add 02-root-cause-analysis/analysis.md with incident timeline, root cause, evidence, corrective actions

Co-Authored-By: Claude Code <noreply@anthropic.com>"

# 7. Commit 2: Simulation
git add cloud-infrastructure/ebs-volume-stuck/01-simulation/
git commit -m "feat(cloud-infrastructure): add simulation environment and failure injection

- Add 01-simulation/docker-compose.yml with LocalStack EC2 and kind cluster
- Add 01-simulation/setup.sh to start sandbox and configure environment
- Add 01-simulation/deploy-workload.sh to deploy test workloads
- Add 01-simulation/reproduce-failure.sh to simulate stuck EBS volume attachment
- Add 01-simulation/teardown.sh for cleanup

Co-Authored-By: Claude Code <noreply@anthropic.com>"

# 8. Commit 3: Recovery
git add cloud-infrastructure/ebs-volume-stuck/03-solutions/
git commit -m "feat(cloud-infrastructure): implement manual and automated recovery solutions

- Add 03-solutions/manual-recovery/runbook.md with 4 scenarios
- Add 03-solutions/automated-recovery/recover_ebs_volume.py with detection, force-detach, verification
- Add 03-solutions/scripts/force_detach_volume.sh for manual operations

Co-Authored-By: Claude Code <noreply@anthropic.com>"

# 9. Commit 4: Testing & Prevention
git add cloud-infrastructure/ebs-volume-stuck/04-testing/ cloud-infrastructure/ebs-volume-stuck/05-prevention/
git commit -m "test(cloud-infrastructure): add validation suite and prevention guardrails

- Add 04-testing/test-cases.md with 6 test cases
- Add 04-testing/validation.sh verifying volume attachment, pod health, data integrity
- Add 05-prevention/preventive-measures.md with 8 measures

Co-Authored-By: Claude Code <noreply@anthropic.com>"

# 10. Commit 5: Catalog
git add cloud-infrastructure/README.md
git commit -m "docs(cloud-infrastructure): update catalog index for ebs-volume-stuck

- Add EBS Volume Stuck Attachment scenario to Scenario Index table

Co-Authored-By: Claude Code <noreply@anthropic.com>"

# 11. Push & PR
git push origin feature/cloud-infrastructure/ebs-volume-stuck
gh pr create --title "feat(cloud-infrastructure): add ebs-volume-stuck scenario" --body "..." --base main --head feature/cloud-infrastructure/ebs-volume-stuck

# 12. Merge
gh pr merge <num> --squash --delete-branch
```

---

## Quick Commands Reference

```bash
# View scenario structure
tree cloud-infrastructure/vm-node-termination/

# Run full validation locally
cd cloud-infrastructure/vm-node-termination
./01-simulation/setup.sh
./01-simulation/deploy-workload.sh
./01-simulation/reproduce-failure.sh
python3 03-solutions/automated-recovery/recover_node_termination.py --force
./04-testing/validation.sh
./01-simulation/teardown.sh

# Lint all scenarios
find . -name "*.sh" -path "*/cloud-infrastructure/*" | xargs shellcheck
find . -name "*.py" -path "*/cloud-infrastructure/*" | xargs ruff check

# Check git status
git status
git log --oneline -10

# View PRs
gh pr list
```

---

## Important Reminders

1. **Never commit to main directly** - Always use feature branch → PR → merge
2. **Always 5 commits per scenario** - No more, no less, in exact order
3. **Co-Authored-By required** - Every commit must include this line
4. **Scripts must be executable** - `chmod +x` before commit
5. **Validation must pass** - Test end-to-end before PR
6. **Catalog index updated** - Commit 5 updates `<category>/README.md`
7. **Follow existing patterns** - Copy from `vm-node-termination` or `s3-object-deletion`
8. **No hardcoded secrets** - Use placeholders, `.env.example` if needed