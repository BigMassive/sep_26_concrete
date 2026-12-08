# Concept backlog

Triage every concept before it grows scaffolding. Narrative outline: [07-programme-map.md](07-programme-map.md).

| Status | Meaning |
|--------|---------|
| **slice** | Required for the vertical slice in this prototype |
| **stub** | Interface or minimal placeholder only |
| **paper** | Document / link to site; do not implement yet |
| **lab** | In this prototype, outside the frozen slice |

Slice acceptance criteria are **frozen** ([04-vertical-slice.md](04-vertical-slice.md)). Further work is **Phase 2** promotion (see [roadmap.md](roadmap.md)).

## From Mar_26 / site (seed)

| Concept | Status | Notes |
|---------|--------|-------|
| Blob / Tree / Commit content model | slice | Residue — core of the slice; stock IPFS (ADR 0002) |
| Name → head (**DID**) | slice / Phase 2 | Phase 1: lab `did:concrete:lab:` + IPFS DID doc ([ADR 0006](decisions/0006-lab-did-until-iota-identity.md)). Target: `did:iota:…` ContentHead is head authority ([ADR 0007](decisions/0007-iota-did-head-authority.md)) |
| IOTA Identity publish (`did:iota:…` name → head) | **Phase 2 (done A–D)** | On-chain ContentHead is head authority; OTP is executor / index ([08](08-phase2-iota-identity.md), [ADR 0007](decisions/0007-iota-did-head-authority.md)) |
| One capability check on mutate | slice | Real check; bootstrap cap covers first slice (ADR 0005) |
| Bootstrap capability (first user / first node) | slice | Do-anything/admin; auto-mint once (ADR 0005) |
| Thin UI veneer (Godot) | slice | ADR 0001 — editor on host. **3D worlds** [ADR 0009](decisions/0009-godot-scenario-worlds.md) accepted |
| Docker Compose lab harness | stub or slice | Clone-and-go services only when slice needs them; not product topology |
| Stock IPFS + stock IOTA (TCP/IP) | slice | Lab stand-ins; not final fabric (ADR 0002) |
| Elixir / BEAM node runtime | slice | ADR 0003 — OTP API; no Phoenix UI (ADR 0004) |
| Lab supervisor (harness) | stub or slice | ADR 0004 — seed + god-view; not commit/cap authority |
| God-view vs node belief (position) | paper → overlay **deferred** (0009) | Two fields conceptually (world vs OTP belief); do not draw overlay in the first room ([ADR 0004](decisions/0004-world-state-supervisor.md)) |
| RINA overlay | stub → later slice | After first TCP/IP path; same prototype (ADR 0002) |
| Serialised mutation of shared authority | stub or slice | If shared AdminCap-like object exists |
| Keystore / crypto hand-out | paper | Real path in programme map; not until slice needs keys |
| Network policy engine (OPA-like) | paper | Only if check cannot live closer to the action |
| seL4 / hardware capabilities | paper | Target node OS with CHERI; see programme map |
| Resource markets / token economics | paper | Superseded in detail by vouchers + task trio |
| Matrix / messaging | paper | |
| Spacetime / clock sync | paper | Elevated: first-class sync + DWDM co-carriage |
| Full HQDM ontological precision | paper | The node starts from HQDM, held as information and data objects. The RDFS triples are the form to mint. A later reference may name a newer HQDM or the published IES top and core. ISO 15926-2 is the ancestor, not a third body to ship |
| IotaRI-style uncopyable names | paper | Unwired in Mar_26 |

## Hardware and underlay

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| Nodal nature + dependability as hardware priorities | paper | Programme constraint on what a node is | Node, CoT |
| CHERI CPU + seL4 | paper | Working-model compute/OS | Node runtime |
| PQC TPM (embedded or stand-alone) | paper | Holds EK + attestation material | Identity, tamper |
| Endorsement key (EK) as hardware identity | paper | Root principal for the box | Permitted-EK lists |
| Attestation keys → hardware pseudonyms (e.g. per RINA use) | paper | Multiple personas from one EK | RINA, caps |
| Atomic-class on-node clock | paper | Dependable local time | Sync, trilateration |
| Fibre + photonics / DWDM underlay | paper | Physical plant for RINA + sync | RINA |
| RINA (not Ouroboros) on same fibre as clock sync | paper | Networking narrative; lab gets RINA **overlay later** (ADR 0002); TCP/IP first | Mesh, CoT |
| Tamper mesh / battery / pressure → auto-erase | paper | Physical integrity plane | TPM, EK lifetime |

## Circles of trust and membership

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| Circle of trust (CoT) | slice ([ADR 0010](decisions/0010-one-iota-instance-one-cot.md), [ADR 0013](decisions/0013-chain-is-the-copy.md)) | One authority domain per IOTA instance. G is one field in a shared root object. | All scoped objects |
| Many CoTs; nested / embedded CoTs | paper | Many instances. An embedded CoT is another instance named from the outer one, not a second **G** on the same chain | Caps, lists, validators |
| Network-held permitted-EK list(s) | **stub** ([11](11-helen-alice-cot-beats.md) D2) | Genesis: this node’s EK auto-listed; join-existing later | EK, caps |
| UK TOP SECRET (+ allied) viability bar | paper | Assurance aspiration; not accreditation work here | Whole map |

