# Checks every module: gofmt, vet, race tests. `make bench` runs benchmarks.
MODULES := http logx metrics notify queue queue-nats scheduler

.PHONY: check bench
check:
	@test -z "$$(gofmt -l $(MODULES))" || (echo "gofmt needed:"; gofmt -l $(MODULES); exit 1)
	@for m in $(MODULES); do (cd $$m && go vet ./... && go test -race -count=1 ./...) || exit 1; done

bench:
	@for m in $(MODULES); do (cd $$m && go test -run=NONE -bench=. -benchmem ./...); done
