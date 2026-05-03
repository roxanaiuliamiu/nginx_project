.PHONY: start-project stop-project test test-api logs ps run-project

run-project:
	# run project
	@echo "Grafana UI: http://localhost:3000"

start-project:
	docker compose up --build -d
	@echo "Nginx (HTTPS): https://localhost"
	@echo "Prometheus:    http://localhost:9090"
	@echo "Grafana:       http://localhost:3000 (admin/admin)"

stop-project:
	docker compose down

ps:
	docker compose ps

logs:
	docker compose logs --tail=100

# Quick API check
test-api:
	curl -X POST "https://localhost/predict" \
		-H "Content-Type: application/json" \
		-d '{"sentence":"Oh yeah, that was soooo cool!"}' \
		--user admin:admin \
		--cacert ./deployments/nginx/certs/nginx.crt

# IMPORTANT: this is what the evaluator will run
test:
	@echo "Waiting for Grafana..."
	@for i in $$(seq 1 60); do \
	  code=$$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/api/health || true); \
	  if [ "$$code" = "200" ]; then echo "Grafana ready."; break; fi; \
	  sleep 1; \
	done
	@bash tests/run_tests.sh