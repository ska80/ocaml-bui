open Bui
module W = Widget
module V = Value

let with_meter init update meter use =
  Offscreen.with_view ~width:160 ~height:40 ~init ~update (W.column [ meter ])
    use

let pixel view =
  let rgb = Offscreen.rgb view in
  let offset = ((8 * 160) + 24) * 3 in
  let channel index = Char.code (Bytes.get rgb (offset + index)) in
  (channel 0, channel 1, channel 2)

let test_threshold_colors () =
  let meter =
    W.meter ~min:0. ~max:100. ~low:40. ~high:70. ~optimum:0.
      (V.from_model Fun.id)
  in
  with_meter 25.
    (fun _ reading -> App.Continue reading)
    meter
    (fun view ->
      let inbox = Offscreen.inbox view in
      let set reading =
        assert (App.Inbox.post inbox reading);
        Offscreen.flush view
      in
      let r, g, b = pixel view in
      assert (g > r && g > b);
      set 55.;
      let r, amber_green, b = pixel view in
      assert (r > amber_green && amber_green > b);
      set 95.;
      let r, g, b = pixel view in
      assert (r > g && r > b && g < amber_green))

let test_default_optimum () =
  (* The midpoint stays finite even when adding the limits would overflow. *)
  let meter = W.meter ~min:1e308 ~max:1.1e308 (V.const 1.05e308) in
  with_meter ()
    (fun () () -> App.Continue ())
    meter
    (fun view ->
      let r, g, b = pixel view in
      assert (g > r && g > b))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected an invalid meter value to be rejected"

let test_invalid_parameters () =
  let value = V.const 0.5 in
  expect_invalid (fun () -> W.meter ~min:1. ~max:0. value);
  expect_invalid (fun () -> W.meter ~min:(-.max_float) ~max:max_float value);
  expect_invalid (fun () -> W.meter ~min:0. ~max:1. ~low:0.7 ~high:0.2 value);
  expect_invalid (fun () -> W.meter ~min:0. ~max:1. ~optimum:nan value)

let test_invalid_reading () =
  let meter = W.meter ~min:0. ~max:1. (V.from_model Fun.id) in
  with_meter 0.5
    (fun _ reading -> App.Continue reading)
    meter
    (fun view ->
      assert (App.Inbox.post (Offscreen.inbox view) 1.1);
      expect_invalid (fun () -> Offscreen.flush view))

let () =
  test_threshold_colors ();
  test_default_optimum ();
  test_invalid_parameters ();
  test_invalid_reading ();
  print_endline "BUI meter tests passed"
