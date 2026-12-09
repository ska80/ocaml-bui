(* Copied outside the checkout by scripts/check-package.sh. *)
open Bui
module V = Value
module W = Widget

let test_values_and_native_properties () =
  let count = V.from_model Fun.id in
  let blue = Color.rgb ~r:0. ~g:0.4 ~b:1. in
  let red = Color.rgb ~r:1. ~g:0.2 ~b:0.1 in
  let mono = Histogram.single [ 0.; 1.; 0. ] in
  let rgb = Histogram.rgb [ (0., 0.5, 1.); (1., 0.5, 0.) ] in
  let caption =
    V.map2 (fun prefix n -> prefix ^ string_of_int n) (V.const "Count: ") count
  in
  let view =
    W.column ~padding:0 ~spacing:0
      [
        W.label
          ~bold:(V.map (fun n -> n > 0) count)
          ~text_scale:(V.map (fun n -> if n = 0 then 1. else 1.25) count)
          ~alignment:(V.map (fun n -> if n = 0 then W.Left else W.Right) count)
          ~color:(V.map (fun n -> if n = 0 then blue else red) count)
          caption;
        W.button ~text:"Increment" ~text_scale:(V.const 1.25)
          ~enabled:(V.map (fun n -> n < 3) count)
          ~on_click:() ();
        W.histogram (V.map (fun n -> if n mod 2 = 0 then mono else rgb) count);
      ]
  in
  Offscreen.with_view ~width:320 ~height:200 ~init:0 ~font_size:(V.const 11.)
    ~update:(fun count () -> App.Continue (count + 1))
    view
    (fun t ->
      let before = Offscreen.rgb t in
      assert (Bytes.length before = 320 * 200 * 3);
      Offscreen.click t ~x:12 ~y:30;
      assert (Offscreen.model t = 1);
      assert (not (Bytes.equal before (Offscreen.rgb t)));
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.click t ~x:12 ~y:30;
      assert (Offscreen.model t = 3))

let test_popover () =
  let editor = W.text_input ~value:(V.const "") ~on_change:Fun.id () in
  let view = W.column ~padding:0 ~spacing:0 [ W.popover ~text:"Edit" editor ] in
  Offscreen.with_view ~width:320 ~height:200 ~init:[]
    ~update:(fun seen text -> App.Continue (text :: seen))
    view
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.click t ~x:20 ~y:38;
      Offscreen.keys t [ Text "x"; Enter; Escape ];
      assert (Offscreen.model t = [ "x" ]);
      Offscreen.keys t [ Text "hidden" ];
      assert (Offscreen.model t = [ "x" ]);
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.click t ~x:20 ~y:38;
      Offscreen.keys t [ End; Text "y" ];
      assert (Offscreen.model t = [ "xy"; "x" ]))

let test_color_curves () =
  let identity = Curve.make [ (0., 0.); (1., 1.) ] in
  let view =
    W.color_curves ~combined:(V.const identity) ~red:(V.const identity)
      ~green:(V.const identity) ~blue:(V.const identity)
      ~channel:(V.const W.Blue)
      ~on_change:(fun channel curve -> (channel, curve))
      ()
  in
  Offscreen.with_view ~width:160 ~height:160 ~init:[]
    ~update:(fun seen event -> App.Continue (event :: seen))
    view
    (fun t ->
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      match Offscreen.model t with
      | [ (W.Blue, moved); (W.Blue, inserted) ] ->
          assert (List.length (Curve.points moved) = 3);
          assert (List.length (Curve.points inserted) = 3);
          assert (not (Curve.equal moved inserted));
          Offscreen.keys t [ Delete ];
          assert (
            Offscreen.model t
            = [ (W.Blue, identity); (W.Blue, moved); (W.Blue, inserted) ])
      | _ -> failwith "Installed color curves lost channel or snapshot data")

