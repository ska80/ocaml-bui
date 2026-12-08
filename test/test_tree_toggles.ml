open Bui
module W = Widget
module V = Value

type item = Group | Cube | Light

let key = function
  | Group -> "group"
  | Cube -> "cube"
  | Light -> "light"

let roots =
  [
    Tree.item ~label:"Group" Group [ Tree.item ~label:"Cube" Cube [] ];
    Tree.item ~label:"Light" Light [];
  ]

type event =
  | Hidden of item * bool
  | Locked of item * bool
  | Selected of item
  | Expanded of item * bool
  | Renamed of item * string

type model = {
  hidden : item list;
  locked : item list;
  selected : item option;
  reject : bool;
  enabled : bool;
  seen : event list;
}

let initial =
  {
    hidden = [];
    locked = [];
    selected = Some Cube;
    reject = false;
    enabled = true;
    seen = [];
  }

let flag items item state =
  if state then item :: List.filter (( <> ) item) items
  else List.filter (( <> ) item) items

let update model = function
  | `Event event ->
      let model =
        match event with
        | Hidden (item, state) when not model.reject ->
            { model with hidden = flag model.hidden item state }
        | Locked (item, state) when not model.reject ->
            { model with locked = flag model.locked item state }
        | Selected item -> { model with selected = Some item }
        | _ -> model
      in
      App.Continue { model with seen = event :: model.seen }
  | `Set (item, hidden, locked) ->
      App.Continue
        {
          model with
          hidden = flag model.hidden item hidden;
          locked = flag model.locked item locked;
        }
  | `Enable -> App.Continue { model with enabled = true }

let icon name =
  match Icon.of_name name with
  | Some icon -> icon
  | None -> failwith ("Missing icon " ^ name)

let toggles () =
  [
    Tree.Toggle.make ~off_icon:(icon "HIDE_OFF") ~on_icon:(icon "HIDE_ON")
      ~value:(fun m item -> List.mem item m.hidden)
      ~on_change:(fun item state -> `Event (Hidden (item, state)))
      ();
    Tree.Toggle.make ~off_icon:(icon "UNLOCKED") ~on_icon:(icon "LOCKED")
      ~value:(fun m item -> List.mem item m.locked)
      ~on_change:(fun item state -> `Event (Locked (item, state)))
      ();
  ]

let tree ?(columns = []) ?toggles:flags () =
  W.tree_view ~rows:4 ~key ~roots ~columns
    ~toggles:(Option.value flags ~default:(toggles ()))
    ~enabled:(V.from_model (fun m -> m.enabled))
    ~selected:(V.from_model (fun m -> m.selected))
    ~on_change:(fun item -> `Event (Selected item))
    ~on_rename:(fun item label -> `Event (Renamed (item, label)))
    ~on_expansion_change:(fun item state -> `Event (Expanded (item, state)))
    ()

let with_view ?(init = initial) view use =
  Offscreen.with_view ~width:320 ~height:140 ~init ~update (W.column [ view ])
    use

let test_columns_and_selection () =
  with_view (tree ()) (fun t ->
      Offscreen.click t ~x:287 ~y:10;
      Offscreen.click t ~x:307 ~y:10;
      Offscreen.click t ~x:307 ~y:10;
      let model = Offscreen.model t in
      assert (
        model.hidden = [ Group ] && model.locked = []
        && model.selected = Some Cube);
      assert (
        model.seen
        = [ Locked (Group, false); Locked (Group, true); Hidden (Group, true) ]))

let test_drag_snapshots () =
  with_view (tree ()) (fun t ->
      (* Crossing into the other icon column keeps the originating column. *)
      Offscreen.drag t ~from:(287, 10) ~to_:(307, 30);
      assert (
        (Offscreen.model t).seen = [ Hidden (Cube, true); Hidden (Group, true) ]);
      Offscreen.drag t ~from:(287, 10) ~to_:(307, 30);
      let model = Offscreen.model t in
      assert (model.hidden = [] && model.selected = Some Cube);
      assert (
        model.seen
        = [
            Hidden (Cube, false);
            Hidden (Group, false);
            Hidden (Cube, true);
            Hidden (Group, true);
          ]))

