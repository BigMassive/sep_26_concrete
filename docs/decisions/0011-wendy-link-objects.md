# ADR 0011: Shared commit, versioned data, Wendy-link objects

- Status: **accepted**
- Date: 2026-12-04
- Revised: 2026-12-06. Data and information share one content blob. The bytes are the same kind of thing. A citation says how to interpret them. Access is the difference.
- Supersedes in part: [ADR 0008](0008-user-crypto-identity.md) decision 4 (the `author_principal_id` sentence on commit bytes) and decision 5 (the ban on a commit graph for data). The rest of ADR 0008 stands. Directory records remain capability-gated data. They gain a commit history and a links tree. They do not gain an information read tree or write tree.
- Relates: [ADR 0007](0007-iota-did-head-authority.md) (ContentHead is the name → head; OTP does not win a conflict with the chain), [11](../11-helen-alice-cot-beats.md) (Helen / Alice beats), [02](../02-vocabulary.md)

## Context

Information was already a `ConcreteCommit`, but the content blob held the text, the read list, the write list, and the links together. An advance wrote a new blob of text only, so the lists survived on the OTP index rather than on the new CID. The commit also stored `message` and `author_principal_id`.

Data was a `ConcreteDataObject` blob: label, payload, and a flat `{DID, CID}` list. The vocabulary and doc 11 called that “not a plaque”: a stable DID and a moving CID, with no parent. A reader who arrived after a payload update could not walk back to the previous bytes from the name. The previous CID existed only because this lab node had pinned that `ipfs add`.

A Wendy-link was a pair of those flat entries, one on each end. The link had no name of its own, so it could not carry text, a read list, or a record of which commit the user had attached. An empty CID meant “whatever the live head is now,” including when the entry was read from an older commit of the linker.

Labels (`d1`, `G`, `workspace-title-w1`, the first line W2 copied into the label) lived on the object. Discovery printed the label. Commit messages (`initial commit`, `advance`, `wendy-link / acl`) lived on the commit and were not used for authority.

## Decision

### One commit

Data and information use one commit type, `ConcreteCommit`. It has a content tree, a links tree, and `parent_cid`. It has no message and no author. The DID document `controller` stays. That is the document controller, not a commit author.

A tree is a `ConcreteGitTree`. `branches` is a list of CIDs. This slice puts one branch on each tree, and that branch is one blob. A second branch is a later decision. The commit’s named slots are what give the branch a meaning, so the commit shape does not have to change to add a slot later.

Data and information share one content blob. It holds bytes and one `describes` citation, `{DID, commit CID}`, naming the ontological description that says how to interpret those bytes. Text is one interpretation. A structured payload is another. Without that citation the bytes have no interpretation except what some program already expects.

The foundation’s first commit is the exception. The walk stops there. The node recognizes those bytes by the shipped file and by the leaf whose text is `foundation`, so that commit carries no citation. A commit written before the field existed stays readable. No other new blob omits it.

A change to the bytes writes a new content blob, a new content tree, and a new commit whose parent is the previous commit. The other tree CIDs are copied. A link change writes a new links blob, a new links tree, and a new commit whose parent is the previous commit. The content tree CID is copied, and so are the read and write tree CIDs when the object is information. The ContentHead then moves to that new commit.

This slice's writer still stores some bytes as a payload map and some as a text string. That is storage. It is not the difference between data and information.

`parent_cid` is a string in the JSON blob, as info commits already stored it. `ipfs add` of that JSON does not pull the parent by itself. OTP walks the string. Fetching the head does not fetch the history.

### Versioned data

A data DID’s ContentHead is that commit. A reader who passes the current access check on the name may hydrate the head or any ancestor. The ContentHead stays where it is while they read. Current access covers every ancestor. Data access is a capability that covers the name. `read_holders` and `write_holders` on the OTP index are the stand-in this slice still checks. Those holders are not copied into the commit. An ancestor does not snapshot an earlier holder list.

To make an old payload current, write a new commit whose content tree is the old one and whose parent is the current head, then move the ContentHead. The later payload stays an ancestor. Pointing the head directly at the old commit would drop the later commits off the name.

A later capability may limit one principal to the chain from the live head down to and including a given commit CID. That history cut-off is paper in the concept backlog. This slice has no such grant.

Godot grows no version picker in this slice. The stored parent is what makes the older commit addressable.

### Information read and write trees

An information commit is that same commit plus a read tree and a write tree. Data omits both fields. Omission means data. An empty access blob is a refused write, not a way to spell “everyone” and not a way to spell “data.”

Each access blob is a non-empty list of entries. An entry is one of:

- `principal` — an `mldsa87:` user
- `list` — the DID of a data object whose payload is a list of those users (`users` or `pubkeys`). OTP resolves that DID’s live ContentHead when it checks. Updating the data object updates every information object that points at it. The pointer is a DID, not a pinned commit CID. OTP reads the payload as the executor of the check. The caller’s `read_holders` on the list object are not the check. Discovery still does not show that payload. The expanded member set is not cached as authority.
- `marker` — `everyone` is the one marker this slice names. It means every user pubkey on this Circle of Trust’s D1, read live at check time. Another marker can be added later without a new tree shape.

