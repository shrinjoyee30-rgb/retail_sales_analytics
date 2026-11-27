.PHONY: install all build publish test test-pg serve clean

install:
	pip install -r requirements.txt

all:
	python -m retailbi all

build:
	python -m retailbi build

publish:
	python -m retailbi publish

test:
	pytest -q

# requires a local PostgreSQL: createdb retail
test-pg:
	RETAIL_PG_DSN=postgresql://localhost/retail pytest -q

serve:
	@echo "Dashboard → http://localhost:8000"
	python -m http.server 8000 -d dashboard

clean:
	rm -f data/warehouse.duckdb data/raw/*.csv data/exports/powerbi/*.csv data/exports/dashboard.json
