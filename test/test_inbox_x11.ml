open Bui
module Inbox = App.Inbox

type message = Start | Work of int | Finish

exception Update_failed

let run_session ~fail_on_finish =
  let started = Atomic.make false in
  let finished = ref false in
  let saved_inbox = ref None in
  let worker = ref None in
  let on_ready inbox =
    saved_inbox := Some inbox;
    assert (Inbox.post inbox Start);
    worker :=
      Some
        (Domain.spawn (fun () ->
             while not (Atomic.get started) do
               Unix.sleepf 0.005
             done;
             (* Let the window wait for input after it handles Start. *)
             Unix.sleepf 0.25;
             assert (Inbox.post inbox (Work 1));
             assert (Inbox.post inbox (Work 2));
             assert (Inbox.post inbox Finish)))
  in
  let update seen = function
    | Start ->
        Atomic.set started true;
        App.Continue seen
    | Work n -> App.Continue (n :: seen)
    | Finish ->
        assert (seen = [ 2; 1 ]);
        finished := true;
        if fail_on_finish then raise Update_failed else App.Quit
  in
  let view = Widget.label (Value.const "Waiting for a background message") in
  Fun.protect
    ~finally:(fun () ->
      (* Release the worker even if the window closes before it handles Start. *)
      Atomic.set started true;
      Option.iter Domain.join !worker)
    (fun () ->
      match
        App.run ~gpu:false ~title:"BUI inbox wake test" ~width:320 ~height:80
          ~init:[] ~update ~on_ready view
      with
      | () when not fail_on_finish -> ()
      | exception Update_failed when fail_on_finish -> ()
      | () -> failwith "Expected an exception from update");
  assert !finished;
  assert (not (Inbox.post (Option.get !saved_inbox) (Work 3)))

let test_window_size () =
  let saved = ref None in
  let finished = ref false in
  let on_ready inbox =
    saved := Some inbox;
    assert (Inbox.post inbox `Check)
  in
  let update sizes = function
    | `Size size -> App.Continue (size :: sizes)
    | `Check ->
        assert (sizes = [ (320, 80) ]);
        assert (Inbox.post (Option.get !saved) `Finish);
        App.Continue sizes
    | `Finish ->
        (* The root becomes taller after the first batch, but the window
           itself is unchanged. Do not deliver another size. *)
        assert (sizes = [ (320, 80) ]);
        finished := true;
        App.Quit
  in
  let view =
    Widget.keyed_column
      ~keys:(fun sizes ->
        List.init (if sizes = [] then 1 else 12) string_of_int)
      ~item:(fun key -> Widget.label (Value.const key))
      ()
  in
  App.run ~gpu:false ~title:"BUI window size test" ~width:320 ~height:80
    ~init:[] ~update ~on_ready
    ~on_resize:(fun ~width ~height -> `Size (width, height))
    view;
  assert !finished

let () =
  test_window_size ();
  run_session ~fail_on_finish:false;
  run_session ~fail_on_finish:true;
  print_endline "BUI X11 window size and inbox tests passed"
