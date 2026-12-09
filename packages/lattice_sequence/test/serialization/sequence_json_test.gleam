import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/string
import lattice_core/replica_id
import lattice_core/version_vector
import lattice_sequence/sequence

fn rid(id: String) {
  replica_id.new(id)
}

const empty_frontier =
  "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{}}}"

pub fn sequence_string_round_trip_simple_test() {
  let seq = {
    let assert Ok(asserted_28) =
      {
        let assert Ok(asserted_29) =
          sequence.new(rid("A"))
          |> sequence.insert(0, "h")
        asserted_29
      }
      |> sequence.insert(1, "i")
    asserted_28
  }

  json.to_string(sequence.to_json(seq, json.string))
  |> sequence.from_json(decode.string)
  |> fn(actual) {
    assert actual == { Ok(seq) }
  }
}

pub fn unicode_order_concurrent_first_insert_snapshots_test() {
  let bmp = {
    let assert Ok(asserted_27) =
      sequence.new(rid("\u{e000}"))
      |> sequence.insert(0, "b")
    asserted_27
  }
  let supplementary = {
    let assert Ok(asserted_26) =
      sequence.new(rid("\u{10000}"))
      |> sequence.insert(0, "s")
    asserted_26
  }
  let anchor = {
    let assert Ok(asserted_25) = sequence.anchor_at(bmp, 0, sequence.Before)
    asserted_25
  }
  let decoded_bmp = {
    let assert Ok(asserted_24) =
      sequence.to_json(bmp, json.string)
      |> json.to_string()
      |> sequence.from_json(decode.string)
    asserted_24
  }
  let decoded_supplementary = {
    let assert Ok(asserted_23) =
      sequence.to_json(supplementary, json.string)
      |> json.to_string()
      |> sequence.from_json(decode.string)
    asserted_23
  }

  use pair <- list.each([
    #(decoded_bmp, decoded_supplementary),
    #(decoded_supplementary, decoded_bmp),
  ])
  let merged = sequence.merge(pair.0, pair.1, rid("observer"))
  let decoded = {
    let assert Ok(asserted_22) =
      sequence.to_json(merged, json.string)
      |> json.to_string()
      |> sequence.from_json(decode.string)
    asserted_22
  }
  use state <- list.each([merged, decoded])
  sequence.values(state)
  |> fn(actual) {
    assert actual == { ["b", "s"] }
  }
  sequence.resolve(state, anchor)
  |> fn(actual) {
    assert actual == { Ok(0) }
  }
}

