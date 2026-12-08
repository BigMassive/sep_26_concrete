# Programme map (working outline)

Owner outline for Project CONCRETE foundations as they constrain `sep_26_concrete`. **Most items are paper** for this prototype — see triage in [05-concept-backlog.md](05-concept-backlog.md). The vertical slice is **frozen** ([04-vertical-slice.md](04-vertical-slice.md), 2026-09-08). This map does not reopen that acceptance list.

Certainty: treat this document as **Probable** programme shape unless marked otherwise. It is not an implementation plan.

## Hardware / node

- **Priorities:** nodal nature and dependability.
- **Working model:** CHERI-based CPU running **seL4**, plus embedded or stand-alone **PQC TPM**.
- **TPM holds:** endorsement key (**EK** — fundamental hardware identity) and attestation-style keys for **pseudonyms** (e.g. different **RINA** uses). Networking narrative is **RINA**, not Ouroboros.
- **Clock:** accurate on-node clock (modern atomic-class).
- **Fibre / photonics:** DWDM on the same physical fibre for **RINA** and **clock sync**.
- **Tamper:** physical meshes, battery, pressure (etc.) sensors; **auto-erase** on detect.

## Circles of trust

- Organisation running one of these networks = **circle of trust (CoT)**.
- One IOTA instance holds one CoT. The instance is that genesis’s chain id (`iota_getChainIdentifier`). **Many** CoTs are many instances. A CoT **embedded** in another is another instance, named from the outer one by a DID, not a second **G** on the outer chain ([ADR 0010](decisions/0010-one-iota-instance-one-cot.md)).
- Network-held **permitted-EK list(s)**; updated by actors with a suitable **capability** as hardware enters service.

## Assurance bar

- Approach should be a viable candidate for **UK TOP SECRET**, and preferably allied contexts (US, GER, FRA, …).
- Accreditation and national COMSEC programmes remain out of scope for this repo; the map must not contradict that bar.

## Time, space, presence

- **National / local clock synchronisation** is first-class.
- Sync enables basic **trilateration** so devices know **relative physical positions** (security signal). Keep **god-view** (actual) distinct from **node belief** (estimate) — [ADR 0004](decisions/0004-world-state-supervisor.md).
- Nodes also **monitor positions / identity** of other entities (e.g. users).
- **Identity evidence framework (speculative prototype math):** continuous 4D spacetime manifold; local readings → trajectory tubes / vector fields; neighbour restrictions = projection on intersecting hypersurface; gluing for alignment; local **α / β / ω** (likelihood, confidence, weight of evidence) matched to capabilities; cohomology obstruction → **nullifier**; **Heyting** constraints (e.g. impossible speed). Start with login; later cameras, RFID, etc. — **system security capability changes over time**. Keep local (avoid N² full share).

## User crypto identity

- User given a crypto identity (issuance may be **external** to the system).
- **FIPS 202** → master seed; **HKDF** with index (`0` = real identity; `1..n` = pseudonyms).
- Produce **ML-DSA-87** keypairs; optionally blinded/wrapped with **ML-KEM** and an auditor public key.
- Custody: physical bank, **seL4 vault** (volatile), and/or dongle-style device.
- **Users never see raw keys.** Bosses/auditors may **remotely expunge** vault keys, not read them.
- Prototype promotion: [ADR 0008](decisions/0008-user-crypto-identity.md) (**accepted**, stages **1–4** in lab) — sidecar + IPFS **data** directory + Godot people; **public key as principal truth**; `{pubkey, username}` named with `did:iota`; bootstrap cap enables access. Vault and signatures later.
- Physical veneer as the long-term **user actuator**: [ADR 0009](decisions/0009-godot-scenario-worlds.md) — 3D room + session host, node console, scenario worlds, headless bot peers. Belief overlay later. See [09](09-godot-scenario-worlds.md).

## Identity, intent, mutual auth

- **Identity** first (“is this the person?”); **intent** later (“is that what they wanted?”).
- System authenticates user primarily; also **reverse authentication** so the user trusts the system (e.g. launch/start process holds a challengeable secret).

## Authority and funding

