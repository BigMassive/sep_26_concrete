# Vocabulary

Single place for terms used in this prototype. Prefer these spellings in docs and code comments. Programme narrative: [07-programme-map.md](07-programme-map.md).

| Term | Meaning in `sep_26_concrete` |
|------|------------------------------|
| **CONCRETE** | Programme / brand name (presentations, site). |
| **`sep_26_concrete`** | This prototype repository and iteration. |
| **Node** | One abstract CONCRETE computing participant in a mesh. Target hardware story: CHERI + seL4 + PQC TPM (paper). Lab runtime: **Elixir / BEAM** ([ADR 0003](decisions/0003-runtime-beam.md)). |
| **Mesh** | Set of nodes that can cooperate; no requirement for a privileged centre *as product architecture*. |
| **Circle of trust (CoT)** | Organisation / authority domain that runs **one IOTA instance**. Many CoTs are many instances. An embedded CoT is another instance, named from the outer one by a DID. Not several roots on one chain, and not generic PKI “circle of trust” prose ([ADR 0010](decisions/0010-one-iota-instance-one-cot.md)). |
| **Info object** | Versioned information with a durable name and a content head. The head is a `ConcreteCommit`: content tree, links tree, read tree, write tree, and parent ([ADR 0011](decisions/0011-wendy-link-objects.md)). |
| **Data** | Named bytes with a durable **DID**. The head is the same `ConcreteCommit` as information, without a read tree or a write tree. Access stays the holder rule on the name. A reader who may read the name may walk `parent_cid` and use an older content tree. The live ContentHead stays put ([11](11-helen-alice-cot-beats.md), [ADR 0011](decisions/0011-wendy-link-objects.md)). |
| **User directory** | **D3** data: `{public_key, username}` on **IPFS**, named with **`did:iota:…`**. Access cap-gated ([ADR 0008](decisions/0008-user-crypto-identity.md), [11](11-helen-alice-cot-beats.md)). |
| **Commit / Tree / Blob** | Git-like content model. A `ConcreteCommit` points at a content tree and a links tree, and at `parent_cid`. Information also points at a read tree and a write tree. A `ConcreteGitTree` in this slice has one branch, a blob. Read and write blobs are non-empty lists of `principal`, `list` (a data DID whose live head is a user list), or the marker `everyone` (every pubkey on this CoT’s D1, read live). ([ADR 0011](decisions/0011-wendy-link-objects.md)) |
| **Name / head** | Stable **DID** that points at the current content CID. **Now:** IOTA Identity DID document ContentHead on stock IOTA when the package is configured ([ADR 0002](decisions/0002-ipfs-iota-did.md), [ADR 0007](decisions/0007-iota-did-head-authority.md)). Phase 1 leftover: lab DID + IPFS DID doc if Identity is unconfigured. |
| **Ground truth** | Authoritative state; UI must not invent durable state. Name → head: **on-chain Identity**. Content bytes: **IPFS**. OTP: executor / cache / cap check; Godot talks only to OTP HTTP. |
| **IINL** | Legacy Mar_25/26 IOTA IPFS name-link object. **Not** the naming path for this prototype (DID instead). |
| **DID** | Decentralised identifier; naming from the start. A name on an instance is `did:iota:<chain id>:<identity object id>`, and the chain id is `iota_getChainIdentifier` for that genesis. The instance itself is a DID when it needs a name beyond that chain id ([ADR 0002](decisions/0002-ipfs-iota-did.md), [ADR 0010](decisions/0010-one-iota-instance-one-cot.md)). |
| **K_DAG** | Symmetric key material for an encrypted IPFS DAG of a named object; derived per name from CoT master via HKDF in the programme map. |
| **EK** | Endorsement key — fundamental hardware identity held in the PQC TPM story. |
| **Capability** | Authority (as data/information) granted boss → user to perform a specific action or access a resource. Its meaning is an ontological reference: a set of information and data objects, each a citation of the commit current when the reference was written. A later reference may name a different set. An earlier one keeps the set it named. May include identity thresholds; holder may self-restrict. **Access is cap-checked** — a GraphEdit lock flag is not the access control. Nothing on the critical path without a covering cap (once the slice implements it). Not an IOTA ControllerCap. |
| **any / Bootstrap capability** | Auto-minted to the **first user on the first node** of a fresh instance; authorises **anything anywhere** (admin/root). Storyboard name **any**; ADR 0005 name bootstrap/do-anything. Live check on mutates; not a Godot flag or supervisor bypass ([ADR 0005](decisions/0005-bootstrap-capability.md)). Helen (King) holds it in [11](11-helen-alice-cot-beats.md) — that covers **W1**. The ontological account of this grant is later. ADR 0005 left a meaning URI off this capability. |
| **Ontology** | A set of triples whose resource names are DIDs on a Circle of Trust. The statements are held in information or data objects so access can differ across one whole. Users make their own. A top-level ontology may be open while a sub-component is closed, and the closed block stays consistent by using the open block's DIDs. The same DID can be named from another circle. An uninitialized node ships the content; founding the circle mints the DIDs ([07](07-programme-map.md)). |
| **Ontological reference** | The set of information and data objects that define a meaning. Each member is a citation, `{DID, commit CID}`, written when the reference is written. The live head of that DID is a later commit. A later reference may name another set. |
| **Citation** | The pair `{DID, commit CID}` on a content blob or a Wendy-link end. It names that object at the commit current when the citation was written. An IPFS pin is a different act: it tells IPFS to keep a block. ([ADR 0014](decisions/0014-type-citation-and-foundation.md)) |
| **Describes** | The optional citation on a `ConcreteContentBlob`, beside `kind`. It names the shared type of those bytes. The field is outside the payload and outside the text. A blob with no citation stays valid. Recorded in [ADR 0014](decisions/0014-type-citation-and-foundation.md). The running commits do not carry it yet. |
| **Foundation** | The first object genesis mints. Shipped with the node. `Byte` and its 256 members, sequence and position, `DataType`, and the meaning of a citation. The program recognizes it by the shipped bytes and by a leaf from G. A reader who reaches it stops. HQDM is a separate ontology minted after it. Recorded, not yet shipped ([ADR 0014](decisions/0014-type-citation-and-foundation.md)). |
| **Data type** | A class that is a member of `DataType` in the foundation. `Person`, `DisplayName`, `PublicKey`, `Pin` (the console secret), `EndorsementKey`, `Node`, `Membership`, and `DiscoveryRoot` are the first set, still to be minted. An encoding such as JSON is a pattern of arrangement, not a data type. |
| **HQDM** | High Quality Data Model (Matthew West). The 4D ontology an uninitialized node starts from: a thing is a piece of space-time. The RDFS triples are the form to mint. The OWL file is a known-inconsistent approximation. ISO 15926-2 is the ancestor. HQDM has activity, participant, role, pattern, sign, and identification, and does not already contain a grant of authority or `Byte`. A later reference may name a newer HQDM, or the published IES top and core, without rewriting citations already stored. |
| **Funding / voucher** | Time-limited economic authority (King-issued within a CoT) required alongside capability for many mutations/maintenance. |
| **Boss** | Role that mints or delegates capabilities (site term). Exact hierarchy (guards, …) is out of scope until modelled. |
| **King** | Bootstrap **role** (**any** / do-anything cap). First holder has a **human name** (storyboard: **Helen**) ([ADR 0005](decisions/0005-bootstrap-capability.md), [11](11-helen-alice-cot-beats.md)). |
| **G** | The single root **information** DID of this CoT. Its Identity object id is the one field of a shared `cot_root` object on this IOTA instance. A second fill fails. Other names on that instance are not further CoTs. D1–D5 and workspace titles are found by walking Wendy-links from G ([11](11-helen-alice-cot-beats.md), [ADR 0010](decisions/0010-one-iota-instance-one-cot.md), [ADR 0013](decisions/0013-chain-is-the-copy.md)). |
| **D1–D5** | Running genesis still writes the tables in [11](11-helen-alice-cot-beats.md): member keys; node endorsement keys; username pairs; PIN pairs (tight read); one discovery root per person, payload key and username. [ADR 0014](decisions/0014-type-citation-and-foundation.md) records the later shape: D1–D4 are sets of individuals (membership, node, resolvable name, credential), the public key lives once on the person, display names are their own signs, and D5 cites that person. |
| **Workspace** | GraphEdit **data** (full layout) plus a **title** info object. Caps **point at** workspaces; the picture is not the authority record. Running a workspace is **cap-gated**; GraphEdit cannot mint or widen verbs ([11](11-helen-alice-cot-beats.md)). |
| **Principal** | The **person** acting on a node. **Truth:** index-0 **ML-DSA-87 public key** ([ADR 0008](decisions/0008-user-crypto-identity.md)), encoded `mldsa87:…`. Username is an alias. |
| **Master seed** | FIPS 202 secret issued **once**, **outside** the system; product custody = seL4 vault (volatile). HKDF(index) derives ML-DSA-87 keypairs; **index 0** = main identity. |
| **Shared task object** | Ledger object: escrow for a task (incl. crowdfunding) plus refs to participant node journals. |
| **Node journal** | Local (seL4) accounting of work done by a node for a task. |
| **Settler** | Component that reconciles journals against a shared task and performs settlement (e.g. IOTA PTB); may halt work when funds run out. Label as harness if privileged in a lab. |
| **Wendy-link** | An **information** object. Its foreground links entry, and the same entry on each end, is `wendy` plus one or two `{DID, commit CID}` ends. The CID is that name’s ContentHead commit at link time, the version the user attached. A leaf has one end and text (the former label). A relationship has two ends. Discovery draws an edge from the Wendy-link node to each end and shades the edge when the citation’s commit sits behind the live head. Not a hyperlink. ([11](11-helen-alice-cot-beats.md), [ADR 0011](decisions/0011-wendy-link-objects.md)) |
| **everyone** | Marker in an information read or write tree. At check time it means every user pubkey on this Circle of Trust’s **D1**. It is not an empty list, and it is not a citation of an older commit. Temporary debugging grant: Wendy-links that end on early data (D1–D5 and workspace data) put `everyone` on the read tree only ([ADR 0011](decisions/0011-wendy-link-objects.md)). |
| **RINA** | Recursive InterNetwork Architecture — programme networking narrative; lab introduces it as an **overlay later**, after TCP/IP IPFS/IOTA (ADR 0002). |
| **Vault / keystore** | Per-user volatile key holder on a node. Lab: simple Elixir process, **rewrite as seL4 later**. In-system use-not-see; paper/bank may show keys ([11](11-helen-alice-cot-beats.md)). |
| **α / β / ω** | Identity evidence vs cap thresholds. This beat: login stub that **passes** granted workspaces ([11](11-helen-alice-cot-beats.md)). |
| **Vertical slice** | One end-to-end user-visible path implemented through all layers that matter for that path. |
| **Slice / stub / paper** | Triage for concepts: implement now / placeholder interface / document only. |
| **Residue** | Idea or pattern kept from a discarded prototype. |
| **Lab harness** | Disposable Docker Compose (etc.) topology for demos — not the product node architecture. |
| **Godot** | OSS UI veneer: thin **physical-world** view (environments, avatars, drawn nodes). Not durable ground truth ([ADR 0004](decisions/0004-world-state-supervisor.md)). 3D scenario worlds: [ADR 0009](decisions/0009-godot-scenario-worlds.md). |
| **Scenario world** | Named, loadable demo starting condition. Two kinds: **blank** (no chain history) and **full snapshot** (Godot + IOTA/IPFS/OTP). Includes all personas. **Lab harness**, not head authority ([09](09-godot-scenario-worlds.md)). |
| **Node console** | In-world screen on a node prop (e.g. laptop). Player mouse/keyboard drive that nested UI; still OTP HTTP only. |
| **Outer / inner lobby** | Outer: pick / load / save a **scenario world**. Inner: already in that world; spawn or possess another body. Not CoT membership ([ADR 0009](decisions/0009-godot-scenario-worlds.md)). |
| **Issuance document** | External paper/bank (readable keys). 3D tray is set dressing in [11](11-helen-alice-cot-beats.md); keying is genesis/import **workspaces**, not pickup-as-King. |
| **Playbook bot** | Headless Godot **peer** in the session (option C). Collects issuance document like a human. Not curl-as-user; not a same-process intent script. `./scripts/godot-playbook.sh` is still a known red path. |
| **Host scenario** | One Godot process that switches personas and presses the node console. JSON under `godot/scenarios/`, run by `./scripts/godot-scenario.sh`. Not a **playbook bot**, and not a **scenario world**. |
| **Lab supervisor** | Harness: seed, god-view including **powered / boot_stage / zeroised**. Not cap/commit authority ([ADR 0004](decisions/0004-world-state-supervisor.md), [11](11-helen-alice-cot-beats.md)). |
| **Node supervisor** | Working-node task tree (vaults, identity process). Not the lab supervisor. |
| **God-view (position)** | Objective / actual position of a node in the modelled or physical world. Lab: often supervisor-published. Not solely node self-report. |
| **Node belief (position)** | Where the node *thinks* it is (local estimate). Owned by the node (OTP); confidence/αβω later. |

## Certainty labels (from the site)

When useful, mark statements:

- **Stable** — working assumption for this prototype
- **Probable** — likely, not locked
- **Speculative** — exploratory
- **To-do** — known gap