let test_model_updates () =
  with_view (tree ()) (fun t ->
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Light, true, true)));
      Offscreen.flush t;
      assert ((Offscreen.model t).seen = []);
      Offscreen.click t ~x:287 ~y:50;
      Offscreen.click t ~x:307 ~y:50;
      let model = Offscreen.model t in
      assert (model.hidden = [] && model.locked = []);
      assert (model.seen = [ Locked (Light, false); Hidden (Light, false) ]))

let test_collapsed_identity () =
  with_view (tree ()) (fun t ->
      Offscreen.click t ~x:10 ~y:10;
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Cube, true, false)));
      Offscreen.flush t;
      (* Light is visible row 1 while Cube is hidden, but keeps item index 2. *)
      Offscreen.click t ~x:287 ~y:30;
      assert (List.hd (Offscreen.model t).seen = Hidden (Light, true));
      Offscreen.click t ~x:10 ~y:10;
      Offscreen.click t ~x:287 ~y:30;
      assert (List.hd (Offscreen.model t).seen = Hidden (Cube, false));
      assert ((Offscreen.model t).selected = Some Cube))

let test_rejected_and_disabled () =
  with_view ~init:{ initial with reject = true } (tree ()) (fun t ->
      Offscreen.click t ~x:287 ~y:10;
      Offscreen.click t ~x:287 ~y:10;
      assert ((Offscreen.model t).hidden = []);
      assert (
        (Offscreen.model t).seen
        = [ Hidden (Group, true); Hidden (Group, true) ]));
  with_view ~init:{ initial with enabled = false } (tree ()) (fun t ->
      Offscreen.click t ~x:287 ~y:10;
      assert ((Offscreen.model t).seen = []);
      assert (App.Inbox.post (Offscreen.inbox t) `Enable);
      Offscreen.flush t;
      Offscreen.click t ~x:287 ~y:10;
      assert ((Offscreen.model t).seen = [ Hidden (Group, true) ]))

let test_text_columns_and_editing () =
  let columns =
    [
      Tree.Column.make ~title:"Flags"
        ~value:(fun m _ -> List.length m.hidden)
        ~format:string_of_int ();
    ]
  in
  with_view (tree ~columns ()) (fun t ->
      Offscreen.move_pointer t ~x:50 ~y:50;
      Offscreen.keys t [ F2; Text "Draft" ];
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Cube, true, true)));
      Offscreen.flush t;
      Offscreen.keys t [ Text "!"; Enter ];
      assert ((Offscreen.model t).seen = [ Renamed (Cube, "Draft!") ]);
      Offscreen.click t ~x:287 ~y:50;
      assert (List.hd (Offscreen.model t).seen = Hidden (Cube, false)))

let test_limits () =
  let flags = toggles () in
  (match tree ~toggles:(List.init 5 (fun i -> List.nth flags (i mod 2))) () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected a fifth toggle column to be rejected");
  let four = List.init 4 (fun i -> List.nth flags (i mod 2)) in
  with_view (tree ~toggles:four ()) (fun t ->
      Offscreen.click t ~x:307 ~y:10;
      assert ((Offscreen.model t).seen = [ Locked (Group, true) ]));
  let empty =
    W.tree_view ~key ~roots:[] ~toggles:flags ~selected:(V.const None)
      ~on_change:(fun item -> `Event (Selected item))
      ()
  in
  with_view empty (fun t -> ignore (Offscreen.rgb t))

let () =
  test_columns_and_selection ();
  test_drag_snapshots ();
  test_model_updates ();
  test_collapsed_identity ();
  test_rejected_and_disabled ();
  test_text_columns_and_editing ();
  test_limits ();
  print_endline "BUI tree toggle tests passed"