- **Capability / authority:** data or information given **boss → user**; holder may **self-impose restrictions**.
- Cap carries a **single ontological meaning** reference and **identity thresholds** (never 100% certain). The meaning is not a private code. It is a reference into an ontology, described below.
- Mutating state (and sometimes **maintaining** it) requires **funding ∧ capability**.

## Ontologies

CONCRETE is not itself one fixed ontology. Users create and use ontologies of their own making. CONCRETE gives those ontologies names and access control. A 4D model is one ontology the node carries. It is not the only one a user may write.

An ontology is usually written as a set of triples: subject, predicate, object. In the RDF model the durable name of a resource is an IRI. A blank node has no durable name. A literal is a value, such as a string or a number, not a resource. Here the IRI role is filled by a DID on a Circle of Trust. One IOTA instance is one circle, and a `did:iota` name includes that chain, so the name carries which circle it belongs to. Two people can each mint names in their own circles without a shared registry and without those names clashing. A short label inside one block would not give that. When two ontologies are later read together, the resources stay distinct.

The statements sit in blocks. Each block is an information object or a data object, and the author chooses the kind so that who may read and write can differ across one whole. A top-level ontology can be open to the circle. A sub-component can stay secret. The secret block stays consistent with the open one because its triples use the top-level ontology's DIDs, rather than a copied vocabulary. Joining is by those references, and by a Wendy-link when the blocks should be found from one another. Copying the secret triples into the open block would publish them. The same reference reaches across circles: a block on one instance may name a DID minted on another, without merging the circles. Reaching the other instance, and being allowed to read a closed block, are separate from holding the name.

An uninitialized node has no circle yet, so what ships is ontology content, not a set of DIDs. Founding the circle mints fresh DIDs for that content and publishes them as the start of that circle's top-level ontology. The first user does not have to author a vocabulary before a capability can point at a meaning. Each new circle gets its own DIDs for the same shipped content.

The ontology in use changes. A circle can advance a block, adopt another block as its top-level ontology, or add a user's extension. An ontological reference therefore names a **set** of information and data objects, not one object and not a term followed at the live head. Each member of the set is a **citation**, `{DID, commit CID}`, the commit current when the reference was written. A Wendy-link end is the same pair. A later advance does not rewrite that set. Pin remains the IPFS word for keeping a block.

A data or information content blob is the same bytes, plus one `describes` citation naming how to interpret them. Walking citations ends at one shipped **foundation**, the first object genesis mints. The node already knows how to open a commit and read the small triple encoding, with `rdf:` and `rdfs:` left as IRIs. The foundation holds `Byte` and its 256 members, sequence and position, `DataType`, and the meaning of a citation. The program recognizes that block by the shipped bytes and by a leaf from G. A reader who reaches it stops. That first commit is the one new blob with no `describes`. Genesis mints `ontology/foundation/foundation.ttl` before HQDM. A later commit cites the minted HQDM `class_of_class`. A commit written before the field existed stays readable. The HQDM graph, D1–D5, workspaces, and leaves still omit the citation. That is unfinished. ([ADR 0014](decisions/0014-type-citation-and-foundation.md))

The running D1–D5 objects are still the tables in [11](11-helen-alice-cot-beats.md). The recorded later shape is a set of individuals. A person holds one public-key sign. Display names are their own signs and can be several. Membership, the node, the credential, and the discovery root are their own objects, and D1–D5 are the sets a walk from G finds. Each of those objects cites its type. The type block is minted after the foundation and after HQDM, and it cites both.

**HQDM** (High Quality Data Model, Matthew West) is the ontology an uninitialized node starts from. A thing is a piece of space-time. The usable published form is the RDFS rendering, a flat set of triples with no blank nodes. The larger OWL file is an approximation with known consistency issues, and it is not the file to mint. HQDM does not already contain a grant of authority. Its activity, participant, and role are the base. The capability terms are further blocks in the same set: who grants, who holds, the kind of act, what the act covers, and the do-anything first grant. That shape follows the published IES grant-of-authority pattern (`GrantOfAuthority`, `Authoriser`, `AuthorisedActor`). IES uses the word Capability for a disposition, such as what a vehicle can do. CONCRETE does not use that class for authority given by one principal to another.

