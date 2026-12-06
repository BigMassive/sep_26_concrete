# Full HQDM ingest, after a proven restart

Working plan. The block-mint circle is already saved as `after-genesis`. The full mint is the long job that checkpoint exists to avoid repeating.

OTP files that repeat the chain get thinner as each restart learns to read the chain. This pass teaches the restart to read the HQDM name list out of the graph commit. The capability list in `bootstrap.json`, the holder file, and the principal roster stay until a later pass.

## 1. Simple restart

`session-load.sh` waits, when the checkpoint has finished genesis, until the walk has installed G. It no longer treats `/health` as that moment.

Proof: load `after-genesis`, log Helen in (`13579`, `paper-helen-sk`), save `after-genesis-roundtrip`, wipe, load that copy, log Helen in again. The block HQDM graph is one object. This step does not mint 489 names.

## 2. Full ingest, then the same restart

`session-up --hqdm-full`, then genesis over HTTP with Helen's paper key. The call is allowed four hours. When it finishes, save `hqdm-full`, wipe, and load. The walk, on reaching the HQDM graph, also visits every name DID listed in that graph's payload. The check is that a loaded node still has those name objects, including `class_of_class`, and that the foundation's later commit cites that name's own DID.

## Ontology, from the commits

A second node waits. The next work reads the ontology that genesis already wrote, and treats the commit as the record. OTP keeps a cache of what the walk loaded. It does not keep a second citation that can drift from the blob.

`describes` is read back off the commit. A payload edit that does not pass a new citation writes the citation already on that commit. The data-type block rewrites each `hqdm:` term to a citation: the HQDM graph on a block mint, and that name's own DID and CID on a full mint. A public key counts when its citation names a data-type commit that defines `PublicKey`. The foundation’s first commit is the one new blob with no citation. A commit written before the field existed stays readable. A capability's `meaning` cites the data-type commit, the foundation commit, and the HQDM commit. The check still matches holder, verb, and resource.

## Left for a later pass

Alice's person and public key are still payload references, not Wendy-links, so a restart after W1 does not log her in. PIN individuals are still member-readable. Those are directory debts. A second node, signed requests, and a typed IOTA client stay behind the ontology work.
