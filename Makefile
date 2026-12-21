.PHONY: setup data build test lint fix docs export clean all

setup:            ## Install runtime and dev dependencies
	pip install -r requirements-dev.txt

data:             ## Generate synthetic exports and load them into the raw schema
	python scripts/generate_data.py
	python scripts/load_raw.py

build:            ## Run snapshots, models and all tests
	dbt build --profiles-dir .

test:             ## Run data tests and unit tests only
	dbt test --profiles-dir .

lint:             ## Check SQL style
	sqlfluff lint models tests analyses

fix:              ## Fix SQL style
	sqlfluff fix models tests analyses

docs:             ## Build and serve the dbt docs site
	dbt docs generate --profiles-dir .
	dbt docs serve --profiles-dir .

export:           ## Write marts to CSV for Power BI
	python scripts/export_for_powerbi.py

clean:
	dbt clean --profiles-dir .
	rm -f warehouse.duckdb

all: data build export