pub fn unicode_order_concurrent_deletes_retain_minimum_op_id_test() {
  let base = {
    let assert Ok(asserted_21) =
      sequence.new(rid("base"))
      |> sequence.insert(0, "x")
    asserted_21
  }
  let #(bmp, bmp_delta) = {
    let assert Ok(asserted_20) =
      sequence.merge(sequence.new(rid("\u{e000}")), base, rid("\u{e000}"))
      |> sequence.delete_with_delta(0)
    asserted_20
  }
  let #(supplementary, supplementary_delta) = {
    let assert Ok(asserted_19) =
      sequence.merge(sequence.new(rid("\u{10000}")), base, rid("\u{10000}"))
      |> sequence.delete_with_delta(0)
    asserted_19
  }
  let op_id_decoder = {
    use replica <- decode.field("replica_id", decode.string)
    use counter <- decode.field("counter", decode.int)
    decode.success(#(replica, counter))
  }
  let deleted_ops =
    decode.at(
      ["state", "segments"],
      decode.list(decode.at(["deleted"], op_id_decoder)),
    )
  list.each(
    [#(bmp_delta, "\u{e000}"), #(supplementary_delta, "\u{10000}")],
    fn(pair) {
      sequence.to_json(pair.0, json.string)
      |> json.to_string()
      |> json.parse(deleted_ops)
      |> fn(actual) {
        assert actual == { Ok([#(pair.1, 2)]) }
      }
    },
  )

  use pair <- list.each([
    #(bmp, supplementary),
    #(supplementary, bmp),
    #(bmp, supplementary_delta),
    #(supplementary, bmp_delta),
  ])
  let merged = sequence.merge(pair.0, pair.1, rid("observer"))
  let decoded = {
    let assert Ok(asserted_18) =
      sequence.to_json(merged, json.string)
      |> json.to_string()
      |> sequence.from_json(decode.string)
    asserted_18
  }
  use state <- list.each([merged, decoded])
  sequence.values(state)
  |> fn(actual) {
    assert actual == { [] }
  }
  sequence.to_json(state, json.string)
  |> json.to_string()
  |> json.parse(deleted_ops)
  |> fn(actual) {
    assert actual == { Ok([#("\u{e000}", 2)]) }
  }
}

pub fn sequence_int_round_trip_with_tombstone_test() {
  let seq = {
    let assert Ok(asserted_15) =
      {
        let assert Ok(asserted_16) =
          {
            let assert Ok(asserted_17) =
              sequence.new(rid("A"))
              |> sequence.insert(0, 1)
            asserted_17
          }
          |> sequence.insert(1, 2)
        asserted_16
      }
      |> sequence.delete(0)
    asserted_15
  }

  json.to_string(sequence.to_json(seq, json.int))
  |> sequence.from_json(decode.int)
  |> fn(actual) {
    assert actual == { Ok(seq) }
  }
}

pub fn sequence_round_trip_compacted_state_test() {
  let seq = {
    let assert Ok(asserted_11) =
      {
        let assert Ok(asserted_12) =
          {
            let assert Ok(asserted_13) =
              {
                let assert Ok(asserted_14) =
                  sequence.new(rid("A"))
                  |> sequence.insert(0, "a")
                asserted_14
              }
              |> sequence.insert(1, "b")
            asserted_13
          }
          |> sequence.insert(2, "c")
        asserted_12
      }
      |> sequence.delete(1)
    asserted_11
  }
  let frontier = version_vector.new() |> version_vector.set_max(rid("A"), 4)
  let #(compacted, _forwardings) = sequence.compact(seq, frontier)

  json.to_string(sequence.to_json(compacted, json.string))
  |> sequence.from_json(decode.string)
  |> fn(actual) {
    assert actual == { Ok(compacted) }
  }
}

pub fn sequence_round_trip_mixed_blocks_and_items_test() {
  let base = {
    let assert Ok(asserted_8) =
      {
        let assert Ok(asserted_9) =
          {
            let assert Ok(asserted_10) =
              sequence.new(rid("A"))
              |> sequence.insert(0, "a")
            asserted_10
          }
          |> sequence.insert(1, "b")
        asserted_9
      }
      |> sequence.insert(2, "c")
    asserted_8
  }
  let frontier = version_vector.new() |> version_vector.set_max(rid("A"), 3)
  let #(compacted, _forwardings) = sequence.compact(base, frontier)
  let seq = {
    let assert Ok(asserted_7) = sequence.insert(compacted, 1, "x")
    asserted_7
  }

  json.to_string(sequence.to_json(seq, json.string))
  |> sequence.from_json(decode.string)
  |> fn(actual) {
    assert actual == { Ok(seq) }
  }
}

pub fn sequence_compacted_json_contains_block_and_forwarding_test() {
  let seq = {
    let assert Ok(asserted_4) =
      {
        let assert Ok(asserted_5) =
          {
            let assert Ok(asserted_6) =
              sequence.new(rid("A"))
              |> sequence.insert(0, "a")
            asserted_6
          }
          |> sequence.insert(1, "b")
        asserted_5
      }
      |> sequence.delete(1)
    asserted_4
  }
  let frontier = version_vector.new() |> version_vector.set_max(rid("A"), 3)
  let #(compacted, _forwardings) = sequence.compact(seq, frontier)
  let json_string = json.to_string(sequence.to_json(compacted, json.string))

  json_string
  |> string.contains("\"kind\":\"block\"")
  |> fn(value) {
    assert value
  }
  json_string
  |> string.contains("\"forwardings\":[{")
  |> fn(value) {
    assert value
  }
}

pub fn sequence_from_json_wrong_type_rejected_test() {
  let payload = "{\"type\":\"text\",\"v\":1,\"state\":{}}"
  let assert Error(_) = sequence.from_json(payload, decode.string)
}

pub fn sequence_from_json_negative_counter_rejected_test() {
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":-1,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":[]}}"

  let assert Error(_) = sequence.from_json(payload, decode.string)
}

pub fn sequence_from_json_invalid_frontier_rejected_test() {
  use frontier <- list.each([
    "{\"type\":\"g_counter\",\"v\":1,\"state\":{\"clocks\":{}}}",
    "{\"type\":\"version_vector\",\"v\":2,\"state\":{\"clocks\":{}}}",
    "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{\"A\":-1}}}",
  ])
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":0,\"frontier\":"
    <> frontier
    <> ",\"forwardings\":[],\"segments\":[]}}"

  let assert Error(_) = sequence.from_json(payload, decode.string)
}

pub fn sequence_from_json_negative_item_id_counter_rejected_test() {
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":1,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":[{\"kind\":\"item\",\"id\":{\"replica_id\":\"A\",\"counter\":-1},\"origin_left\":null,\"origin_right\":null,\"value\":\"x\",\"deleted\":null}]}}"

  let assert Error(_) = sequence.from_json(payload, decode.string)
}

pub fn sequence_from_json_unknown_segment_kind_rejected_test() {
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":1,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":[{\"kind\":\"mystery\"}]}}"

  let assert Error(_) = sequence.from_json(payload, decode.string)
}

pub fn sequence_move_json_round_trip_keeps_v1_test() {
  let seq = {
    let assert Ok(asserted_1) =
      {
        let assert Ok(asserted_2) =
          {
            let assert Ok(asserted_3) =
              sequence.new(rid("A"))
              |> sequence.insert(0, "a")
            asserted_3
          }
          |> sequence.insert(1, "b")
        asserted_2
      }
      |> sequence.move(0, 1)
    asserted_1
  }
  let json_string = json.to_string(sequence.to_json(seq, json.string))

  json_string
  |> string.contains("\"v\":1")
  |> fn(value) {
    assert value
  }
  json_string
  |> string.contains("\"move\":")
  |> fn(value) {
    assert value
  }
  json_string
  |> sequence.from_json(decode.string)
  |> fn(actual) {
    assert actual == { Ok(seq) }
  }
}

pub fn sequence_from_json_missing_move_decodes_as_no_move_test() {
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":1,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":[{\"kind\":\"item\",\"id\":{\"replica_id\":\"A\",\"counter\":1},\"origin_left\":null,\"origin_right\":null,\"value\":\"x\",\"deleted\":null}]}}"

  let assert Ok(seq) = sequence.from_json(payload, decode.string)
  assert sequence.values(seq) == ["x"]
}

pub fn sequence_from_json_unknown_version_rejected_test() {
  let payload =
    "{\"type\":\"sequence\",\"v\":4,\"state\":{\"self_id\":\"A\",\"counter\":0,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":[]}}"

  let assert Error(_) = sequence.from_json(payload, decode.string)
}

pub fn sequence_v3_requires_valid_origin_provenance_test() {
  let nil = json.null()
  let known = item_json(id_json(1), nil, nil, nil, nil)
  let encoded = allocation_snapshot(3, [known], [], version_vector.new())
  let assert Ok(_) = sequence.from_json(encoded, decode.string)
  use invalid <- list.each([
    string.replace(encoded, "\"origin_provenance\":\"known\",", ""),
    string.replace(encoded, "\"known\"", "\"guessed\""),
    string.replace(encoded, "\"known\"", "\"unknown\""),
  ])
  let assert Error(_) = sequence.from_json(invalid, decode.string)
}

pub fn sequence_v3_unknown_origins_are_null_and_frontier_covered_test() {
  let nil = json.null()
  let stable = version_vector.new() |> version_vector.set_max(rid("B"), 1)
  let unknown = item_json(id_json(1), nil, nil, id_json(2), nil)
  let encoded =
    allocation_snapshot(3, [unknown], [], stable)
    |> string.replace("\"known\"", "\"unknown\"")
  let assert Ok(decoded) = sequence.from_json(encoded, decode.string)
  let assert Ok(round_trip) =
    sequence.to_json(decoded, json.string)
    |> json.to_string()
    |> sequence.from_json(decode.string)
  assert round_trip == decoded
  let with_invented_origin =
    allocation_snapshot(
      3,
      [item_json(id_json(1), id_json(3), nil, id_json(2), nil)],
      [],
      stable,
    )
    |> string.replace("\"known\"", "\"unknown\"")
  let assert Error(_) = sequence.from_json(with_invented_origin, decode.string)
}

pub fn sequence_from_json_v1_without_moves_accepted_test() {
  // v1 stored the move-applied order, but with no move record there was no
  // overlay, so the payload's order is already the canonical base.
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":2,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":["
    <> "{\"kind\":\"item\",\"id\":{\"replica_id\":\"A\",\"counter\":1},\"origin_left\":null,"
    <> "\"origin_right\":null,\"value\":\"a\",\"deleted\":null,\"move\":null},"
    <> "{\"kind\":\"item\",\"id\":{\"replica_id\":\"A\",\"counter\":2},\"origin_left\":"
    <> "{\"replica_id\":\"A\",\"counter\":1},\"origin_right\":null,\"value\":\"b\","
    <> "\"deleted\":null,\"move\":null}]}}"

  let assert Ok(decoded) = sequence.from_json(payload, decode.string)
  assert sequence.values(decoded) == ["a", "b"]
}

pub fn sequence_from_json_v1_with_compacted_move_rejected_test() {
  // A v1 payload holding both a move record and a compacted block cannot be
  // brought into base order: the block has no origins to re-integrate the
  // mover against. The holder must resync rather than decode a state whose
  // mover would be pinned at its post-move slot.
  let payload =
    "{\"type\":\"sequence\",\"v\":1,\"state\":{\"self_id\":\"A\",\"counter\":3,\"frontier\":"
    <> empty_frontier
    <> ",\"forwardings\":[],\"segments\":["
    <> "{\"kind\":\"block\",\"first_id\":{\"replica_id\":\"A\",\"counter\":1},\"values\":[\"a\"]},"
    <> "{\"kind\":\"item\",\"id\":{\"replica_id\":\"A\",\"counter\":2},\"origin_left\":"
    <> "{\"replica_id\":\"A\",\"counter\":1},\"origin_right\":null,\"value\":\"b\","
    <> "\"deleted\":null,\"move\":{\"op_id\":{\"replica_id\":\"A\",\"counter\":3},"
    <> "\"origin_left\":null,\"origin_right\":{\"replica_id\":\"A\",\"counter\":1}}}]}}"

  let assert Error(_) = sequence.from_json(payload, decode.string)
}

fn id_json(counter: Int) -> json.Json {
  json.object([
    #("replica_id", json.string("B")),
    #("counter", json.int(counter)),
  ])
}

fn item_json(
  id: json.Json,
  left: json.Json,
  right: json.Json,
  deleted: json.Json,
  move: json.Json,
) -> json.Json {
  json.object([
    #("kind", json.string("item")),
    #("id", id),
    #("origin_provenance", json.string("known")),
    #("origin_left", left),
    #("origin_right", right),
    #("value", json.string("old")),
    #("deleted", deleted),
    #("move", move),
  ])
}

fn move_json(op: Int, left: json.Json, right: json.Json) -> json.Json {
  json.object([
    #("op_id", id_json(op)),
    #("origin_left", left),
    #("origin_right", right),
  ])
}

fn forwarding_json(id: Int, left: json.Json, right: json.Json) -> json.Json {
  json.object([
    #("id", id_json(id)),
    #("left", left),
    #("right", right),
  ])
}

fn block_json(first: json.Json, values: List(String)) -> json.Json {
  json.object([
    #("kind", json.string("block")),
    #("first_id", first),
    #("values", json.array(values, json.string)),
  ])
}

pub fn sequence_from_json_duplicate_identities_rejected_test() {
  let nil = json.null()
  let live = item_json(id_json(2), nil, nil, nil, nil)
  let deleted = item_json(id_json(2), nil, nil, id_json(5), nil)
  let block = block_json(id_json(1), ["a", "b", "c"])
  let forwarding = forwarding_json(2, nil, nil)
  use version <- list.each([1, 2, 3])
  use pair <- list.each([
    #([live, live], []),
    #([live, item_json(id_json(2), id_json(1), nil, nil, nil)], []),
    #([live, deleted], []),
    #([deleted, deleted], []),
    #([block, live], []),
    #([live, block], []),
    #([block, item_json(id_json(1), nil, nil, nil, nil)], []),
    #([item_json(id_json(3), nil, nil, nil, nil), block], []),
    #([block, deleted], []),
    #([block, block], []),
    #([block, block_json(id_json(3), ["c", "d"])], []),
    #([block_json(id_json(3), ["c", "d"]), block], []),
    #([block, block_json(id_json(2), ["b"])], []),
    #([], [forwarding, forwarding]),
    #([], [forwarding, forwarding_json(2, id_json(1), id_json(3))]),
    #([live], [forwarding]),
    #([deleted], [forwarding]),
    #([block], [forwarding]),
    #([block], [forwarding_json(1, nil, nil)]),
    #([block], [forwarding_json(3, nil, nil)]),
  ])
  let assert Error(_) =
    allocation_snapshot(version, pair.0, pair.1, version_vector.new())
    |> sequence.from_json(decode.string)
}

pub fn sequence_from_json_unique_identities_self_merge_test() {
  let nil = json.null()
  let block = block_json(id_json(1), ["a", "b"])
  let other_replica =
    json.object([
      #("replica_id", json.string("C")),
      #("counter", json.int(1)),
    ])
  use version <- list.each([1, 2, 3])
  use pair <- list.each([
    #([], []),
    #([block, block_json(id_json(3), ["c"])], []),
    #([block, block_json(other_replica, ["c"])], []),
    #([block, item_json(id_json(3), id_json(2), nil, nil, nil)], []),
    #([item_json(id_json(3), id_json(1), id_json(5), nil, nil)], []),
    #([item_json(id_json(3), nil, nil, id_json(4), nil)], []),
    #([item_json(id_json(3), nil, nil, nil, move_json(6, id_json(1), nil))], []),
    #([block], [forwarding_json(3, id_json(2), nil)]),
    #([], [forwarding_json(3, id_json(1), id_json(5))]),
    #([block_json(id_json(1), []), block], []),
  ])
  let assert Ok(loaded) =
    allocation_snapshot(version, pair.0, pair.1, version_vector.new())
    |> sequence.from_json(decode.string)
  let merged = sequence.merge(loaded, loaded, rid("A"))
  assert sequence.values(merged) == sequence.values(loaded)
  assert merged == loaded
  let assert Ok(round_trip) =
    sequence.to_json(loaded, json.string)
    |> json.to_string()
    |> sequence.from_json(decode.string)
  assert round_trip == loaded
}

pub fn sequence_from_json_sparse_delta_self_merge_test() {
  let assert Ok(base) =
    sequence.insert_many(sequence.new(rid("A")), 0, ["a", "b", "c"])
  let assert Ok(#(_, delta)) = sequence.insert_with_delta(base, 1, "x")
  use version <- list.each(["1", "2", "3"])
  let assert Ok(loaded) =
    sequence.to_json(delta, json.string)
    |> json.to_string()
    |> string.replace("\"v\":3", "\"v\":" <> version)
    |> sequence.from_json(decode.string)
  assert sequence.values(loaded) == ["x"]
  assert sequence.merge(loaded, loaded, rid("A")) == loaded
  assert sequence.values(sequence.merge(base, loaded, rid("A")))
    == ["a", "x", "b", "c"]
}

pub fn sequence_from_json_large_forwarding_table_test() {
  let forwardings =
    list.repeat(Nil, 20_000)
    |> list.index_map(fn(_, index) {
      forwarding_json(index + 1, json.null(), json.null())
    })
  let assert Ok(loaded) =
    allocation_snapshot(2, [], forwardings, version_vector.new())
    |> sequence.from_json(decode.string)
  assert sequence.values(loaded) == []
}

fn allocation_snapshot(
  version: Int,
  segments: List(json.Json),
  forwardings: List(json.Json),
  frontier: version_vector.VersionVector,
) -> String {
  json.object([
    #("type", json.string("sequence")),
    #("v", json.int(version)),
    #(
      "state",
      json.object([
        #("self_id", json.string("A")),
        #("counter", json.int(0)),
        #("segments", json.array(segments, fn(x) { x })),
        #("forwardings", json.array(forwardings, fn(x) { x })),
        #("frontier", version_vector.to_json(frontier)),
      ]),
    ),
  ])
  |> json.to_string()
}

fn assert_safe_allocation(encoded: String, expected_counter: Int) {
  let assert Ok(loaded) = sequence.from_json(encoded, decode.string)
  sequence.to_json(loaded, json.string)
  |> json.to_string()
  |> json.parse(decode.at(["state", "counter"], decode.int))
  |> fn(actual) {
    assert actual == { Ok(expected_counter) }
  }
  sequence.to_json(loaded, json.string)
  |> json.to_string()
  |> sequence.from_json(decode.string)
  |> fn(actual) {
    assert actual == { Ok(loaded) }
  }

  let rebound = sequence.merge(sequence.new(rid("B")), loaded, rid("B"))
  let assert Ok(#(_, delta)) = sequence.insert_with_delta(rebound, 0, "new")
  let assert Ok(anchor) = sequence.anchor_at(delta, 0, sequence.Before)
  let id_decoder = {
    use replica <- decode.field("replica_id", decode.string)
    use counter <- decode.field("counter", decode.int)
    decode.success(#(replica, counter))
  }
  sequence.anchor_to_json(anchor)
  |> json.to_string()
  |> json.parse(decode.at(["anchor", "id"], id_decoder))
  |> fn(actual) {
    assert actual == { Ok(#("B", expected_counter + 1)) }
  }
}

pub fn sequence_load_reconstructs_counter_from_items_operations_and_origins_test() {
  let nil = json.null()
  let cases = [
    item_json(id_json(5), nil, nil, nil, nil),
    item_json(id_json(1), nil, nil, id_json(5), nil),
    item_json(id_json(1), nil, nil, nil, move_json(5, nil, nil)),
    item_json(id_json(1), id_json(5), nil, nil, nil),
    item_json(id_json(1), nil, id_json(5), nil, nil),
    item_json(id_json(1), nil, nil, nil, move_json(2, id_json(5), nil)),
    item_json(id_json(1), nil, nil, nil, move_json(2, nil, id_json(5))),
  ]
  use version <- list.each([1, 2, 3])
  use item <- list.each(cases)
  allocation_snapshot(version, [item], [], version_vector.new())
  |> assert_safe_allocation(5)
}

pub fn sequence_load_reconstructs_counter_from_compacted_block_range_test() {
  let block =
    json.object([
      #("kind", json.string("block")),
      #("first_id", id_json(3)),
      #("values", json.array(["a", "b", "c"], json.string)),
    ])
  use version <- list.each([1, 2, 3])
  allocation_snapshot(version, [block], [], version_vector.new())
  |> assert_safe_allocation(5)
}

pub fn sequence_load_reconstructs_counter_from_forwarding_history_test() {
  let nil = json.null()
  use version <- list.each([1, 2, 3])
  use forwarding <- list.each([
    forwarding_json(5, nil, nil),
    forwarding_json(1, id_json(5), nil),
    forwarding_json(1, nil, id_json(5)),
  ])
  allocation_snapshot(version, [], [forwarding], version_vector.new())
  |> assert_safe_allocation(5)
}

pub fn sequence_load_reconstructs_counter_from_frontier_without_retained_ids_test() {
  let frontier = version_vector.new() |> version_vector.set_max(rid("B"), 5)
  use version <- list.each([1, 2, 3])
  allocation_snapshot(version, [], [], frontier)
  |> assert_safe_allocation(5)
}

pub fn sequence_load_never_reduces_a_higher_allocation_counter_test() {
  allocation_snapshot(2, [], [], version_vector.new())
  |> string.replace(
    "\"self_id\":\"A\",\"counter\":0",
    "\"self_id\":\"A\",\"counter\":100",
  )
  |> assert_safe_allocation(100)
}
