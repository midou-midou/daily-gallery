SHELL := /bin/bash
# Volta's globally installed pnpm can carry its own Node version.
PNPM ?= $(if $(shell command -v volta),volta run --node $(shell cat .node-version) pnpm,pnpm)
NODE ?= node
PACKAGE ?=
SCOPE := $(if $(PACKAGE),--package=$(PACKAGE),)

.PHONY: help bootstrap check-tools format-check analyze test test-race test-integration build build-ios build-android apk-debug \
	run-ios run-android dev-api migrate fixtures gateway-check registration-e2e test-build services-up services-down db-reset clean verify-workspace \
	image-build container-smoke

help:
	@echo "Daily Gallery - repository entry points"
	@echo ""
	@echo "  make bootstrap         Install pinned toolchain deps (fails on version mismatch)"
	@echo "  make check-tools       Verify Node/Flutter/Dart/Go/pnpm versions only"
	@echo "  make format-check      gofmt / dart format --set-exit-if-changed for every unit"
	@echo "  make analyze           static analysis for every unit (go vet / dart analyze)"
	@echo "  make test              unit/widget tests for every unit"
	@echo "  make test-race         Go race detector (requires PACKAGE=api)"
	@echo "  make test-integration  integration tests against local Supabase (requires PACKAGE)"
	@echo "  make build             compile API executable (mobile release via build-ios/android)"
	@echo "  make build-ios         signed iOS release build (requires Apple signing env)"
	@echo "  make build-android     signed Android release AAB (requires keystore env)"
	@echo "  make image-build       build the API container image"
	@echo "  make container-smoke   start the image, probe /v1/health, stop it"
	@echo "  make run-ios           run mobile app on an iOS simulator/device"
	@echo "  make apk-debug         debug APK wired to the local .env"
	@echo "  make run-android       run mobile app on an Android emulator/device"
	@echo "  make dev-api           start local API (ENV=local)"
	@echo "  make migrate           apply versioned SQL migrations to the local database"
	@echo "  make fixtures          seed local two-user fixture space"
	@echo "  make gateway-check     validate the self-hosted Auth compose file"
	@echo "  make registration-e2e  migrate, run Go+Flutter registration tests, purge synthetics"
	@echo "  make test-build        prove build inputs (workspace, locks, Go build, CI targets)"
	@echo "  make services-up       start local Supabase services"
	@echo "  make services-down     stop local Supabase services (keeps data)"
	@echo "  make db-reset          reset local database (destructive, local only)"
	@echo "  make clean             remove declared build outputs only"
	@echo ""
	@echo "  Scope a unit: make test PACKAGE=domain   (api is the Go module)"

bootstrap:
	$(PNPM) run bootstrap

check-tools:
	node scripts/check-tools.mjs

format-check:
	$(PNPM) run format-check -- $(SCOPE)

analyze:
	$(PNPM) run analyze -- $(SCOPE)

test:
	$(PNPM) run test -- $(SCOPE)

test-race:
	$(PNPM) run test:race -- --package=$(or $(PACKAGE),api)

test-integration:
	@test -n "$(PACKAGE)" || { echo "test-integration requires PACKAGE=<unit>"; exit 2; }
	$(PNPM) run test:integration -- --package=$(PACKAGE)

build:
	$(PNPM) run build

build-ios:
	$(PNPM) run build:ios

apk-debug:
	$(PNPM) --filter @daily-gallery/mobile run build:apk

build-android:
	$(PNPM) run build:android

image-build:
	$(PNPM) run image:build

container-smoke:
	$(PNPM) run container:smoke

run-ios:
	$(PNPM) --filter @daily-gallery/mobile run run:ios

run-android:
	$(PNPM) --filter @daily-gallery/mobile run run:android

dev-api:
	$(PNPM) run dev:api

migrate:
	$(PNPM) run migrate -- $(SCOPE)

fixtures:
	$(PNPM) run fixtures

gateway-check:
	$(NODE) scripts/services.mjs gateway-check

registration-e2e:
	$(NODE) scripts/registration-e2e.mjs

test-build:
	$(NODE) scripts/test-build.mjs

services-up:
	$(PNPM) run services:up

services-down:
	$(PNPM) run services:down

db-reset:
	$(PNPM) run db:reset

clean:
	$(PNPM) run clean

verify-workspace:
	$(PNPM) run verify-workspace
