# Menu and signature test

Checked on 2026-12-07 after ADR 0016.

1. `mix test` in `runtime/`, warnings as errors. 63 tests, 0 failures. That covers genesis, Helen’s direct read of D4 as a marker, the menu walk (Introduce user, Write information, Discovery, and not Menu), Alice’s signed refusal of W1, and a signed W2 write.
2. `scripts/user-identity.py` sign then verify, using `lab/.venv`. A matching message verifies. A changed message does not.

Not run: a live Godot scenario. `./scripts/godot-scenario.sh` writes `lab/run/papers.json` when dilithium-py is installed, and the console signs a run through `/v1/vault/sign`.
