# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v2.0.2 - 2026-12-10

### Fixed

#### Reject invalid version-vector JSON envelopes and negative clocks

Both `decoder()` and `from_json` require `type=version_vector`, schema version 1, and non-negative clocks, including when embedded in other CRDTs. Explicit zero clocks and replica identities are preserved.

## v2.0.1 - 2026-11-18

### Fixed

#### Treat explicit zero clocks as missing entries when comparing version vectors

## v2.0.0 - 2026-09-11

### Breaking

#### Use the same replica ID order on Erlang and JavaScript

Replica IDs now use UTF-8 byte order on both targets. This keeps equal-time register writes, sequence and text ordering, and anchors consistent. Upgrade all peers together because some JavaScript ties can select a different winner. This change cannot restore values that an older peer discarded.

## v1.0.0 - 2026-04-11


### Breaking

#### Extracted from monolithic `lattice` package into standalone `lattice_core` package

Imports change from `import lattice/version_vector` and `import lattice/dot_context` to `import lattice_core/version_vector` and `import lattice_core/dot_context`. Update all import paths accordingly. See the [packages overview](https://lattice.tylerbutler.com/packages/) for the full package structure.


### Added

#### Add `version_vector.dominates`, `version_vector.is_empty`, and `version_vector.set_max`

`dominates(a, b)` returns `True` when every clock in `a` is >= the corresponding clock in `b`. `is_empty` checks whether a version vector has no entries. `set_max(vv, rid, value)` updates a clock to the maximum of its current value and the given value, useful for building version vectors incrementally without round-tripping through `to_dict`/`from_dict`.

#### Causal context primitives for lattice CRDTs

Provides the foundational building blocks used by other lattice packages:

- **`replica_id`** — Opaque `ReplicaId` type for type-safe identification of replicas. Create with `replica_id.new("node-a")`.
- **`version_vector`** — Tracks happened-before relationships between replicas. Supports `increment`, `merge`, `compare`, `dominates`, and `is_empty`. Compare returns `Before`, `After`, `Concurrent`, or `Equal`.
- **`dot_context`** — Fine-grained causal tracking used internally by observed-remove types (`or_set`, `or_map`).

All types include JSON serialization via `to_json`/`from_json`. See the [version vectors guide](https://lattice.tylerbutler.com/advanced/version-vectors/) for details.
