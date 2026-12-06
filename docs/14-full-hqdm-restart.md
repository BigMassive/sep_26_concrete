# Full HQDM ingest, after a proven restart

Working plan. The block-mint circle is already saved as `after-genesis`. The full mint is the long job that checkpoint exists to avoid repeating.

OTP files that repeat the chain get thinner as each restart learns to read the chain. This pass teaches the restart to read the HQDM name list out of the graph commit. The capability list in `bootstrap.json`, the holder file, and the principal roster stay until a later pass.

## 1. Simple restart

`session-load.sh` waits, when the checkpoint has finished genesis, until the walk has installed G. It no longer treats `/health` as that moment.

Proof: load `after-genesis`, log Helen in (`13579`, `paper-helen-sk`), save `after-genesis-roundtrip`, wipe, load that copy, log Helen in again. The block HQDM graph is one object. This step does not mint 489 names.

## 2. Full ingest, then the same restart

`session-up --hqdm-full`, then genesis over HTTP with Helen's paper key. The call is allowed four hours. When it finishes, save `hqdm-full`, wipe, and load. The walk, on reaching the HQDM graph, also visits every name DID listed in that graph's payload. The check is that a loaded node still has those name objects, including `class_of_class`, and that the foundation's later commit cites that name's own DID.

## Left for a later pass

Alice's person and public key are still payload references, not Wendy-links, so a restart after W1 does not log her in. PIN individuals are still member-readable. `describes` is still dropped on the way back in. Those are the same kind of change as this HQDM list: the restart reads what genesis wrote. They are not part of this ingest.
