.PHONY: init plan

init:
	terraform init -lockfile=readonly

# 요약 실패 시에도 plan을 남기지 않는다.
plan:
	@set -eu; \
	plan=$$(mktemp "$${TMPDIR:-/tmp}/tfplan.XXXXXXXX"); \
	trap 'rm -f "$$plan"' EXIT; \
	terraform plan -out="$$plan" > /dev/null; \
	tf-summarize -separate-tree "$$plan"
