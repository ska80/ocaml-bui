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

let send_window_event helper event title =
  let pid =
    Unix.create_process helper [| helper; event; title |] Unix.stdin Unix.stdout
      Unix.stderr
  in
  match Unix.waitpid [] pid with
  | _, Unix.WEXITED 0 -> ()
  | _ -> failwith ("Could not send the native window event: " ^ event)

let test_window_close helper =
  let title suffix =
    Printf.sprintf "BUI %s close test %d" suffix (Unix.getpid ())
  in
  let send_close title = send_window_event helper "close" title in
  let view () = Widget.label (Value.const "Window close test") in
  let default_title = title "default" in
  App.run ~gpu:false ~title:default_title ~width:320 ~height:80 ~init:()
    ~update:(fun () () -> failwith "Unexpected message for default close")
    ~on_ready:(fun _ -> send_close default_title)
    (view ());
  let watched_title = title "watched" in
  let finished = ref false in
  let update requests () =
    if requests = 0 then (
      send_close watched_title;
      App.Continue 1)
    else (
      assert (requests = 1);
      finished := true;
      App.Quit)
  in
  App.run ~gpu:false ~title:watched_title ~width:320 ~height:80 ~init:0 ~update
    ~on_ready:(fun _ -> send_close watched_title)
    ~on_close_request:() (view ());
  assert !finished

let test_window_focus helper =
  let title = Printf.sprintf "BUI focus test %d" (Unix.getpid ()) in
  let checked = ref false in
  let finished = ref false in
  let on_ready inbox =
    send_window_event helper "focus-cycle" title;
    assert (Inbox.post inbox `Check)
  in
  let rec saw_cycle = function
    | true :: false :: true :: _ -> true
    | _ :: rest -> saw_cycle rest
    | [] -> false
  in
  let update seen = function
    | `Focus active ->
        assert (
          match seen with
          | previous :: _ -> previous <> active
          | [] -> true);
        App.Continue (active :: seen)
    | `Check ->
        assert (saw_cycle (List.rev seen));
        checked := true;
        send_window_event helper "close" title;
        App.Continue seen
    | `Close ->
        assert !checked;
        finished := true;
        App.Quit
  in
  App.run ~gpu:false ~title ~width:320 ~height:80 ~init:[] ~update ~on_ready
    ~on_close_request:`Close
    ~on_focus_change:(fun active -> `Focus active)
    (Widget.label (Value.const "Window focus test"));
  assert !finished

let () =
  let helper =
    match Array.to_list Sys.argv with
    | [ _; helper ] -> helper
    | _ -> failwith "Run this test with the @runtest-x11 target"
  in
  test_window_size ();
  test_window_close helper;
  test_window_focus helper;
  run_session ~fail_on_finish:false;
  run_session ~fail_on_finish:true;
  print_endline "BUI X11 window size, close, focus, and inbox tests passed"