let test_tree_toggle () =
  let off_icon = Option.get (Icon.of_name "HIDE_OFF") in
  let on_icon = Option.get (Icon.of_name "HIDE_ON") in
  let toggles =
    [
      Tree.Toggle.make ~off_icon ~on_icon
        ~value:(fun state _ -> state)
        ~on_change:(fun _ state -> state)
        ();
    ]
  in
  let view =
    W.column
      [
        W.tree_view ~rows:3 ~key:string_of_int
          ~roots:[ Tree.item ~label:"Item" 0 [] ]
          ~toggles ~selected:(V.const None)
          ~on_change:(fun _ -> failwith "Toggle input selected a row")
          ();
      ]
  in
  Offscreen.with_view ~width:200 ~height:80 ~init:false
    ~update:(fun _ state -> App.Continue state)
    view
    (fun t ->
      Offscreen.click t ~x:187 ~y:10;
      assert (Offscreen.model t);
      Offscreen.click t ~x:187 ~y:10;
      assert (not (Offscreen.model t)))

let test_keyed_tree () =
  let icon = Icon.of_name "FILE_FOLDER" in
  let view =
    W.keyed_tree_view ~rows:4 ~key:Fun.id
      ~roots:(fun (order, _) ->
        List.map
          (fun id -> Tree.item ~label:(String.uppercase_ascii id) id [])
          order)
      ~icon_of:(fun (order, _) id ->
        if id = "a" && List.length order = 3 then icon else None)
      ~selected:(V.const (Some "a"))
      ~on_change:(fun _ -> `Noop)
      ~on_rename:(fun id text -> `Rename (id, text))
      ()
  in
  let update (order, seen) = function
    | `Order order -> App.Continue (order, seen)
    | `Rename event -> App.Continue (order, event :: seen)
    | `Noop -> App.Continue (order, seen)
  in
  Offscreen.with_view ~width:200 ~height:100
    ~init:([ "a"; "b" ], [])
    ~update (W.column [ view ])
    (fun t ->
      assert (App.Inbox.post (Offscreen.inbox t) (`Order [ "b"; "a"; "c" ]));
      Offscreen.flush t;
      Offscreen.move_pointer t ~x:30 ~y:10;
      Offscreen.keys t [ F2; Text "Installed"; Enter ];
      assert (snd (Offscreen.model t) = [ ("a", "Installed") ]);
      assert (App.Inbox.post (Offscreen.inbox t) (`Order []));
      Offscreen.flush t;
      assert (App.Inbox.post (Offscreen.inbox t) (`Order [ "a" ]));
      Offscreen.flush t;
      Offscreen.click t ~x:30 ~y:10;
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (snd (Offscreen.model t) = [ ("a", "A!"); ("a", "Installed") ]))

let test_key_capture () =
  let expected = Shortcut.make ~ctrl:true (Shortcut.Named "F13") in
  let view = W.key_capture ~value:(V.const None) ~on_change:Fun.id () in
  Offscreen.with_view ~width:200 ~height:80 ~init:(None, 0)
    ~update:(fun (_, count) key -> App.Continue (Some key, count + 1))
    (W.column [ view ])
    (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ Chord expected ];
      let key, count = Offscreen.model t in
      assert (count = 1 && Option.equal Shortcut.equal key (Some expected));
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ Chord expected ];
      assert (snd (Offscreen.model t) = 1))

let test_text_selection () =
  let module S = Text_selection in
  let ink = Color.rgb ~r:0.3 ~g:0.7 ~b:1. in
  let view =
    W.text_area ~rows:3 ~value:(V.from_model fst) ~selection:(V.from_model snd)
      ~reveal:
        (V.from_model (fun (text, _) ->
             Some (Text_reveal.at (String.length text))))
      ~spans:
        (V.from_model (fun (text, _) ->
             [
               Text_span.make ~foreground:ink ~first:0
                 ~last:(String.length text) ();
             ]))
      ~on_change:(fun text -> `Text text)
      ~on_selection_change:(fun selection -> `Selection selection)
      ()
  in
  let update (text, selection) = function
    | `Text text -> App.Continue (text, selection)
    | `Selection selection -> App.Continue (text, selection)
    | `Replace -> App.Continue (S.replace ~text ~selection "é")
  in
  Offscreen.with_view ~width:200 ~height:100
    ~init:("🙂!", S.cursor 0)
    ~update view
    (fun t ->
      Offscreen.click t ~x:3 ~y:10;
      Offscreen.keys t [ Chord (Shortcut.make ~shift:true Right) ];
      let _, selection = Offscreen.model t in
      assert (S.range selection = (0, 4));
      assert (App.Inbox.post (Offscreen.inbox t) `Replace);
      Offscreen.flush t;
      let text, selection = Offscreen.model t in
      assert (text = "é!" && S.equal selection (S.cursor 2));
      Offscreen.keys t [ Text "x" ];
      let text, selection = Offscreen.model t in
      assert (text = "éx!" && S.equal selection (S.cursor 3)))

