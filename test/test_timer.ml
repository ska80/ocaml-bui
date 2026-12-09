open Bui

let expect_invalid use =
  match use () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected an invalid timer to be rejected"

let test_delays () =
  List.iter
    (fun milliseconds ->
      expect_invalid (fun () -> Timer.after ~milliseconds ());
      expect_invalid (fun () -> Timer.every ~milliseconds ()))
    [ min_int; -1; 0; max_int ];
  ignore (Timer.after ~milliseconds:1 ());
  ignore (Timer.every ~milliseconds:2_147_483_647 ())

let test_limit () =
  let timer = Timer.after ~milliseconds:1 () in
  expect_invalid (fun () ->
      App.run
        ~timers:(List.init 17 (fun _ -> (timer, ())))
        ~title:"Timer limit" ~width:160 ~height:80 ~init:()
        ~update:(fun () () -> App.Quit)
        (Widget.label (Value.const "Timers")))

exception Projection_failed

let test_projection_cleanup () =
  let reads = ref 0 in
  let timer =
    Timer.every ~milliseconds:10
      ~enabled:
        (Value.from_model (fun () ->
             incr reads;
             raise Projection_failed))
      ()
  in
  assert (!reads = 0);
  (match
     App.run
       ~timers:[ (timer, ()) ]
       ~title:"Timer projection" ~width:160 ~height:80 ~init:()
       ~update:(fun () () -> App.Quit)
       (Widget.label (Value.const "Timers"))
   with
  | exception Projection_failed -> ()
  | _ -> failwith "Expected the timer projection to fail before a window opens");
  assert (!reads = 1);
  Offscreen.with_view ~width:160 ~height:80 ~init:()
    ~update:(fun () () -> App.Continue ())
    (Widget.label (Value.const "A later session works"))
    (fun view -> ignore (Offscreen.rgb view))

let () =
  test_delays ();
  test_limit ();
  test_projection_cleanup ();
  print_endline "BUI timer validation tests passed"
