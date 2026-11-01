.PHONY: up down logs reset sync
.env:
	cp .env.example .env

sync:
	./scripts/sync-repos.sh

up: .env sync
	docker compose up --build -d

down:
	docker compose down

logs:
	docker compose logs -f

# Efface la base (rejoue l'init SQL)
reset:
	docker compose down -v
