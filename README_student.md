# Student Notes — Changes Added to the Project

This file describes the changes I added/modified to make the project fully functional, reproducible, and compliant with the deliverables.  
Final validation is performed with **`make test`** and all tests pass.

---

## 1) Docker Compose orchestration

### Added/verified services in `docker-compose.yml`
- **nginx**: HTTPS gateway + reverse proxy (ports **80** and **443**).
- **api-v1 replicas**: `api-v1-1`, `api-v1-2`, `api-v1-3` to be load balanced behind nginx.
- **api-v2**: debug / A-B testing version of the API.
- **monitoring stack**:
  - `nginx_exporter` (Prometheus exporter for Nginx stub_status)
  - `prometheus`
  - `grafana`

### Model mount
- Mounted `./model/model.joblib` read-only into each API container at `/app/model.joblib`.

---

## 2) Nginx gateway configuration (`deployments/nginx/nginx.conf`)

### Implemented features
- **HTTPS** termination on port 443 using:
  - `/etc/nginx/certs/nginx.crt`
  - `/etc/nginx/certs/nginx.key`
- **HTTP → HTTPS redirect** on port 80.
- **Basic Authentication** on `/predict` using `.htpasswd`.
- **Rate limiting** with `limit_req_zone` and `limit_req`.
- **Nginx stub_status endpoint** at `/nginx_status` for monitoring.

### A/B routing (v1 vs v2)
- Traffic is routed depending on the header:
  - default → API v1 load-balanced upstream
  - `X-Experiment-Group: debug` → API v2 upstream

### Important fix: stable proxy routing with variable backend
I changed the routing logic so it works reliably in Docker/WSL environments:

**Before:** the `$backend` variable contained `http://api_v1` / `http://api_v2`.

**After:**
- `$backend` contains only the upstream name (`api_v1` or `api_v2`)
- `proxy_pass` is done as: `proxy_pass http://$backend;`
- Added Docker DNS resolver:
  - `resolver 127.0.0.11 ipv6=off;`

This fix removed intermittent **502/503** errors when proxying.

### Upstream definitions
- `upstream api_v1` points to:
  - `api-v1-1:8000`
  - `api-v1-2:8000`
  - `api-v1-3:8000`
- `upstream api_v2` points to:
  - `api-v2:8000`

---

## 3) Monitoring setup

### Nginx Exporter
- Configured to scrape `http://nginx/nginx_status` and expose metrics on port **9113**.

### Prometheus config (`deployments/prometheus/prometheus.yml`)
- Fixed Prometheus YAML format (top-level keys must start at column 1).
- Prometheus scrapes the exporter:
  - target: `nginx_exporter:9113`

### Grafana
- Runs on port **3000**
- Default login (as defined in docker-compose):
  - user: `admin`
  - password: `admin`

---

## 4) Makefile automation

### Added required targets
To match the evaluator’s workflow, the Makefile provides:

- `make start-project`  
  Starts the full stack with Docker Compose and prints URLs.

- `make stop-project`  
  Stops the stack.

- `make test`  
  Runs the full automated test suite:
  - `bash tests/run_tests.sh`

This ensures the evaluator can run **only** `make test` and get a full validation.

---

## 5) Automated testing (`tests/run_tests.sh`)

### Reliability improvements: readiness checks (important)
I added wait loops at the beginning of the test script to avoid flaky failures when containers are still booting:

- Wait for Prometheus: `http://localhost:9090/-/ready` returns **200**
- Wait for Grafana: `http://localhost:3000/api/health` returns **200**
- Wait for Nginx gateway: `https://localhost/predict` returns **401** or **200**

This prevents early false failures (e.g., 502 from nginx or connection errors from Grafana).

### Rate limiting test made deterministic
The original rate-limit verification was flaky because Nginx `limit_req` can return **503** during bursts (especially with `nodelay`).

Updated logic:
- Confirms that rate limiting **triggered** (at least one **503** or **429** during the burst)
- Confirms the service **recovers** and returns **200** after a short cooldown/retry loop

This makes the test stable across machines and environments (Windows/WSL/Linux).

---

## 6) How to run (for evaluator)

From the repository root:

```bash
make start-project
make test
make stop-project
```

Useful URLs:
- Nginx HTTPS gateway: https://localhost
- Prometheus: http://localhost:9090
- Grafana: http://localhost:3000 (admin/admin)

---