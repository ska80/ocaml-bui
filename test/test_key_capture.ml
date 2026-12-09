open Bui
module W = Widget
module V = Value
module S = Shortcut

type model = {
  key : S.t option;
  seen : S.t list;
  enabled : bool;
  visible : bool;
  reject : bool;
  actions : int;
}

let initial =
  {
    key = None;
    seen = [];
    enabled = true;
    visible = true;
    reject = false;
    actions = 0;
  }

let update model = function
  | `Captured key ->
      App.Continue
        {
          model with
          key = (if model.reject then model.key else Some key);
          seen = key :: model.seen;
        }
  | `Set key -> App.Continue { model with key }
  | `Enable enabled -> App.Continue { model with enabled }
  | `Show visible -> App.Continue { model with visible }
  | `Action -> App.Continue { model with actions = model.actions + 1 }
  | `Tick -> App.Continue model

let view () =
  W.key_capture
    ~enabled:(V.from_model (fun m -> m.enabled))
    ~value:(V.from_model (fun m -> m.key))
    ~on_change:(fun key -> `Captured key)
    ()

let with_view ?(init = initial) ?(shortcuts = []) element use =
  Offscreen.with_view ~shortcuts ~width:240 ~height:120 ~init ~update
    (W.column [ element ]) use

let click t = Offscreen.click t ~x:12 ~y:10

let chord = S.make ~ctrl:true ~shift:true (S.Letter 'a')

let assert_key expected actual = assert (Option.equal S.equal expected actual)

let test_capture_and_priority () =
  with_view
    ~shortcuts:[ (chord, `Action) ]
    (view ())
    (fun t ->
      click t;
      assert (App.Inbox.post (Offscreen.inbox t) `Tick);
      Offscreen.flush t;
      Offscreen.keys t [ Chord chord ];
      let model = Offscreen.model t in
      assert_key (Some chord) model.key;
      assert (List.length model.seen = 1 && model.actions = 0);
      Offscreen.keys t [ Chord chord ];
      assert ((Offscreen.model t).actions = 1);
      click t;
      Offscreen.keys t [ Chord chord ];
      assert (List.length (Offscreen.model t).seen = 1))

let test_cancel_and_modifiers () =
  let escape = S.make S.Escape in
  with_view
    ~shortcuts:[ (escape, `Action) ]
    (view ())
    (fun t ->
      click t;
      Offscreen.keys t
        [ Chord (S.make (S.Named "Shift_L")); Text "not a key"; Escape ];
      assert ((Offscreen.model t).seen = [] && (Offscreen.model t).actions = 0);
      Offscreen.keys t [ Escape ];
      assert ((Offscreen.model t).actions = 1);
      click t;
      Offscreen.keys t [ Chord (S.make (S.Named "Super_L")); Chord chord ];
      assert ((Offscreen.model t).seen = []);
      click t;
      Offscreen.click t ~x:220 ~y:100;
      Offscreen.keys t [ Chord chord ];
      assert ((Offscreen.model t).seen = []);
      click t;
      Offscreen.keys t [ Chord (S.make S.Enter) ];
      assert_key (Some (S.make S.Enter)) (Offscreen.model t).key)

let test_named_keys () =
  with_view (view ()) (fun t ->
      List.iter
        (fun key ->
          click t;
          Offscreen.keys t [ Chord key ];
          assert_key (Some key) (Offscreen.model t).key)
        [
          S.make ~shift:true (S.Named "exclam");
          S.make (S.Named "F13");
          S.make ~alt:true (S.Named "KP_Enter");
          S.make ~shift:true S.Tab;
          S.make S.Backspace;
          S.make S.Delete;
        ])

let test_model_and_rejection () =
  with_view (view ()) (fun t ->
      click t;
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (Some chord)));
      Offscreen.flush t;
      Offscreen.keys t [ Chord (S.make (S.Letter 'x')) ];
      assert ((Offscreen.model t).seen = []);
      click t;
      Offscreen.keys t [ Chord chord ];
      assert ((Offscreen.model t).seen = []);
      assert (App.Inbox.post (Offscreen.inbox t) (`Set None));
      Offscreen.flush t;
      click t;
      Offscreen.keys t [ Chord chord ];
      assert (List.length (Offscreen.model t).seen = 1));
  with_view ~init:{ initial with reject = true } (view ()) (fun t ->
      click t;
      Offscreen.keys t [ Chord chord ];
      assert_key None (Offscreen.model t).key;
      click t;
      Offscreen.keys t [ Chord chord ];
      assert (List.length (Offscreen.model t).seen = 2))

let test_hide_disable_and_popup () =
  List.iter
    (fun hide ->
      let element =
        if hide then W.visible (V.from_model (fun m -> m.visible)) (view ())
        else view ()
      in
      with_view element (fun t ->
          click t;
          let set value = if hide then `Show value else `Enable value in
          assert (App.Inbox.post (Offscreen.inbox t) (set false));
          Offscreen.flush t;
          Offscreen.keys t [ Chord chord ];
          assert ((Offscreen.model t).seen = []);
          assert (App.Inbox.post (Offscreen.inbox t) (set true));
          Offscreen.flush t;
          click t;
          Offscreen.keys t [ Chord chord ];
          assert_key (Some chord) (Offscreen.model t).key))
    [ true; false ];
  with_view
    (W.popover ~text:"Keys" (view ()))
    (fun t ->
      click t;
      Offscreen.click t ~x:20 ~y:38;
      Offscreen.click t ~x:230 ~y:110;
      click t;
      Offscreen.click t ~x:20 ~y:38;
      Offscreen.keys t [ Chord chord ];
      assert_key (Some chord) (Offscreen.model t).key)

let test_const_and_removal () =
  let element =
    W.key_capture ~value:(V.const None) ~on_change:(fun key -> `Captured key) ()
  in
  with_view element (fun t ->
      click t;
      Offscreen.keys t [ Chord chord ];
      click t;
      Offscreen.keys t [ Chord chord ];
      assert (List.length (Offscreen.model t).seen = 1));
  let element =
    W.keyed_column
      ~keys:(fun m -> if m.visible then [ "capture" ] else [])
      ~item:(fun _ -> view ())
      ()
  in
  with_view element (fun t ->
      click t;
      assert (App.Inbox.post (Offscreen.inbox t) (`Show false));
      Offscreen.flush t;
      Offscreen.keys t [ Chord chord ];
      assert ((Offscreen.model t).seen = []);
      assert (App.Inbox.post (Offscreen.inbox t) (`Show true));
      Offscreen.flush t;
      click t;
      Offscreen.keys t [ Chord chord ];
      assert_key (Some chord) (Offscreen.model t).key)

let () =
  test_capture_and_priority ();
  test_cancel_and_modifiers ();
  test_named_keys ();
  test_model_and_rejection ();
  test_hide_disable_and_popup ();
  test_const_and_removal ();
  print_endline "BUI key capture tests passed"
