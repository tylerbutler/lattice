# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v2.0.2 - 2026-12-10

### Dependencies

#### Updated lattice_core to 2.0.2
#### Updated lattice_sequence to 2.0.2

## v2.0.1 - 2026-11-18

### Fixed

#### Keep appended and replacement text at the requested position after moves
#### Prevent JavaScript stack overflows in large text edits and reads

Text inherits the sequence fixes for deletion, moves, reads and edits after moves, and compaction in large documents. Public APIs and snapshot formats are unchanged.
#### Reject duplicate identities in decoded text

`from_json` now rejects repeated character IDs, overlapping compact blocks, duplicate forwarding keys, and IDs that are both retained and forwarded. This prevents character loss during merge. The checks apply to v1 and v2 snapshots; sparse text deltas remain valid.

### Performance

#### Speed up large text merges through the shared sequence ordering engine

### Dependencies

#### Updated lattice_core to 2.0.1
#### Updated lattice_sequence to 2.0.1

## v2.0.0 - 2026-09-11

### Breaking

#### Text state JSON is now schema v2

This format supports sequence compaction after move operations. Version 1 snapshots still decode unless they contain both a move record and a compacted block; resync those replicas before upgrading.
#### Require explicit replica identity when merging text

Pass the receiving editor identity to merge(a, b, replica) for both full states and deltas. merge_as remains an equivalent alias. Internal range-operation delta batches preserve their editing identity, and JSON formats are unchanged.
#### Return Results from text edits and anchors

Text edits, range edits, moves, append, and their delta variants now return Result, as do anchor_at and resolve_anchor. Replace the removed try_* names with plain equivalents and handle existing typed errors. Clamping substring and strict try_substring are unchanged.

### Added

#### Bind loaded text to a local replica

Use `text.bind(state, local_id)` before editing a snapshot under a new local identity. It preserves existing item IDs and compaction state.

### Fixed

#### Keep large text edits stack-safe on JavaScript

Text inherits stack-safe Sequence insertion traversal, allowing large documents to compose through map deltas without a JavaScript stack overflow.
#### Preserve safe allocation after snapshot load

Text inherits Sequence counter restoration from retained history, so later edits cannot reuse identifiers present in a loaded snapshot. The standalone Text wire format remains the Sequence envelope.

## v1.1.0 - 2026-08-12

### Added

#### Add merge_as for order-independent replica identity

`text.merge` keeps the first argument's replica id, so applying an incoming delta as `merge(delta, state)` silently hands the local state the sender's identity. `merge_as(a, b, replica)` takes the local identity explicitly and is order-independent. `merge` now documents the contract.

### Dependencies

#### Updated lattice_sequence to 1.1.0

## v1.0.1 - 2026-08-04

### Fixed

#### Return empty deltas for no-op text edits

Empty inserts, appends, ranges, and replacements no longer return the entire document as their delta.

### Dependencies

#### Updated lattice_sequence to 1.0.1
#### Updated lattice_text_core to 1.0.1

## v1.0.0 - 2026-07-07


### MajorRelease

#### Stable 1.0 release with a committed public API

`lattice_text` is now 1.0. Its plain-text CRDT API — grapheme-based insert, delete, and range operations, merge and delta-state mutators, cursor anchors, compaction, and JSON serialization — is stable and safe to depend on. From this release on, the package follows semantic versioning, so any future breaking change will come with a new major version.


### Added

#### Add a plain-text CRDT package

Introduces `lattice_text/text` with index-based insert/delete operations, YATA-style left/right origins, tombstone deletes, merge support, delta-state mutators, and JSON serialization.

#### Add richer grapheme-based text operations

New query helpers `length`, `substring`, and `try_substring`, plus plain, `*_with_delta`, and `try_*_with_delta` variants for `delete_range`, `replace_range`, and `move`, and total `append`/`append_with_delta` helpers. Range operations validate `0 <= start <= end <= length` and return the `RangeError` type on invalid input.

#### Add grapheme-level cursor anchors with `anchor_at`, `resolve_anchor`, and JSON serialization

Anchors are stable positions that survive concurrent edits and merges, so editors can keep cursors and selections in place across remote inserts and deletes. `anchor_at`/`try_anchor_at` create an anchor at a grapheme index with a `Before` or `After` bias, `resolve_anchor`/`try_resolve_anchor` map it back to a current index, and `start_anchor`/`end_anchor`/`anchor_to_json`/`anchor_from_json` round out the surface without callers needing to import `lattice_sequence`.

#### Add `compact`, `remove_forwardings`, and `frontier` passthroughs

Text documents compact through the underlying sequence without importing `lattice_sequence`: stable tombstones are dropped and stable grapheme runs merge into compact blocks. Anchor resolution resolves through forwardings for compacted graphemes; `try_resolve_anchor` returns `UnknownAnchorTarget` for anchors whose forwarding entry the host has expired — treat it as "re-anchor".


### Changed

#### Refactor grapheme/range logic onto lattice_text_core

Internal-only change: the multi-grapheme insert/delete fold loops and the substring slice helper now delegate to the shared `lattice_text_core` package. Public API and behavior are unchanged.


### Performance

#### Batch multi-grapheme inserts into a single sequence operation

Inserting or pasting a string now issues one batched backend insert covering every grapheme instead of one insert (and one delta merge) per grapheme, removing a large multiplier from building or pasting text.
