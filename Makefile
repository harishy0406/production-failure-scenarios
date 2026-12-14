.PHONY: lint-shell lint-python check-em-dashes

lint-shell:
	@find . -name "*.sh" -not -path "./.git/*" -print0 | xargs -0 shellcheck

lint-python:
	@find . -name "*.py" -not -path "./.git/*" -print0 | xargs -0 python3 -m py_compile

check-em-dashes:
	@! grep -rn --exclude-dir=.git --exclude=CLAUDE.md "—" .