The check passes if any entry matches. A `list` DID that does not resolve at write time, or whose payload is not a user list, is refused. The creating principal is placed on both lists at the first commit, which keeps them non-empty. Helen’s bootstrap **any** capability still covers a read or a write. W2 may still pass principal names. The tree accepts a `list` or `everyone` when a caller sends one.

`everyone` on a write tree means any D1 member may replace the read tree. That is the width of the marker.

Authority for an information object is the read tree and the write tree on the current head. That current right covers every ancestor. The lists inside an older commit are history, not the check.

### Wendy-link objects

A Wendy-link is an information object `W`. An entry in a links blob is:

- `wendy` — the DID of `W`
- `ends` — one or two `{did, cid}` records

`cid` is that name’s ContentHead commit at the moment the link is written. It is the commit, not the content blob. A later advance of the end does not change the stored CID. The same entry is stored in `W`’s links tree (the foreground) and on each end (the background). If the head cannot be read, the link fails closed.

A relationship has two ends and, for the links this beat mints, empty bytes. A leaf has one end. Its bytes are the former label: `d1`, `d2`, `d3`, `d4`, `d5`, `workspace`, `G`, `workspace-title-w1`, `workspace-title-w2`, and the first line W2 used to copy into that label. `G` still contains `Circle of Trust`. The leaf contains `G`.

Creating `W` requires `write-info`, a usable vault, and knowledge of each end: a data marker, or an information object on that end’s read or write list. Writing the background entry does not require that end’s write right. There is no separate link permission and no author field. Reading `W` uses its read tree. Changing its bytes or its foreground entry uses its write tree.

Publish order: write the IPFS commits first, then move the IOTA ContentHeads. If either end cannot take the entry, any head that already moved returns to the commit that was current. The attempt is orphan IPFS, not an ancestor a reader can walk. The error names the refused DID. This is not the user-facing restore, which parents a new commit on the current head so the later bytes stay reachable. Genesis still leaves no half Circle of Trust when Identity or IPFS fails.

This slice is append-only. W2 deselects a link before the commit. An entry has no id to delete.

Temporary, for debugging, and to be revisited with the programmable view: a Wendy-link whose ends include an early data object also has `everyone` on its read tree. Early data is D1–D5, including each D5 minted later, and the workspace data objects. The write tree stays the creating principal. Every D1 member can see the node. The data bytes stay behind the capability on that name. The holder lists are the stand-in this slice still checks. A Wendy-link whose ends are only information does not get the marker. The G leaf, a workspace-title leaf, and a W2 leaf stay on the creator’s read list. Alice is still placed on G itself.

### Discovery, for now

Until the view is programmable, discovery shows the full mesh: data, information, and Wendy-link objects. A Wendy-link object is information, so it uses the information color. Data uses the other color.

While this slice still stores some information bytes as a text string, a title is the first line of that string, trimmed and cut at 48 characters. A data object stored as a payload map has no such line, so this rule gives it no title. A leaf’s bytes are the name of the thing it points at, and the reader infers that along the edge. Unread information is omitted, including a Wendy-link the principal cannot read. Data bytes, including D4, stay behind the capability on that name. The walk starts at the author’s D5.

The drawn edge runs from the Wendy-link node to each end. A leaf has one edge. A relationship has two. Each end has its own pinned commit, so each edge has its own color. OTP counts parent steps from that end’s live ContentHead back to the pinned commit and sends `version_distance`. Zero is the current version and uses the current link color. A positive count is a previous version: shades of one color, darker as the count grows, through four steps and then the darkest shade. A pin four or more steps back, and a pin the walk does not reach, are both reported as `version_distance` 4. Godot does not walk the chain. A selected edge in the W2 chooser keeps the selection color.

### Lookups that no longer use a label

D1, D2, D3, D4, and each D5 are found through the Circle of Trust index (`d1_did`, `d2_did`, `d3_did`, `d4_did`, and the `d5` map). The D5 payload-write shortcut matches `public_key` on a DID in that map. W1 rollback drops the new D5 by the DID created in that attempt. Username lookup and D1 membership read those index DIDs. They do not scan a label field.

## Consequences

- ADR 0008 decision 4 still names the `mldsa87:` encoding as the principal. Authorize uses that encoding. Commit bytes do not store `author_principal_id`. The write list says who may write. It does not say who wrote that commit.
- ADR 0008 decision 5 still keeps directory records as data gated by capability, and still withholds information read and write trees. It no longer withholds a commit parent or a links tree.
- ADR 0007 is unchanged about which store wins. A refused link rolls the ContentHead back. Restoring an OTP snapshot alone does not.
- The OTP index may cache tree CIDs and access entries. The head on the chain, and the trees that head points at, are the authority. A cache must not win.
- Data and information use one content blob: bytes, and a `describes` citation that says how to interpret them. The foundation’s first commit is the one new blob with no citation. An information commit adds a read tree and a write tree. Data access is a capability. The holder lists on the node remain the stand-in until that check reads the capability. The HQDM graph, D1–D5, workspaces, and leaves still omit the citation. That is unfinished.
- Doc 11, the vocabulary, the programme-map Wendy-link bullet, and the concept backlog describe this shape. A later programmable discovery view may replace the title rule, the `everyone` debugging grant, and the history shades. The stored payload map and text string are replaced when the writer stores one byte sequence.
