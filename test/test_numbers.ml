open Bui
module W = Widget
module V = Value

let with_view init update field use =
  Offscreen.with_view ~width:160 ~height:80 ~init ~update (W.column [ field ])
    use

let click t x = Offscreen.click t ~x ~y:10

let type_number t text =
  click t 80;
  Offscreen.keys t [ Text text; Enter ]

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_float_input () =
  let field =
    W.float_input ~label:"Value" ~min:0. ~max:10. ~step:0.25 ~precision:2
      ~value:(V.from_model fst) ~on_change:Fun.id ()
  in
  let update (_, events) value = App.Continue (value, value :: events) in
  with_view (0.5, []) update field (fun t ->
      type_number t "5 / 2";
      click t 155;
      click t 4;
      Offscreen.scroll ~ctrl:true t ~x:80 ~y:10 (Notches 1);
      Offscreen.scroll t ~x:80 ~y:10 (Notches 1);
      type_number t "1 / 0";
      click t 80;
      Offscreen.keys t [ Text "7"; Escape ];
      assert (Offscreen.model t = (2.25, [ 2.25; 2.5; 2.75; 2.5 ])))

let test_int_input () =
  let field =
    W.int_input ~label:"Count" ~min:(-100) ~max:100 ~step:3
      ~value:(V.from_model fst) ~on_change:Fun.id ()
  in
  let update (_, events) value = App.Continue (value, value :: events) in
  with_view (0, []) update field (fun t ->
      type_number t "5 / 2";
      type_number t "-5 / 2";
      type_number t "4000000000";
      click t 4;
      assert (Offscreen.model t = (97, [ 97; 100; -2; 3 ])));
  let reject (old, events) value = App.Continue (old, value :: events) in
  with_view (0, []) reject field (fun t ->
      click t 155;
      click t 155;
      assert (Offscreen.model t = (0, [ 3; 3 ])));
  let high = if Sys.word_size = 64 then Int64.to_int 2147483647L else max_int in
  let field =
    W.int_input ~label:"Count" ~min:0 ~max:high ~value:(V.from_model fst)
      ~on_change:Fun.id ()
  in
  with_view (0, []) update field (fun t ->
      type_number t "4000000000";
      assert (Offscreen.model t = (high, [ high ]));
      assert (Offscreen.render t > 0))

let test_validation () =
  let float ?step ?precision ~min ~max value =
    W.float_input ?step ?precision ~label:"Float" ~min ~max ~value
      ~on_change:Fun.id ()
  in
  expect_invalid (fun () -> float ~min:0. ~max:infinity (V.const 0.));
  expect_invalid (fun () -> float ~min:1. ~max:0. (V.const 0.));
  expect_invalid (fun () -> float ~min:0. ~max:1. ~step:nan (V.const 0.));
  expect_invalid (fun () -> float ~min:0. ~max:1. ~step:0. (V.const 0.));
  expect_invalid (fun () -> float ~min:0. ~max:1. ~precision:17 (V.const 0.));
  let keep () _ = App.Continue () in
  expect_invalid (fun () ->
      with_view () keep (float ~min:0. ~max:1. (V.const nan)) ignore);
  let integer ?step ~min ~max value =
    W.int_input ?step ~label:"Int" ~min ~max ~value ~on_change:Fun.id ()
  in
  expect_invalid (fun () -> integer ~min:0 ~max:1 ~step:0 (V.const 0));
  expect_invalid (fun () -> integer ~min:3 ~max:3 (V.const 3));
  expect_invalid (fun () ->
      with_view () keep (integer ~min:0 ~max:1 (V.const 2)) ignore);
  if Sys.word_size = 64 then begin
    let out_of_range = Int64.to_int 2147483648L in
    expect_invalid (fun () -> integer ~min:0 ~max:out_of_range (V.const 0));
    expect_invalid (fun () ->
        integer ~min:0 ~max:1 ~step:out_of_range (V.const 0))
  end

let () =
  test_float_input ();
  test_int_input ();
  test_validation ();
  print_endline "BUI numeric input tests passed"