let test_keyed_list () =
  let view =
    W.keyed_list_view ~rows:3 ~items:fst ~key:Fun.id
      ~selected:(V.const (Some "alpha"))
      ~on_change:(fun _ -> failwith "A model reorder sent a selection message")
      ~on_rename:(fun item text -> `Rename (item, text))
      ()
  in
  let update (rows, seen) = function
    | `Set next -> App.Continue (next, seen)
    | `Rename event -> App.Continue (rows, event :: seen)
  in
  Offscreen.with_view ~width:200 ~height:80
    ~init:([ ("alpha", "Alpha"); ("beta", "Beta") ], [])
    ~update view
    (fun t ->
      assert (
        App.Inbox.post (Offscreen.inbox t)
          (`Set [ ("beta", "Beta"); ("alpha", "New label") ]));
      Offscreen.flush t;
      Offscreen.move_pointer t ~x:20 ~y:12;
      Offscreen.keys t [ F2; End; Text "!"; Enter ];
      assert (snd (Offscreen.model t) = [ ("alpha", "New label!") ]))

let test_keyed_grid () =
  let first = ("a", 0) and updated = ("a", 1) and second = ("b", 0) in
  let view =
    W.keyed_grid_view ~rows:2 ~items:fst ~key:fst
      ~selected:(V.const (Some first))
      ~on_change:(fun _ -> failwith "A grid reorder sent a selection message")
      ~on_activate:(fun item -> `Activate item)
      ()
  in
  let update (tiles, seen) = function
    | `Set tiles -> App.Continue (tiles, seen)
    | `Activate item -> App.Continue (tiles, item :: seen)
  in
  Offscreen.with_view ~width:200 ~height:180
    ~init:([ (first, "Alpha", None); (second, "Beta", None) ], [])
    ~update view
    (fun t ->
      let tiles =
        [
          (second, "Beta", None);
          (updated, "New alpha", Some (Color.rgb ~r:1. ~g:0. ~b:0.));
        ]
      in
      assert (App.Inbox.post (Offscreen.inbox t) (`Set tiles));
      Offscreen.flush t;
      Offscreen.move_pointer t ~x:55 ~y:30;
      Offscreen.keys t [ Enter ];
      assert (snd (Offscreen.model t) = [ updated ]))

let test_tree_expansion () =
  let roots =
    [
      Tree.item ~label:"Root" 0
        [ Tree.item ~label:"Branch" 1 [ Tree.item ~label:"Leaf" 2 [] ] ];
    ]
  in
  let view =
    W.tree_view ~key:string_of_int ~roots ~rows:3 ~selected:(V.const (Some 0))
      ~expanded_of:(fun opened item -> item = 0 || (item = 1 && opened))
      ~on_change:(fun _ -> failwith "Expansion selected another item")
      ~on_expansion_change:(fun item open_ -> (item, open_))
      ()
  in
  let update _ (item, open_) =
    assert (item = 1 && open_);
    App.Continue true
  in
  Offscreen.with_view ~width:200 ~height:100 ~init:false ~update view (fun t ->
      Offscreen.move_pointer t ~x:45 ~y:12;
      Offscreen.keys t [ Chord (Shortcut.make ~shift:true Right) ];
      assert (Offscreen.model t))

let () =
  assert (version () = "0.6.0");
  assert (Clipboard.get_text () = Error Clipboard.Unavailable);
  assert (Clipboard.set_text "Text" = Error Clipboard.Unavailable);
  test_values_and_native_properties ();
  test_popover ();
  test_color_curves ();
  test_tree_toggle ();
  test_keyed_tree ();
  test_key_capture ();
  test_text_selection ();
  test_keyed_list ();
  test_keyed_grid ();
  test_tree_expansion ();
  print_endline "Installed BUI consumer passed"
