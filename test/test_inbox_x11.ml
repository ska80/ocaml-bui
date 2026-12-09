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

let send_window_event ?(args = []) helper event title =
  let argv = Array.of_list (helper :: event :: title :: args) in
  let pid =
    Unix.create_process helper argv Unix.stdin Unix.stdout Unix.stderr
  in
  match Unix.waitpid [] pid with
  | _, Unix.WEXITED 0 -> ()
  | _ -> failwith ("Could not send the native window event: " ^ event)

let test_window_size helper =
  let title = Printf.sprintf "BUI window size test %d" (Unix.getpid ()) in
  let initial = (320, 80) in
  let wide = (480, 80) in
  let tall = (480, 144) in
  let compact = (360, 96) in
  let last_size = (412, 108) in
  (* The first turn changes the root layout without resizing the window. *)
  let turns =
    [
      ([], None);
      ([ wide ], Some wide);
      ([ tall ], Some tall);
      ([ tall ], None);
      ([ initial; wide; compact ], Some compact);
      ([ wide; compact ], None);
      ([ initial ], Some initial);
    ]
  in
  let resize (width, height) =
    send_window_event
      ~args:[ string_of_int width; string_of_int height ]
      helper "resize" title
  in
  let saved = ref None in
  let awaiting_last_size = ref false in
  let finished = ref false in
  let on_ready inbox =
    saved := Some inbox;
    assert (Inbox.post inbox (`Check ([ initial ], turns)))
  in
  let show_sizes sizes =
    sizes
    |> List.rev_map (fun (width, height) -> Printf.sprintf "%dx%d" width height)
    |> String.concat ", "
  in
  let update sizes = function
    | `Size size when !awaiting_last_size ->
        assert (size = last_size);
        finished := true;
        App.Quit
    | `Size size -> App.Continue (size :: sizes)
    | `Check (expected, remaining) -> (
        if sizes <> expected then
          failwith
            (Printf.sprintf "Expected X11 size messages [%s], got [%s]"
               (show_sizes expected) (show_sizes sizes));
        match remaining with
        | [] ->
            (* The final resize must be delivered without a post to the inbox. *)
            resize last_size;
            awaiting_last_size := true;
            App.Continue sizes
        | (requests, reported) :: rest ->
            (* The helpers finish before the next native turn starts. *)
            List.iter resize requests;
            let expected =
              match reported with
              | None -> expected
              | Some size -> size :: expected
            in
            assert (Inbox.post (Option.get !saved) (`Check (expected, rest)));
            App.Continue sizes)
  in
  let view =
    Widget.keyed_column
      ~keys:(fun sizes ->
        List.init (if sizes = [] then 1 else 12) string_of_int)
      ~item:(fun key -> Widget.label (Value.const key))
      ()
  in
  let width, height = initial in
  App.run ~gpu:false ~title ~width ~height ~init:[] ~update ~on_ready
    ~on_resize:(fun ~width ~height -> `Size (width, height))
    view;
  assert !finished

let test_radio_batch helper =
  let title = Printf.sprintf "BUI radio batch test %d" (Unix.getpid ()) in
  let saved = ref None in
  let finished = ref false in
  let on_ready inbox =
    saved := Some inbox;
    assert (Inbox.post inbox `Send)
  in
  let update ((selected, seen) as model) = function
    | `Send ->
        (* The first turn lays out the radios. Queue the clicks for the next turn. *)
        List.iter
          (fun y ->
            send_window_event
              ~args:[ "12"; string_of_int y ]
              helper "click" title)
          [ 32; 10; 32 ];
        assert (Inbox.post (Option.get !saved) `Check);
        App.Continue model
    | `Pick choice -> App.Continue (choice, choice :: seen)
    | `Check ->
        let ordered = List.rev seen in
        if selected <> 2 || ordered <> [ 2; 1; 2 ] then
          failwith
            (Printf.sprintf "Expected radio picks [2, 1, 2], got [%s]"
               (String.concat ", " (List.map string_of_int ordered)));
        finished := true;
        App.Quit
  in
  let view =
    Widget.radio_group ~equal:Int.equal
      ~choices:[ (1, "First"); (2, "Second") ]
      ~value:(Value.from_model fst)
      ~on_change:(fun choice -> `Pick choice)
      ()
  in
  App.run ~gpu:false ~title ~width:320 ~height:80 ~init:(1, []) ~update
    ~on_ready view;
  assert !finished

let test_tooltip helper =
  let title = Printf.sprintf "BUI tooltip test %d" (Unix.getpid ()) in
  let saved = ref None in
  let worker = ref None in
  let finished = ref false in
  let on_ready inbox =
    saved := Some inbox;
    assert (Inbox.post inbox `Start)
  in
  let update () = function
    | `Start ->
        let inbox = Option.get !saved in
        (* Leave the UI thread free to run the native tooltip timer. *)
        worker :=
          Some
            (Domain.spawn (fun () ->
                 let result =
                   try
                     send_window_event helper "tooltip-cycle" title;
                     Ok ()
                   with exn -> Error exn
                 in
                 ignore (Inbox.post inbox (`Result result))));
        App.Continue ()
    | `Result (Ok ()) ->
        finished := true;
        App.Quit
    | `Result (Error exn) -> raise exn
    | `Click -> failwith "Hovering a tooltip sent a click"
  in
  let button = Widget.button ~text:"Apply" ~on_click:`Click () in
  let view = Widget.column [ Widget.tooltip "Keep these changes." button ] in
  Fun.protect
    ~finally:(fun () -> Option.iter Domain.join !worker)
    (fun () ->
      App.run ~gpu:false ~theme:(Value.const Theme.Dark) ~title ~width:320
        ~height:100 ~init:() ~update ~on_ready view);
  assert !finished

let test_ramp_add helper =
  let title = Printf.sprintf "BUI ramp test %d" (Unix.getpid ()) in
  let dark = Color.rgb ~r:0. ~g:0. ~b:0. in
  let light = Color.rgb ~r:1. ~g:1. ~b:1. in
  let initial = Ramp.make [ (0., dark); (1., light) ] in
  let saved = ref None in
  let finished = ref false in
  let on_ready inbox =
    saved := Some inbox;
    assert (Inbox.post inbox `Add)
  in
  let update (ramp, changes) = function
    | `Add ->
        send_window_event ~args:[ "160"; "10" ] helper "ctrl-click" title;
        assert (Inbox.post (Option.get !saved) `Check);
        App.Continue (ramp, changes)
    | `Change ramp -> App.Continue (ramp, changes + 1)
    | `Check ->
        assert (changes = 1);
        let middle = Color.rgb ~r:0.5 ~g:0.5 ~b:0.5 in
        let expected =
          Ramp.make ~active:2 [ (0., dark); (1., light); (0.5, middle) ]
        in
        assert (Ramp.equal ramp expected);
        finished := true;
        App.Quit
  in
  let view =
    Widget.column
      [
        Widget.color_ramp ~value:(Value.from_model fst)
          ~on_change:(fun ramp -> `Change ramp)
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:100 ~init:(initial, 0) ~update
    ~on_ready view;
  assert !finished

let test_ramp_interpolation helper =
  let title =
    Printf.sprintf "BUI ramp interpolation test %d" (Unix.getpid ())
  in
  let black = Color.rgb ~r:0. ~g:0. ~b:0. in
  let white = Color.rgb ~r:1. ~g:1. ~b:1. in
  let initial = Ramp.make [ (0., black); (1., white) ] in
  let cases =
    [|
      (Ramp.Linear, 0.25, 53);
      (Ramp.Ease, 0.15625, 160);
      (Ramp.Constant, 0., 267);
    |]
  in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Select
  in
  let update ((index, mode, ramp, changes) as model) = function
    | `Select ->
        let _, _, x = cases.(index) in
        send_window_event ~args:[ string_of_int x; "10" ] helper "click" title;
        App.Continue model
    | `Mode mode ->
        let expected, _, _ = cases.(index) in
        assert (mode = expected);
        post `Add;
        App.Continue (index, mode, ramp, changes)
    | `Add ->
        send_window_event ~args:[ "80"; "30" ] helper "ctrl-click" title;
        App.Continue model
    | `Edit ramp ->
        post `Check;
        App.Continue (index, mode, ramp, changes + 1)
    | `Check ->
        let _, gray, _ = cases.(index) in
        let color = Color.rgb ~r:gray ~g:gray ~b:gray in
        assert (changes = 1);
        assert (
          Ramp.equal ramp
            (Ramp.make ~active:2 [ (0., black); (1., white); (0.25, color) ]));
        if index + 1 = Array.length cases then (
          finished := true;
          App.Quit)
        else (
          post `Select;
          App.Continue (index + 1, mode, initial, 0))
  in
  let mode = Value.from_model (fun (_, mode, _, _) -> mode) in
  let view =
    Widget.column ~padding:0 ~spacing:0
      [
        Widget.segmented ~label:"" ~equal:( = )
          ~choices:
            [
              (Ramp.Linear, "Linear");
              (Ramp.Ease, "Ease");
              (Ramp.Constant, "Constant");
            ]
          ~value:mode
          ~on_change:(fun mode -> `Mode mode)
          ();
        Widget.color_ramp ~interpolation:mode
          ~value:(Value.from_model (fun (_, _, ramp, _) -> ramp))
          ~on_change:(fun ramp -> `Edit ramp)
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:100
    ~init:(0, Ramp.Constant, initial, 0)
    ~update ~on_ready view;
  assert !finished

let test_curve_add helper =
  let title = Printf.sprintf "BUI curve test %d" (Unix.getpid ()) in
  let initial = Curve.make [ (0., 0.); (1., 1.) ] in
  let saved = ref None in
  let finished = ref false in
  let on_ready inbox =
    saved := Some inbox;
    assert (Inbox.post inbox `Add)
  in
  let update (curve, changes) = function
    | `Add ->
        (* Away from the diagonal, Ctrl+click uses the pointer height. *)
        send_window_event ~args:[ "160"; "40" ] helper "ctrl-click" title;
        assert (Inbox.post (Option.get !saved) `Check);
        App.Continue (curve, changes)
    | `Change curve -> App.Continue (curve, changes + 1)
    | `Check ->
        assert (changes = 1);
        let expected = Curve.make [ (0., 0.); (1., 1.); (0.5, 0.75) ] in
        assert (Curve.equal curve expected);
        finished := true;
        App.Quit
  in
  let view =
    Widget.column
      [
        Widget.curve ~value:(Value.from_model fst)
          ~on_change:(fun curve -> `Change curve)
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:200 ~init:(initial, 0) ~update
    ~on_ready view;
  assert !finished

let test_color_curve_input helper =
  let title = Printf.sprintf "BUI color curve input test %d" (Unix.getpid ()) in
  let identity = Curve.make [ (0., 0.); (1., 1.) ] in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Select
  in
  let update ((channel, blue, changes) as model) = function
    | `Select ->
        send_window_event ~args:[ "280"; "10" ] helper "click" title;
        App.Continue model
    | `Channel channel ->
        assert (channel = Widget.Blue);
        post `Add;
        App.Continue (channel, blue, changes)
    | `Add ->
        assert (channel = Widget.Blue);
        (* The selector occupies the first 20 pixels above the curve. *)
        send_window_event ~args:[ "160"; "60" ] helper "ctrl-click" title;
        App.Continue model
    | `Change (origin, curve) ->
        assert (origin = Widget.Blue);
        post `Check;
        App.Continue (channel, curve, changes + 1)
    | `Check ->
        assert (channel = Widget.Blue && changes = 1);
        assert (
          Curve.equal blue (Curve.make [ (0., 0.); (1., 1.); (0.5, 0.75) ]));
        finished := true;
        App.Quit
  in
  let channel = Value.from_model (fun (channel, _, _) -> channel) in
  let view =
    Widget.column ~padding:0 ~spacing:0
      [
        Widget.radio_group ~orientation:Widget.Horizontal ~equal:( = )
          ~choices:
            [
              (Widget.Combined, "Combined");
              (Widget.Red, "Red");
              (Widget.Green, "Green");
              (Widget.Blue, "Blue");
            ]
          ~value:channel
          ~on_change:(fun channel -> `Channel channel)
          ();
        Widget.color_curves ~combined:(Value.const identity)
          ~red:(Value.const identity) ~green:(Value.const identity)
          ~blue:(Value.from_model (fun (_, blue, _) -> blue))
          ~channel
          ~on_change:(fun channel curve -> `Change (channel, curve))
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:220
    ~init:(Widget.Combined, identity, 0)
    ~update ~on_ready view;
  assert !finished

let test_tree_columns_input helper =
  let title = Printf.sprintf "BUI tree columns test %d" (Unix.getpid ()) in
  let saved = ref None and finished = ref false in
  let barrier = ref None in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Begin
  in
  let key symbol = send_window_event ~args:[ symbol; "0" ] helper "key" title in
  let update ((name, count, renames) as model) = function
    | `Focus focused ->
        if not focused then
          Option.iter
            (fun message ->
              barrier := None;
              post message)
            !barrier;
        App.Continue model
    | `Selected -> App.Continue model
    | `Begin ->
        send_window_event ~args:[ "40"; "30" ] helper "click" title;
        key "F2";
        key "a";
        barrier := Some `Tick;
        send_window_event helper "focus-cycle" title;
        App.Continue model
    | `Tick ->
        assert (renames = []);
        post `Finish;
        App.Continue (name, count + 1, renames)
    | `Finish ->
        key "b";
        key "Return";
        App.Continue model
    | `Replace_begin ->
        key "F2";
        key "c";
        barrier := Some `Replace;
        send_window_event helper "focus-cycle" title;
        App.Continue model
    | `Replace ->
        post `Replace_finish;
        App.Continue ("Model", count, renames)
    | `Replace_finish ->
        key "F2";
        key "End";
        key "d";
        key "Return";
        App.Continue model
    | `Rename name ->
        (match renames with
        | [] ->
            assert (name = "ab");
            post `Replace_begin
        | [ "ab" ] ->
            assert (name = "Modeld");
            post `Check
        | _ -> assert false);
        App.Continue (name, count, name :: renames)
    | `Check ->
        assert (name = "Modeld" && count = 1 && renames = [ "Modeld"; "ab" ]);
        finished := true;
        App.Quit
  in
  let columns =
    [
      Tree.Column.make ~title:"Count"
        ~value:(fun (_, count, _) _ -> count)
        ~format:string_of_int ();
    ]
  in
  let icon = Icon.of_name "OUTLINER_OB_MESH" in
  let view =
    Widget.column
      [
        Widget.tree_view ~rows:3 ~key:string_of_int
          ~roots:[ Tree.item ~label:"Cube" 0 [] ]
          ~columns
          ~label_of:(fun (name, _, _) _ -> name)
          ~icon_of:(fun (_, count, _) _ -> if count = 0 then None else icon)
          ~selected:(Value.const (Some 0))
          ~on_change:(fun _ -> `Selected)
          ~on_rename:(fun _ name -> `Rename name)
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:160 ~init:("Cube", 0, []) ~update
    ~on_focus_change:(fun focused -> `Focus focused)
    ~on_ready view;
  assert !finished

let test_tree_toggle_input helper =
  let title = Printf.sprintf "BUI tree toggle test %d" (Unix.getpid ()) in
  let off_icon = Option.get (Icon.of_name "HIDE_OFF") in
  let on_icon = Option.get (Icon.of_name "HIDE_ON") in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Send
  in
  let update ((hidden, seen) as model) = function
    | `Send ->
        List.iter
          (fun y ->
            send_window_event
              ~args:[ "307"; string_of_int y ]
              helper "click" title)
          [ 10; 30; 10 ];
        post `Check;
        App.Continue model
    | `Flag (item, state) ->
        let hidden = List.filter (( <> ) item) hidden in
        App.Continue
          ((if state then item :: hidden else hidden), (item, state) :: seen)
    | `Check ->
        assert (hidden = [ 1 ]);
        assert (seen = [ (0, false); (1, true); (0, true) ]);
        finished := true;
        App.Quit
  in
  let toggles =
    [
      Tree.Toggle.make ~off_icon ~on_icon
        ~value:(fun (hidden, _) item -> List.mem item hidden)
        ~on_change:(fun item state -> `Flag (item, state))
        ();
    ]
  in
  let view =
    Widget.column
      [
        Widget.tree_view ~rows:4 ~key:string_of_int
          ~roots:[ Tree.item ~label:"Cube" 0 []; Tree.item ~label:"Light" 1 [] ]
          ~toggles ~selected:(Value.const None)
          ~on_change:(fun _ -> failwith "Toggle input changed selection")
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:140 ~init:([], []) ~update
    ~on_ready view;
  assert !finished

let test_keyed_tree_input helper =
  let title = Printf.sprintf "BUI keyed tree test %d" (Unix.getpid ()) in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Begin
  in
  let key symbol = send_window_event ~args:[ symbol; "0" ] helper "key" title in
  let update ((order, selected, seen) as model) = function
    | `Begin ->
        send_window_event ~args:[ "40"; "10" ] helper "click" title;
        key "F2";
        key "x";
        key "Return";
        App.Continue model
    | `Select id -> App.Continue (order, Some id, seen)
    | `Rename (id, text) ->
        assert (id = "a");
        (match seen with
        | [] ->
            assert (text = "x");
            post `Reorder
        | [ "x" ] ->
            assert (text = "xy");
            post `Remove
        | [ "xy"; "x" ] ->
            assert (text = "Az");
            post `Check
        | _ -> assert false);
        App.Continue (order, selected, text :: seen)
    | `Reorder ->
        post `Append;
        App.Continue ([ "b"; "a"; "c" ], selected, seen)
    | `Append ->
        key "F2";
        key "End";
        key "y";
        key "Return";
        App.Continue model
    | `Remove ->
        post `Return;
        App.Continue ([ "b"; "c" ], None, seen)
    | `Return ->
        post `Fresh;
        App.Continue ([ "a"; "b"; "c" ], Some "a", seen)
    | `Fresh ->
        key "F2";
        key "End";
        key "z";
        key "Return";
        App.Continue model
    | `Check ->
        assert (seen = [ "Az"; "xy"; "x" ]);
        finished := true;
        App.Quit
  in
  let view =
    Widget.column
      [
        Widget.keyed_tree_view ~rows:4 ~key:Fun.id
          ~roots:(fun (order, _, _) ->
            List.map
              (fun id -> Tree.item ~label:(String.uppercase_ascii id) id [])
              order)
          ~selected:(Value.from_model (fun (_, selected, _) -> selected))
          ~on_change:(fun id -> `Select id)
          ~on_rename:(fun id text -> `Rename (id, text))
          ();
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:140
    ~init:([ "a"; "b" ], Some "a", [])
    ~update ~on_ready view;
  assert !finished

let test_keyed_list_input helper =
  let title = Printf.sprintf "BUI keyed list test %d" (Unix.getpid ()) in
  let first = ("a", 0) and updated = ("a", 1) and second = ("b", 0) in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Begin
  in
  let key symbol = send_window_event ~args:[ symbol; "0" ] helper "key" title in
  let update rows = function
    | `Begin ->
        send_window_event ~args:[ "12"; "12" ] helper "click" title;
        key "F2";
        key "d";
        post `Reorder;
        App.Continue rows
    | `Reorder ->
        post `Finish;
        App.Continue [ (second, "Beta"); (updated, "New alpha") ]
    | `Finish ->
        key "Return";
        key "F2";
        key "End";
        key "x";
        key "Return";
        App.Continue rows
    | `Select _ -> failwith "A model reorder sent a list selection message"
    | `Rename (item, text) ->
        assert (item = updated && text = "New alphax");
        finished := true;
        App.Quit
  in
  let view =
    Widget.keyed_list_view ~rows:4 ~key:fst ~items:Fun.id
      ~selected:(Value.const (Some first))
      ~on_change:(fun item -> `Select item)
      ~on_rename:(fun item text -> `Rename (item, text))
      ()
  in
  App.run ~gpu:false ~title ~width:320 ~height:140
    ~init:[ (first, "Alpha"); (second, "Beta") ]
    ~update ~on_ready view;
  assert !finished

let test_keyed_grid_input helper =
  let title = Printf.sprintf "BUI keyed grid test %d" (Unix.getpid ()) in
  let first = ("a", 0) and second = ("b", 0) and updated = ("b", 1) in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Begin
  in
  let key symbol = send_window_event ~args:[ symbol; "0" ] helper "key" title in
  let update ((tiles, selected, seen) as model) = function
    | `Begin ->
        send_window_event ~args:[ "55"; "30" ] helper "click" title;
        key "Right";
        key "Return";
        App.Continue model
    | `Select selected -> App.Continue (tiles, selected, seen)
    | `Activate item ->
        (match seen with
        | [] ->
            assert (item = second && selected = Some second);
            post `Reorder
        | [ previous ] ->
            assert (previous = second && item = updated);
            post `Clear
        | _ -> failwith "Unexpected keyed grid activation");
        App.Continue (tiles, selected, item :: seen)
    | `Reorder ->
        post `Enter;
        App.Continue
          ( [ (updated, "New beta", None); (first, "Alpha", None) ],
            selected,
            seen )
    | `Enter ->
        key "Return";
        App.Continue model
    | `Clear ->
        post `Enter_empty;
        App.Continue ([], None, seen)
    | `Enter_empty ->
        key "Return";
        post `Check;
        App.Continue model
    | `Check ->
        assert (tiles = [] && selected = None && seen = [ updated; second ]);
        finished := true;
        App.Quit
  in
  let view =
    Widget.keyed_grid_view ~rows:2 ~key:fst
      ~items:(fun (tiles, _, _) -> tiles)
      ~selected:(Value.from_model (fun (_, selected, _) -> selected))
      ~on_change:(fun item -> `Select item)
      ~on_activate:(fun item -> `Activate item)
      ()
  in
  App.run ~gpu:false ~title ~width:200 ~height:180
    ~init:([ (first, "Alpha", None); (second, "Beta", None) ], Some first, [])
    ~update ~on_ready view;
  assert !finished

let test_controlled_tree_expansion helper =
  let title = Printf.sprintf "BUI tree expansion test %d" (Unix.getpid ()) in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Begin
  in
  let expand () = send_window_event ~args:[ "Right"; "2" ] helper "key" title in
  let update ((expanded, count) as model) = function
    | `Begin ->
        send_window_event ~args:[ "55"; "12" ] helper "click" title;
        expand ();
        App.Continue model
    | `Expand ("child", true) when not expanded ->
        if count = 0 then post `Reset else post `Check;
        App.Continue (true, count + 1)
    | `Reset ->
        post `Again;
        App.Continue (false, count)
    | `Again ->
        expand ();
        App.Continue model
    | `Check ->
        assert (expanded && count = 2);
        finished := true;
        App.Quit
    | _ -> failwith "Unexpected controlled tree expansion message"
  in
  let roots =
    [
      Tree.item ~label:"Root" "root"
        [
          Tree.item ~label:"Child" "child" [ Tree.item ~label:"Leaf" "leaf" [] ];
        ];
    ]
  in
  let view =
    Widget.tree_view ~rows:4 ~key:Fun.id ~roots
      ~selected:(Value.const (Some "root"))
      ~expanded_of:(fun (expanded, _) item ->
        item = "root" || (item = "child" && expanded))
      ~on_change:(fun item -> `Select item)
      ~on_expansion_change:(fun item state -> `Expand (item, state))
      ()
  in
  App.run ~gpu:false ~title ~width:320 ~height:140 ~init:(false, 0) ~update
    ~on_ready view;
  assert !finished

let test_native_timers () =
  let finished = ref false and ready = ref false in
  let enabled =
    Value.from_model (fun (_, phase, _, _) -> phase = 0 || phase = 2)
  in
  let paused = Value.from_model (fun (_, phase, _, _) -> phase = 1) in
  let stopped = Value.from_model (fun (_, phase, _, _) -> phase = 3) in
  let not_cancelled =
    Value.from_model (fun (_, _, cancelled, _) -> not cancelled)
  in
  let timers =
    [
      (Timer.every ~milliseconds:10 ~enabled (), `Tick);
      (Timer.after ~milliseconds:40 ~enabled:paused (), `Resume);
      (Timer.after ~milliseconds:40 ~enabled:stopped (), `Finish);
      (Timer.after ~milliseconds:25 ~enabled:not_cancelled (), `Cancelled);
      (Timer.after ~milliseconds:5 (), `Once);
    ]
  in
  let update (ticks, phase, cancelled, once) message =
    assert !ready;
    match message with
    | `Focus _ -> App.Continue (ticks, phase, cancelled, once)
    | `Resize (width, height) ->
        assert (width > 0 && height > 0);
        App.Continue (ticks, phase, cancelled, once)
    | `Tick ->
        assert (phase = 0 || phase = 2);
        let ticks = ticks + 1 in
        let phase = if ticks = 3 then 1 else if ticks = 5 then 3 else phase in
        App.Continue (ticks, phase, cancelled, once)
    | `Resume ->
        assert (ticks = 3 && phase = 1);
        App.Continue (ticks, 2, cancelled, once)
    | `Cancel -> App.Continue (ticks, phase, true, once)
    | `Cancelled ->
        (* A firing already queued before cancellation is permitted. *)
        assert (not cancelled);
        App.Continue (ticks, phase, cancelled, once)
    | `Once -> App.Continue (ticks, phase, cancelled, once + 1)
    | `Finish ->
        assert (ticks = 5 && phase = 3 && cancelled && once = 1);
        finished := true;
        App.Quit
  in
  let on_ready inbox =
    ready := true;
    assert (Inbox.post inbox `Cancel)
  in
  App.run ~gpu:false ~timers
    ~on_focus_change:(fun focused -> `Focus focused)
    ~on_resize:(fun ~width ~height -> `Resize (width, height))
    ~title:"BUI native timers test" ~width:320 ~height:100
    ~init:(0, 0, false, 0) ~update ~on_ready
    (Widget.label (Value.const "Native timers"));
  assert !finished;
  (* Pending repeating timers end with Quit and cannot reach a new session. *)
  let timer = Timer.every ~milliseconds:1 () in
  App.run ~gpu:false
    ~timers:[ (timer, ()) ]
    ~title:"BUI timer quit test" ~width:160 ~height:80 ~init:()
    ~update:(fun () () -> App.Quit)
    (Widget.column []);
  (match
     App.run ~gpu:false
       ~timers:[ (timer, ()) ]
       ~title:"BUI timer exception test" ~width:160 ~height:80 ~init:()
       ~update:(fun () () -> raise Update_failed)
       (Widget.column [])
   with
  | exception Update_failed -> ()
  | _ -> failwith "Expected a timer update exception");
  let done_ = ref false in
  App.run ~gpu:false
    ~timers:[ (Timer.after ~milliseconds:5 (), ()) ]
    ~title:"BUI timer next session" ~width:160 ~height:80 ~init:()
    ~update:(fun () () ->
      done_ := true;
      App.Quit)
    (Widget.column []);
  assert !done_;
  let seen_all = ref false in
  let timers = List.init 16 (fun i -> (Timer.after ~milliseconds:5 (), i)) in
  App.run ~gpu:false ~timers ~title:"BUI timer capacity test" ~width:160
    ~height:80 ~init:[]
    ~update:(fun seen i ->
      let seen = i :: seen in
      if List.length seen = 16 then (
        assert (List.sort_uniq Int.compare seen = List.init 16 Fun.id);
        seen_all := true;
        App.Quit)
      else App.Continue seen)
    (Widget.column []);
  assert !seen_all;
  let rearmed = ref false in
  let active = Value.from_model (fun (active, _, _) -> active) in
  let between = Value.from_model (fun (_, phase, _) -> phase = 1) in
  let timers =
    [
      (Timer.after ~milliseconds:5 ~enabled:active (), `Fire);
      (Timer.after ~milliseconds:5 ~enabled:between (), `Arm);
    ]
  in
  App.run ~gpu:false ~timers ~title:"BUI timer rearm test" ~width:160 ~height:80
    ~init:(true, 0, 0)
    ~update:(fun (active, phase, fired) -> function
      | `Fire ->
          assert active;
          if fired = 0 then App.Continue (false, 1, 1)
          else (
            assert (phase = 2 && fired = 1);
            rearmed := true;
            App.Quit)
      | `Arm ->
          assert ((not active) && phase = 1 && fired = 1);
          App.Continue (true, 2, fired))
    (Widget.column []);
  assert !rearmed

let test_key_capture_input helper =
  let title = Printf.sprintf "BUI key capture test %d" (Unix.getpid ()) in
  let expected = Shortcut.make ~shift:true (Shortcut.Named "exclam") in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Arm_cancel
  in
  let key symbol modifiers =
    send_window_event
      ~args:[ symbol; string_of_int modifiers ]
      helper "key" title
  in
  let update ((value, captures, actions) as model) = function
    | `Arm_cancel ->
        send_window_event ~args:[ "12"; "10" ] helper "click" title;
        send_window_event helper "focus-cycle" title;
        key "1" 2;
        App.Continue model
    | `Arm ->
        send_window_event ~args:[ "12"; "10" ] helper "click" title;
        key "Shift_L" 0;
        key "1" 2;
        App.Continue model
    | `Captured value ->
        assert (Shortcut.equal value expected);
        post `Trigger;
        App.Continue (Some value, captures + 1, actions)
    | `Trigger ->
        key "1" 2;
        App.Continue model
    | `Action ->
        if captures = 0 then (
          assert (actions = 0);
          post `Arm)
        else post `Check;
        App.Continue (value, captures, actions + 1)
    | `Check ->
        assert (captures = 1 && actions = 2);
        assert (Option.equal Shortcut.equal value (Some expected));
        finished := true;
        App.Quit
  in
  let view =
    Widget.column
      [
        Widget.key_capture
          ~value:(Value.from_model (fun (key, _, _) -> key))
          ~on_change:(fun key -> `Captured key)
          ();
      ]
  in
  App.run ~gpu:false
    ~shortcuts:[ (expected, `Action) ]
    ~title ~width:320 ~height:100 ~init:(None, 0, 0) ~update ~on_ready view;
  assert !finished

let test_text_selection_input helper =
  let module S = Text_selection in
  let title = Printf.sprintf "BUI text selection test %d" (Unix.getpid ()) in
  let tail =
    String.concat ""
      (List.init 12 (fun i -> Printf.sprintf "\nLine %d" (i + 1)))
  in
  let initial = "é🙂" ^ tail in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post `Begin
  in
  let key symbol modifiers =
    send_window_event ~args:[ symbol; modifiers ] helper "key" title
  in
  let update ((text, selection, step) as model) = function
    | `Begin ->
        send_window_event ~args:[ "3"; "10" ] helper "click" title;
        key "Right" "2";
        App.Continue model
    | `Selection selection when step = 0 ->
        assert (S.equal selection (S.make ~anchor:0 ~caret:2));
        key "a" "0";
        App.Continue (text, selection, 1)
    | `Text text when step = 1 ->
        assert (text = "a🙂" ^ tail);
        App.Continue (text, selection, 2)
    | `Selection selection when step = 2 ->
        assert (S.equal selection (S.cursor 1));
        post `Check;
        App.Continue (text, selection, 3)
    | `Check when step = 3 ->
        finished := true;
        App.Quit
    | _ -> failwith "Unexpected native text or selection message"
  in
  let background = Color.rgba ~r:0.1 ~g:0.4 ~b:0.7 ~a:0.4 in
  let view =
    Widget.text_area ~rows:3
      ~value:(Value.from_model (fun (text, _, _) -> text))
      ~spans:
        (Value.from_model (fun (text, _, _) ->
             [
               Text_span.make ~background ~first:0 ~last:(String.length text) ();
             ]))
      ~selection:(Value.from_model (fun (_, selection, _) -> selection))
      ~reveal:
        (Value.from_model (fun (text, _, step) ->
             if step = 1 then Some (Text_reveal.at (String.length text))
             else None))
      ~on_change:(fun text -> `Text text)
      ~on_selection_change:(fun selection -> `Selection selection)
      ()
  in
  App.run ~gpu:false ~title ~width:320 ~height:100
    ~font_size:
      (Value.from_model (fun (_, _, step) -> if step = 0 then 8. else 14.))
    ~init:(initial, S.cursor 0, 0)
    ~update ~on_ready view;
  assert !finished

let test_clipboard helper =
  let module C = Clipboard in
  let unavailable () =
    assert (C.get_text () = Error C.Unavailable);
    assert (C.set_text "No window" = Error C.Unavailable)
  in
  unavailable ();
  let title = Printf.sprintf "BUI clipboard test %d" (Unix.getpid ()) in
  let prefix = "Café 🙂\n" and fallback = "BUI retained text" in
  let longest =
    prefix ^ String.make (C.max_write_bytes - String.length prefix) 'x'
  in
  let other = "Text from an X11 peer: 日本語\n" in
  let exchanges =
    [
      (longest, other, Ok other);
      ("Valid text", "\255", Error C.Invalid_text);
      (fallback, "", Ok "");
    ]
  in
  let workers = ref [] and inbox = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !inbox) message) in
  let on_ready i =
    inbox := Some i;
    assert (C.set_text "" = Ok ());
    assert (C.get_text () = Ok "");
    post `Exchange
  in
  let update exchanges = function
    | `Exchange ->
        let outgoing, incoming, _ = List.hd exchanges in
        assert (C.set_text outgoing = Ok ());
        assert (C.set_text "a\000b" = Error C.Invalid_text);
        assert (C.set_text "\255" = Error C.Invalid_text);
        assert (C.set_text (longest ^ "x") = Error C.Text_too_large);
        assert (C.get_text () = Ok outgoing);
        let i = Option.get !inbox in
        let worker =
          Domain.spawn (fun () ->
              match
                send_window_event ~args:[ outgoing; incoming ] helper
                  "clipboard-exchange" title
              with
              | () -> ()
              | exception exn -> ignore (Inbox.post i (`Peer_error exn)))
        in
        workers := worker :: !workers;
        App.Continue exchanges
    | `Read -> (
        match exchanges with
        | (_, _, expected) :: remaining ->
            assert (C.get_text () = expected);
            if remaining = [] then (
              finished := true;
              App.Quit)
            else (
              post `Exchange;
              App.Continue remaining)
        | [] -> failwith "Unexpected clipboard read")
    | `Peer_error exn -> raise exn
  in
  let view () = Widget.label (Value.const "Clipboard test") in
  Fun.protect
    ~finally:(fun () -> List.iter Domain.join !workers)
    (fun () ->
      App.run ~gpu:false ~title ~width:320 ~height:100 ~init:exchanges
        ~shortcuts:[ (Shortcut.make (Function 5), `Read) ]
        ~on_ready ~update (view ()));
  assert !finished;
  unavailable ();
  let on_ready i =
    assert (C.get_text () = Ok fallback);
    assert (Inbox.post i ())
  in
  (match
     App.run ~gpu:false ~title ~width:320 ~height:100 ~init:() ~on_ready
       ~update:(fun () () -> raise Update_failed)
       (view ())
   with
  | exception Update_failed -> ()
  | () -> failwith "Expected the clipboard session update to raise");
  unavailable ()

let test_shortcut_keys helper =
  let title = Printf.sprintf "BUI shortcut keys test %d" (Unix.getpid ()) in
  let cases =
    [
      ("Return", 0, Shortcut.Enter);
      ("space", 0, Shortcut.Space);
      ("BackSpace", 0, Shortcut.Backspace);
      ("Delete", 0, Shortcut.Delete);
      ("Insert", 0, Shortcut.Insert);
      ("Tab", 0, Shortcut.Tab);
      ("Tab", 2, Shortcut.Tab);
      ("Tab", 3, Shortcut.Tab);
      ("Left", 0, Shortcut.Left);
      ("Right", 0, Shortcut.Right);
      ("Up", 0, Shortcut.Up);
      ("Down", 0, Shortcut.Down);
      ("Home", 0, Shortcut.Home);
      ("End", 0, Shortcut.End);
      ("Prior", 0, Shortcut.Page_up);
      ("Next", 0, Shortcut.Page_down);
    ]
    |> Array.of_list
  in
  let shortcuts =
    Array.to_list
      (Array.mapi
         (fun i (_, mods, key) ->
           ( Shortcut.make ~ctrl:(mods land 1 <> 0) ~shift:(mods land 2 <> 0) key,
             `Hit i ))
         cases)
  in
  let saved = ref None and finished = ref false in
  let post message = assert (Inbox.post (Option.get !saved) message) in
  let on_ready inbox =
    saved := Some inbox;
    post (`Send 0)
  in
  let update seen = function
    | `Hit i ->
        assert (seen = List.init i (fun n -> i - 1 - n));
        App.Continue (i :: seen)
    | `Send i ->
        let symbol, mods, _ = cases.(i) in
        send_window_event
          ~args:[ symbol; string_of_int mods ]
          helper "key" title;
        post (`Poll (i, 0));
        App.Continue seen
    | `Poll (i, tries) ->
        if seen = List.init (i + 1) (fun n -> i - n) then
          if i + 1 = Array.length cases then (
            finished := true;
            App.Quit)
          else (
            post (`Send (i + 1));
            App.Continue seen)
        else if tries = 100 then
          failwith (Printf.sprintf "X11 did not deliver shortcut %d" i)
        else (
          Unix.sleepf 0.005;
          post (`Poll (i, tries + 1));
          App.Continue seen)
  in
  App.run ~gpu:false ~shortcuts ~title ~width:320 ~height:100 ~init:[] ~update
    ~on_ready (Widget.column []);
  assert !finished

let test_popover_input helper =
  let title = Printf.sprintf "BUI popover input test %d" (Unix.getpid ()) in
  let saved = ref None and finished = ref false in
  let post step = assert (Inbox.post (Option.get !saved) (`Step step)) in
  let on_ready inbox =
    saved := Some inbox;
    post 0
  in
  let click x y =
    send_window_event
      ~args:[ string_of_int x; string_of_int y ]
      helper "click" title
  in
  let key symbol = send_window_event ~args:[ symbol; "0" ] helper "key" title in
  let update seen = function
    | `Edit text -> App.Continue (text :: seen)
    | `Step step ->
        (match step with
        | 0 -> click 12 10
        | 1 ->
            click 20 38;
            key "x"
        | 2 ->
            assert (seen = [ "x" ]);
            key "Return";
            key "Escape"
        | 3 -> click 12 10
        | 4 ->
            click 20 38;
            key "End";
            key "y"
        | 5 -> assert (seen = [ "xy"; "x" ])
        | _ -> assert false);
        if step = 5 then (
          finished := true;
          App.Quit)
        else (
          post (step + 1);
          App.Continue seen)
  in
  let view =
    Widget.column
      [
        Widget.popover ~text:"Edit"
          (Widget.text_input ~value:(Value.const "")
             ~on_change:(fun text -> `Edit text)
             ());
      ]
  in
  App.run ~gpu:false ~title ~width:320 ~height:200 ~init:[] ~update ~on_ready
    view;
  assert !finished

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

type shutdown = Quit | Update_error | Native_close

let run_shutdown_case helper previous shutdown =
  let module Gate = Semaphore.Binary in
  let start_posting = Gate.make false in
  let first_post = Gate.make false in
  let worker = ref None in
  let joined = ref None in
  let handled_shutdown = ref false in
  let title = Printf.sprintf "BUI inbox shutdown test %d" (Unix.getpid ()) in
  let produce inbox () =
    Gate.acquire start_posting;
    let accepted =
      Fun.protect
        ~finally:(fun () -> Gate.release first_post)
        (fun () -> Inbox.post inbox `Pending)
    in
    let rec post_more count =
      if Inbox.post inbox `Pending then (
        (* Limit queue growth if the window fails to close. *)
        if count mod 32 = 0 then Unix.sleepf 0.001;
        post_more (count + 1))
    in
    if accepted then post_more 1;
    (inbox, accepted)
  in
  let on_ready inbox =
    Option.iter (fun old -> assert (not (Inbox.post old `Pending))) previous;
    assert (Inbox.post inbox `Shutdown);
    worker := Some (Domain.spawn (produce inbox))
  in
  let update () = function
    | `Pending -> failwith "Delivered a pending message during shutdown"
    | `Shutdown -> (
        (* The first pending message arrives after this batch's inbox snapshot. *)
        Gate.release start_posting;
        Gate.acquire first_post;
        handled_shutdown := true;
        match shutdown with
        | Quit -> App.Quit
        | Update_error -> raise Update_failed
        | Native_close ->
            send_window_event helper "close" title;
            App.Continue ())
  in
  Fun.protect
    ~finally:(fun () ->
      (* Release the producer if the window closed before handling Shutdown. *)
      Gate.release start_posting;
      joined := Option.map Domain.join !worker)
    (fun () ->
      match
        App.run ~gpu:false ~title ~width:320 ~height:80 ~init:() ~update
          ~on_ready
          (Widget.label (Value.const "Inbox shutdown test"))
      with
      | () when shutdown <> Update_error -> ()
      | exception Update_failed when shutdown = Update_error -> ()
      | () -> failwith "Expected an exception from update");
  assert !handled_shutdown;
  let inbox, accepted = Option.get !joined in
  assert accepted;
  Some inbox

let () =
  let helper =
    match Array.to_list Sys.argv with
    | [ _; helper ] -> helper
    | _ -> failwith "Run this test with the @runtest-x11 target"
  in
  let input_checks () =
    test_ramp_add helper;
    test_ramp_interpolation helper;
    test_curve_add helper;
    test_color_curve_input helper;
    test_tree_columns_input helper;
    test_tree_toggle_input helper;
    test_keyed_tree_input helper;
    test_keyed_list_input helper;
    test_keyed_grid_input helper;
    test_controlled_tree_expansion helper;
    test_native_timers ();
    test_key_capture_input helper;
    test_text_selection_input helper;
    test_shortcut_keys helper;
    test_popover_input helper
  in
  if Sys.getenv_opt "BUI_X11_INPUT_ONLY" = Some "timers" then (
    test_native_timers ();
    print_endline "BUI native timer tests passed")
  else if Sys.getenv_opt "BUI_X11_INPUT_ONLY" = Some "1" then (
    input_checks ();
    print_endline "BUI X11 widget input tests passed")
  else (
    test_window_size helper;
    test_radio_batch helper;
    input_checks ();
    test_clipboard helper;
    test_tooltip helper;
    test_window_close helper;
    test_window_focus helper;
    run_session ~fail_on_finish:false;
    run_session ~fail_on_finish:true;
    let previous = ref None in
    for _ = 1 to 4 do
      previous :=
        List.fold_left (run_shutdown_case helper) !previous
          [ Quit; Update_error; Native_close ]
    done;
    print_endline "BUI X11 window, widget, and inbox tests passed")