This starting choice is not a binding of the checker to one file. A later reference can name a newer HQDM, or the published IES top and core, when those move on. An existing reference keeps the set it named. ISO 15926-2 is the ancestor of that line, the 4D data model HQDM restates in a more explicit form. IES comes down the same line through BORO and IDEAS. ISO 15926 is not a third body to ship. The IES top and core repositories are release candidates, not a published version 6, so the node does not wait on them.

Identity thresholds, attenuation, history cut-off, and funding stay later. An IOTA ControllerCap is a different object: it signs an Identity update. It is not this capability.
- **King** controls funding issuance; flows within an organisation / CoT; **time-limited vouchers**; optional blinding so auditors can follow flows when needed.

## Task / storage / state-change economics

For every task / storage / state change, three devices:

1. **Shared task object** (IOTA): escrow (incl. crowdfunding); list of addresses of participant **node journals**.
2. **Node journal** (seL4-local): accounting of work by this node for this task.
3. **Settler:** monitors journals for the task; reconciles (e.g. zeroes journals); **IOTA PTB** to move money; **stops work** when funds run out.

**Partition safety:** nodes watch IOTA mempool for signs of **&lt;⅔** connectivity; nodes in the same partition on the same task cooperate so they do not **overspend**.

## Data and information

- Both held on **IPFS** (AES-256-GCM, split across DAG blocks as needed). [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) proposes IPLD, with DAG-CBOR as the codec, a prolly tree as the snapshot under the commit, and one K_DAG per named object so a tighter sentence does not share the looser document's key. The running bytes are still the JSON commit of [ADR 0011](decisions/0011-wendy-link-objects.md). Whether encryption inside one key is deterministic is open.
- Naming: prefer **DID** (including an identifier for **this CoT’s IOTA**); **DIDs from the start** in this prototype ([ADR 0002](decisions/0002-ipfs-iota-did.md)) — not IINL-first.
- Lab stand-ins: **stock IPFS** + **stock IOTA** over **TCP/IP** now; **RINA overlay later** in this same prototype (ADR 0002).
- If auditor wrap is added later: **C_aud** and **ML-KEM-1024** under auditor pubkey so auditor can recover **K_DAG**.
- **Data access:** seL4 keystore/vault + **capability** check.
- **Information access:** keystore recovers **K_DAG** + **head**, checks permission, then provides crypto (user still does not see raw keys in the product story).

### K_DAG from CoT validators

- Moderate CoT: on the order of **~20 IOTA validators**.
- **Threshold secret sharing** of a master key (none holds the full key); **MPC** rotates it each **epoch** (or on demand).
- Keystore request for a name → **n-of-m** responses → **HKDF-SHA-256(master, IINL/DID)** = per-name **K_DAG**.

### Offline vault

- Local seL4 process in volatile memory holds keys **sparingly** for offline work; same expunge / no-raw-key rules.

## Wendy-links (structure)

Residue from Mar_25 Godot lab + site — keep **structure**, not the falsity harness:

- The Wendy-link is an information object. The links facet stores an entry: `wendy` plus one or two `{DID, commit CID}` ends. The CID is the ContentHead commit at link time, the version the user attached. The same entry is stored on the Wendy-link (foreground) and on each end (background).
- First-class object, not an inline hyperlink.
- Bidirectional bookkeeping when relating A↔B: both ends take the background entry, or the link is rolled back.
- Read and write are the information read tree and write tree ([ADR 0011](decisions/0011-wendy-link-objects.md)).
- [ADR 0017](decisions/0017-ipld-content-and-nested-readerships.md) proposes an optional point on an end (a path, a chunk CID, a part id) and, for nested readerships, a background entry on the tighter side only. A range locator is later. Several point links name a passage until then. The code still follows ADR 0011.

## Explicitly deferred for this repo

Implementation of hardware, RINA plant, TSS/MPC, real PQC, settler/journals, presence math, dongles, and accreditation — see [06-out-of-scope.md](06-out-of-scope.md) and backlog statuses.

The vertical slice is already frozen in [04-vertical-slice.md](04-vertical-slice.md). Further work is a Phase 2 promotion on the [roadmap](roadmap.md), not a second freeze of this map.
