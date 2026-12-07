import gleam/dict
import gleam/dynamic/decode
import gleam/json
import gleam/list
import lattice_core/replica_id
import lattice_core/version_vector

fn rid(id: String) {
  replica_id.new(id)
}

// Version Vector round-trip tests

pub fn version_vector_to_json_simple_test() {
  let vv = version_vector.new() |> version_vector.increment(rid("A"))
  let json_str = json.to_string(version_vector.to_json(vv))
  assert version_vector.from_json(json_str) == Ok(vv)
}

pub fn version_vector_explicit_zero_round_trip_test() {
  let encoded =
    "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{\"A\":0}}}"
  let assert Ok(zero) = version_vector.from_json(encoded)
  assert json.parse(encoded, version_vector.decoder()) == Ok(zero)
  assert version_vector.to_dict(zero) == dict.from_list([#(rid("A"), 0)])
  let round_trip = json.to_string(version_vector.to_json(zero))
  assert version_vector.from_json(round_trip) == Ok(zero)
  assert !version_vector.is_empty(zero)
  assert version_vector.compare(version_vector.new(), zero)
    == version_vector.Equal
  assert version_vector.compare(zero, version_vector.new())
    == version_vector.Equal
}

pub fn version_vector_invalid_envelope_rejected_by_both_decoders_test() {
  use #(encoded, found) <- list.each([
    #(
      "{\"type\":\"g_counter\",\"v\":1,\"state\":{\"clocks\":{}}}",
      "g_counter v=1",
    ),
    #(
      "{\"type\":\"version_vector\",\"v\":2,\"state\":{\"clocks\":{}}}",
      "version_vector v=2",
    ),
  ])
  let expected =
    Error(
      json.UnableToDecode([
        decode.DecodeError(
          expected: "type=version_vector and v=1",
          found: found,
          path: [],
        ),
      ]),
    )
  assert version_vector.from_json(encoded) == expected
  assert json.parse(encoded, version_vector.decoder()) == expected
}

pub fn version_vector_from_json_negative_clocks_rejected_test() {
  use encoded <- list.each([
    "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{\"A\":-1}}}",
    "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{\"A\":2,\"B\":-5}}}",
  ])
  let assert Error(_) = version_vector.from_json(encoded)
}

pub fn version_vector_decoder_negative_clocks_rejected_test() {
  use encoded <- list.each([
    "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{\"A\":-1}}}",
    "{\"type\":\"version_vector\",\"v\":1,\"state\":{\"clocks\":{\"A\":2,\"B\":-5}}}",
  ])
  let assert Error(_) = json.parse(encoded, version_vector.decoder())
}

pub fn version_vector_decoder_preserves_replica_identities_test() {
  let clocks =
    dict.from_list([
      #(rid("\u{e000}"), 0),
      #(rid("\u{10000}"), 2),
      #(rid("\u{e9}"), 3),
      #(rid("e\u{301}"), 4),
    ])
  let vector = version_vector.from_dict(clocks)
  let encoded = version_vector.to_json(vector) |> json.to_string()
  assert version_vector.from_json(encoded) == Ok(vector)
  assert json.parse(encoded, version_vector.decoder()) == Ok(vector)
}

pub fn version_vector_round_trip_multi_replica_test() {
  let vv =
    version_vector.new()
    |> version_vector.increment(rid("A"))
    |> version_vector.increment(rid("A"))
    |> version_vector.increment(rid("B"))
    |> version_vector.increment(rid("C"))
  let json_str = json.to_string(version_vector.to_json(vv))
  assert version_vector.from_json(json_str) == Ok(vv)
}