## Time, space, presence

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| National / local clock synchronisation (first-class) | paper | Foundation time service | Clock, DWDM |
| Trilateration / relative physical position | paper | Position as security signal; keep **god-view ≠ belief** (ADR 0004) | Sync, caps |
| Node monitors entity/user position + identity | paper | Presence as observed state | Identity evidence |
| 4D manifold presence framework (tubes, intersections, gluing) | paper | Speculative local identity geometry; anti-N² | αβω, sensors |
| Local α / β / ω vs capability thresholds | paper | Graded identity evidence | Caps |
| Nullifier on cohomology obstruction | paper | Retract inconsistent presence hypotheses | Presence |
| Heyting constraints (e.g. impossible motion) | paper | Constructive impossibility checks | Presence |
| Sensor set grows over time (login → camera/RFID/…) | paper | Security capability of CoT is time-varying | Presence |

## User identity and custody

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| User crypto identity (issuance may be external) | **slice** ([ADR 0008](decisions/0008-user-crypto-identity.md)) | Person = index-0 ML-DSA-87 pubkey; directory pair is **data** + `did:iota`; access = bootstrap cap | Caps, Godot, IPFS |
| FIPS 202 → master seed; HKDF index (0=real, 1..=pseudonyms) | **lab sidecar** (0008) | Seed issued outside; vault later | ML-DSA |
| ML-DSA-87 keypairs | **lab sidecar** (0008) | Index 0 = main identity; pubkey is truth | Auth, OTP `principal_id` |
| Optional ML-KEM wrap with auditor pubkey | paper | Auditor-mediated visibility | Audit |
| Custody: bank / seL4 vault / dongle | paper (lab: Elixir vault process, **rewrite as seL4 later** — [11](11-helen-alice-cot-beats.md)) | Product: seL4 vault, volatile; no NIFs | Vault |
| Offline seL4 vault (volatile, sparse keys) | paper | Disconnected work | Keystore |
| Remote expunge of vault keys (not remote read) | paper | Boss/auditor oversight | Vault, revocation |
| Users never see raw keys | paper | Stable product principle | UI, vault |
| Identity assurance now; intent assurance later | paper | Who vs what-they-meant | Caps |
| Reverse authentication (e.g. launch challenge secret) | paper | User trusts the system | Launch, UI |

## Authority and funding

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| Cap = data/information boss → user | **lab** | Authority is a capability object. Its `meaning` cites the data-type commit that defines `Capability`, and the foundation and HQDM commits that block named. The check still matches holder, verb, and resource | Info objects |
| User-made ontologies | paper | Resource names are DIDs on a CoT, minted independently so circles do not clash. Statements sit in information or data blocks. Users join an open top-level ontology to closed sub-components by shared DIDs. An uninitialized node ships HQDM as the starting content; genesis mints its DIDs. A link names the set of blocks, each a citation of the commit current when the link was written. A later link may name a newer HQDM or the published IES top and core. An existing link keeps its set | Ontologies, caps |
| Foundation and describes citation | **lab** | Genesis mints `ontology/foundation/foundation.ttl` before HQDM. That first commit is the one new blob with no `describes`. A later commit cites HQDM `class_of_class`. Every other new blob carries `{DID, commit CID}` saying how to interpret its bytes. The commit keeps that citation across a later edit and a restart. The HQDM graph, D1–D5, workspaces, and leaves still omit it. That is unfinished. [ADR 0014](decisions/0014-type-citation-and-foundation.md) | Commits, ontologies |
| D1–D5 as individuals | **lab** | A person holds one public-key sign, names are separate signs, and D1–D5 are sets of membership, node, name, credential, and discovery root. An individual cites the data-type block. A public key whose citation names some other commit is not a member key | D1–D5 |
| History cut-off capability | paper | Later, a grant may limit one principal to a named object's commit chain from the live head down to and including a given commit CID. Ancestors of that CID stay outside the grant. The CID is on that object's parent chain. This slice has no such grant: current access on the name covers every ancestor. | Caps, commits |
| Self-imposed restrictions (attenuation) | paper | Holder narrows own authority | Caps |
| Single ontological meaning on each cap | **lab** | The meaning is a set of citations of the commits current when the capability was described. The check does not yet require that set. `ies:Capability` is a disposition, not this authority | HQDM |
| Identity thresholds on caps | **stub** ([11](11-helen-alice-cot-beats.md)) | Login αβω stub this beat | αβω |
| Mutate/maintain requires capability ∧ funding | paper | Dual gate; do not collapse into one object | Settler |
| King issues time-limited vouchers (org/CoT flow) | paper | Funding control plane | King, CoT |
| Blinded funding flows for auditors | paper | Conditional financial visibility | Audit |

