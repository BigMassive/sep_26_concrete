# Phase 2 — IOTA Identity publish

First post-freeze promotion ([roadmap.md](roadmap.md), [ADR 0006](decisions/0006-lab-did-until-iota-identity.md)). Head authority for **new** work: [ADR 0007](decisions/0007-iota-did-head-authority.md).

## Goal

**Name → head CID** lives on stock IOTA Identity, not in an OTP JSON field that can disagree with the ledger ([ADR 0002](decisions/0002-ipfs-iota-did.md)).

Happy-path publish (package + create/resolve + on-chain ContentHead) and ADR 0007 **A–D** are **implemented**: fail closed on mutate, GET from chain, iota-only names when the package is configured, OTP registry as index.

Lab assumption (owner, 2026-09-10): Compose IOTA and Docker `iota client ptb` are stable enough; do not build drift-as-a-product. A failed PTB is a failed create/advance.

## Current lab state

| Piece | Status |
|--------|--------|
| IOTA localnet (Compose) | done — beat 0 |
| Checkpoint stamp on commits | done — metadata only |
| Lab DID + IPFS DID document | **Phase 1 freeze** — still in code; superseded for *new* objects by ADR 0007 |
| Identity Move package on localnet | **done** — `./scripts/identity-publish.sh` → `lab/data/iota/identity_pkg_id.txt` |
| OTP `Identity::new` + resolve | **done** — `/v1/identity`, `/v1/identity/resolve` |
| Head CID on-chain in DID doc bytes | **done** (happy path) — packed DID-method-v2 JSON via `Identity::new` / `propose_update` |
| OTP vs chain as competing heads | **superseded** — mutate fail-closed; GET from chain |
| Chain as sole head authority | **done** — ADR 0007 A–D |

## Lab commands

```bash
./scripts/session-up.sh         # wipe, lab-up, identity-publish, cot-root-publish, detached node-up
./scripts/identity-publish.sh   # once per genesis (writes identity_pkg_id.txt)
./scripts/cot-root-publish.sh   # shared Root object; writes cot_root_object_id.txt
./scripts/node-up.sh            # loads IOTA_IDENTITY_PKG_ID automatically
./scripts/identity-smoke.sh
```

Creating an info object while the package is configured **requires** on-chain `Identity::new` / `propose_update` (or the HTTP call fails). OTP persists an index (iota DID, ControllerCap id), not an authoritative `head_cid` and not a label ([ADR 0011](decisions/0011-wendy-link-objects.md)). Without a package, the Phase 1 lab DID path remains.

## On-chain DID document

Packed per [IOTA DID method v2](https://docs.iota.org/developer/iota-identity/references/iota-did-method-spec): magic `DID`, version `1`, JSON encoding `0`, `u16` length, then `{"doc":…,"meta":…}` with placeholder `did:0:0`. A `ContentHead` service holds `ipfs://<head_cid>`. Create uses `Identity::new`; later heads use `controller::borrow` → `Identity::propose_update` → `put_back` (single-controller identities execute inside `propose_update`).

`iota_heads.json` keeps the **ControllerCap** id needed to sign updates (custody metadata), not a head.

## Stages (done)

See [ADR 0007](decisions/0007-iota-did-head-authority.md).

1. **A — Fail closed.** Package configured ⇒ create/advance errors if on-chain head does not move. Orphan IPFS blobs allowed; the name does not advance.
2. **B — Reads from chain.** Hydrate plaque from Identity ContentHead → IPFS.
3. **C — Iota-only names.** API `did` is `did:iota:…`. Stop minting `did:concrete:lab:…` when the package is configured. Godot / beat 2 / beat 6 follow.
4. **D — Index only.** OTP stores iota DID and ControllerCap id; list is a projection. The label column was dropped by [ADR 0011](decisions/0011-wendy-link-objects.md). GenServer remains orchestrator (cap check + IPFS + PTB), not a second ledger.

Godot still talks only to OTP `:4000`.

## Probe

```bash
curl -s http://127.0.0.1:4000/v1/identity/status | python3 -m json.tool
```

`package_configured` / `publish_ready` should be true after publish + node restart.

## One instance, one root

[ADR 0010](decisions/0010-one-iota-instance-one-cot.md) and [ADR 0013](decisions/0013-chain-is-the-copy.md): this localnet is one Circle of Trust. A shared `cot_root` object holds a single G identity id. The first successful genesis fills it. A second fill fails. Other information and data names on the same chain belong to that CoT. Another CoT is another IOTA instance.

OTP does not keep a second `g_did`. When the package is configured it also does not keep a second copy of heads, payloads, or link trees. The vault, power, the session, the capability list, and data holder lists stay on the node. ControllerCap ids are read from the lab wallet's objects. The wallet still owns them.

Zeroise wipes the box. Genesis on that same chain then fails until `session-up` has published a new instance. A genesis that dies mid-way may leave orphan Identity objects. The root object moves only at the successful end.

## HQDM at genesis

The node ships `ontology/hqdm/hqdm-0.0.1-alpha.ttl`. Founding a circle writes that file onto the chain before the root object is filled. The code default, `HQDM_MINT=full`, mints one DID per `hqdm:` name, then one graph object whose triples use those DIDs, then a Wendy-link leaf `hqdm` from G. `rdf:` and `rdfs:` stay IRIs. Chain index records that graph as `hqdm_did`.

`./scripts/session-up.sh` exports `HQDM_MINT=block`, so the usual wipe-and-test writes one data object and keeps the `hqdm:` names. `./scripts/session-up.sh --hqdm-full` exports `full`. `./scripts/godot-scenario.sh` stops when `lab/run/hqdm-mint` says `full`, because that mint does not finish inside the scenario timeout. Helen–Alice stays on the block mint.

Genesis mints `ontology/foundation/foundation.ttl` before this file, on both `HQDM_MINT=full` and `HQDM_MINT=block`. That first commit is the one new blob with no `describes`. A Wendy-link leaf `foundation` hangs it from G, and the chain index records `foundation_did`. After HQDM is minted, a later foundation commit cites `class_of_class`: the class's own commit on a full mint, and this graph's commit on a block mint. Every other new blob carries one `describes` citation. This graph, D1–D5, and workspaces still omit it. That is unfinished. ([ADR 0014](decisions/0014-type-citation-and-foundation.md))

## Still open (not this promotion)

1. Typed Identity client from BEAM (or labelled sidecar) instead of `iota client ptb` — ADR 0002 preference; not a prerequisite for A–D.
2. CLI Option encoding (`none` / `some(vector[…])`) is harness detail; packed document is specified.
3. ControllerCap is owned by the **lab IOTA wallet**, not by King. Bootstrap cap stays OTP ([ADR 0005](decisions/0005-bootstrap-capability.md)) until a later ADR.
4. Pin `identity.rs` publish ref to a tag (lab reproducibility).
