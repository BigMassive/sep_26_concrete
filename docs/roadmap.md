# Roadmap

## Phase 0 — Docs and plans

- [x] Create `sep_26_concrete` repo skeleton
- [x] Owner adds new concepts to [05-concept-backlog.md](05-concept-backlog.md) (+ [07-programme-map.md](07-programme-map.md))
- [x] Freeze [04-vertical-slice.md](04-vertical-slice.md) acceptance criteria
- [x] Resolve open decisions needed for the slice via ADRs (0001–0006); RINA overlay ADR still later
- [x] Phase 2 naming authority → **IOTA Identity as name → head**; OTP executor / cache ([ADR 0007](decisions/0007-iota-did-head-authority.md))
- [x] Short link on [BigMassive/CONCRETE](https://github.com/BigMassive/CONCRETE) README pointing at this prototype

## Phase 1 — Thin vertical slice

- [x] Implement only what the slice requires (beats 0–6)
- [x] Prefer typed integrations; no unused sidecars
- [x] Demo path documented; harness labelled

## Phase 2 — Iterate (current)

Promote backlog items deliberately (stub → slice).

1. **IOTA Identity publish (happy path)** — **done**: package on localnet + `Identity::new` / resolve + on-chain ContentHead ([docs/08](08-phase2-iota-identity.md)).
2. **Identity as sole name → head authority** — **done** ([ADR 0007](decisions/0007-iota-did-head-authority.md)). Lab assumption: Docker + IOTA localnet stay up.
   - **A** — create/advance **fail closed** if the chain does not take the new head
   - **B** — reads hydrate from on-chain ContentHead → IPFS
   - **C** — new objects are `did:iota:…` only (lab DID only if Identity is unconfigured)
   - **D** — OTP registry is an index (iota DID, ControllerCap id); not a second head. Labels left the index under [ADR 0011](decisions/0011-wendy-link-objects.md)
3. **User cryptographic identity** — **accepted** ([ADR 0008](decisions/0008-user-crypto-identity.md)): stages **1–4 done**. Stage 5 later (signed mutates / vault).
4. **Godot scenario worlds** — **accepted** ([ADR 0009](decisions/0009-godot-scenario-worlds.md), [docs/09](09-godot-scenario-worlds.md)): 3D room + session host; node console. A **playbook bot** is a headless peer (`godot-playbook.sh` is still a known red path). A **host scenario** drives the console in one process. Belief overlay later.
5. **Helen / Alice CoT** — storyboard **accepted** ([docs/11](11-helen-alice-cot-beats.md)); the console play is in the veneer per [docs/12](12-helen-alice-build.md). `./scripts/godot-scenario.sh helen-alice` runs genesis through Alice login. Discovery and W2 stay on the console. Payments, real seL4, second node, 0008-5 still later.
6. **One IOTA instance, one CoT** — **accepted** ([ADR 0010](decisions/0010-one-iota-instance-one-cot.md)). **G** is the single root on that instance. Another CoT is another instance.
7. **The chain is the copy** — **accepted** ([ADR 0013](decisions/0013-chain-is-the-copy.md)). One shared `cot_root` object holds G. When Identity is configured, OTP stops keeping a second copy of heads, payloads, links, and the CoT map. Vault, power, the session, the capability list, and data holder lists stay on the node. Grants as CONCRETE objects are the next activity, not this one. The issuance paper is inventory ([ADR 0012](decisions/0012-issuance-is-inventory.md)).
8. **Ontologies, starting from a foundation and HQDM** — **paper** ([ADR 0014](decisions/0014-type-citation-and-foundation.md), [07](07-programme-map.md)). A content blob may cite the type of its bytes. The walk ends at a shipped foundation (`Byte`, sequence, `DataType`). HQDM is minted after that. Users make further ontologies whose names are DIDs on a circle. A capability's meaning is a set of citations. A later citation may name a newer HQDM, or the published IES top and core. This record comes before grant objects, so a grant can carry a citation. It is not a current-phase checkbox. The running D1–D5 tables and the OTP capability list stay until those later activities.

Do **not** couple this with: typed BEAM Identity SDK, signed HTTP as the *user* path (until 0008-5), on-ledger bootstrap cap, deleting the OTP node, real RINA, Phoenix, curl-as-King playbooks as the long-term actor.

- Discard approaches that do not pay rent
- Keep site (CONCRETE) as narrative; keep this repo as working architecture

## Anti-goals for sequencing

- Do not build platform breadth before the slice works
- Do not port Mar_26 compose “because it existed”