## Task economics (three devices)

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| Shared task object on IOTA (escrow + journal refs) | paper | Crowdfundable escrow for a task | Funding, IOTA |
| Node journal (seL4-local work accounting) | paper | Per-node work log for a task | Settler |
| Settler (reconcile journals, PTB pay, halt if broke) | paper | Settlement + liveness control; label if lab supervisor | Harness |
| Mempool / &lt;⅔ partition → cohort anti-overspend | paper | Spend safety under split view | Task object |

## Data, information, and keys

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| Data and information on IPFS (AES-256-GCM DAG) | paper | Confidential content plane | Content store |
| DID preferred over IINL; DID for CoT IOTA | slice / Phase 2 | Lab DID frozen as Phase 1 storyboard ([ADR 0006](decisions/0006-lab-did-until-iota-identity.md)); head authority → Identity ([ADR 0007](decisions/0007-iota-did-head-authority.md)) | Name → head |
| C_aud + ML-KEM-1024 → auditor recovers K_DAG | paper | Auditor path into encrypted DAGs | IINL/DID |
| Data access: vault/keystore + capability | paper | Simpler gate for data | Caps |
| Information access: K_DAG + head + permission then crypto | paper | Mar_25/26 information path | Keystore |
| ~20 CoT validators; TSS master; MPC per epoch | paper | Split custody of master key | K_DAG |
| n-of-m → HKDF-SHA-256(master, name) = K_DAG | paper | Per-name DAG key | Keystore |

## Godot worlds and first-person scenarios

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| 3D physical veneer (room, body, node as laptop) | **stub** ([ADR 0009](decisions/0009-godot-scenario-worlds.md)) | Humans act in space; console still only talks OTP; session host from stage 1 | Godot, ADR 0004 |
| Node console (mouse/keyboard passthrough) | **stub** (0009) | Nested screen; Esc stands up; not a real OS/KVM | Godot, OTP HTTP |
| Scenario worlds (blank + full IOTA/IPFS snapshot) | **stub** (0009) | Two save kinds; save all personas; harness not a second ledger | Compose volumes, Godot |
| Outer / inner lobby | **stub** (0009) | Outer = pick/load/save; inner = spawn another body | Session UI |
| Issuance document (physical, inventoried) | **stub** — keying via workspaces in [11](11-helen-alice-cot-beats.md) | Tray is set dressing this beat | 0008, 0009 |
| Stock ragdoll avatars (recoloured) | **stub** (0009) | Anyone may spawn/control; onboard is not spawn | Godot |
| Chronological first-person beats | **stub** | Current play: [11](11-helen-alice-cot-beats.md) | Playbooks |
| Headless Godot bot peer (option C) | **stub** (0009 stage 4) | Honest playbook = second process; A/B debug only | Godot MP, CI |
| Godot multiplayer (ephemeral poses) | **stub** (0009 from stage 1) | Session host from the outset; each peer still hits OTP | ADR 0004 |
| Belief overlay on the world | **deferred** (0009 stage 9) | OTP/system belief may differ from Godot world | ADR 0004 |

## Wendy-links

| Concept | Status | Intent | Touches |
|---------|--------|--------|---------|
| Wendy-link structure: information object, `{DID, commit CID}` ends | **lab** ([11](11-helen-alice-cot-beats.md), [ADR 0011](decisions/0011-wendy-link-objects.md), [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md)) | CID is the ContentHead commit at link time. Foreground on the Wendy-link. Background on each end, unless the caller names one side. An optional point may name a part. | Info/data, Identity |
| IPLD commit, one codec | **lab** | Maps, lists, bytes, and CID links, stored as JSON. DAG-CBOR is still the codec to swap in. `describes` stays the ontology. A path selector walks one node. A patch is one single-writer edit and does not write the commit. This may be superseded. [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) | Commits |
| Prolly tree under the commit | **lab** | The content link points at an ordered map of part id to chunk. Same bytes, same CID. The commit stays the history pin. Leaf size and the boundary are lab parameters and may be replaced. [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) | Content |
| Wendy-link point | **lab** | An end may add a path, a chunk CID, a part id, or the part id and the chunk. An omitted point is the whole commit. A passage is several point links. [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) | Wendy-link |
| Nested readership overlay | **lab** | One root per readership. A tighter reader is also on every looser list. The tighter root stores only the parts that differ and links them one way to the looser parts. Each root has its own lab K_DAG. [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) | Info, keys |
| Range, set, or subgraph locator | paper | A later end may name a span, a set of keys, or a subgraph. Until then, several point links are that structure. A range would not carry its own read list. [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) | Wendy-link |
| Bidirectional bookkeeping when linking A↔B | paper | Both objects’ link sets updated. The nested overlay is the proposed exception: the looser end does not take the entry. | Keystore / commits |
| Links permissioned like other info facets | paper | Same cap/funding story later | Caps |

## Rule

If it is not on these tables (or the seed table), it is not in the prototype. Promote via an edit here + ADR if it changes architecture.
