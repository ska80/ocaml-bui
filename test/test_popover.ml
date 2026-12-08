open Bui
module W = Widget
module V = Value

let with_view ?shortcuts init update view use =
  Offscreen.with_view ?shortcuts ~width:320 ~height:200 ~init ~update
    (W.column ~spacing:0 [ view ])
    use

let open_popover view = Offscreen.click view ~x:12 ~y:10

let click_body view = Offscreen.click view ~x:20 ~y:38

let editor () =
  W.text_input ~value:(V.const "") ~on_change:(fun text -> `Edit text) ()

let test_button_and_closing () =
  let view =
    W.popover ~text:"Tools" (W.button ~text:"Apply" ~on_click:`Apply ())
  in
  let escape = Shortcut.make Shortcut.Escape in
  with_view
    ~shortcuts:[ (escape, `Escape) ]
    []
    (fun seen event -> App.Continue (event :: seen))
    view
    (fun t ->
      click_body t;
      assert (Offscreen.model t = []);
      open_popover t;
      assert (Offscreen.model t = []);
      click_body t;
      assert (Offscreen.model t = [ `Apply ]);
      Offscreen.keys t [ Escape ];
      assert (Offscreen.model t = [ `Apply ]);
      Offscreen.keys t [ Escape ];
      assert (Offscreen.model t = [ `Escape; `Apply ]);
      open_popover t;
      Offscreen.click t ~x:300 ~y:160;
      click_body t;
      assert (Offscreen.model t = [ `Escape; `Apply ]))

let test_editor_persistence () =
  with_view []
    (fun seen (`Edit text) -> App.Continue (text :: seen))
    (W.popover ~text:"Edit" (editor ()))
    (fun t ->
      open_popover t;
      click_body t;
      Offscreen.keys t [ Text "x"; Enter; Escape ];
      assert (Offscreen.model t = [ "x" ]);
      Offscreen.keys t [ Text "hidden" ];
      assert (Offscreen.model t = [ "x" ]);
      open_popover t;
      click_body t;
      Offscreen.keys t [ End; Text "y" ];
      assert (Offscreen.model t = [ "xy"; "x" ]))

let test_reused_body () =
  let body = editor () in
  let view =
    W.column ~spacing:0
      [ W.popover ~text:"First" body; W.popover ~text:"Second" body ]
  in
  with_view []
    (fun seen (`Edit text) -> App.Continue (text :: seen))
    view
    (fun t ->
      open_popover t;
      click_body t;
      Offscreen.keys t [ Text "x"; Enter; Escape ];
      Offscreen.click t ~x:12 ~y:30;
      Offscreen.click t ~x:20 ~y:58;
      Offscreen.keys t [ Text "y"; Enter; Escape ];
      open_popover t;
      click_body t;
      Offscreen.keys t [ End; Text "z" ];
      assert (Offscreen.model t = [ "xz"; "y"; "x" ]))

let test_hidden_model_update () =
  let view =
    W.popover ~text:"Edit"
      (W.text_input ~value:(V.from_model fst)
         ~on_change:(fun text -> `Edit text)
         ())
  in
  let update (_, seen) = function
    | `Set text -> App.Continue (text, seen)
    | `Edit text -> App.Continue (text, text :: seen)
  in
  with_view ("old", []) update view (fun t ->
      assert (App.Inbox.post (Offscreen.inbox t) (`Set "new"));
      Offscreen.flush t;
      assert (Offscreen.model t = ("new", []));
      open_popover t;
      click_body t;
      Offscreen.keys t [ End; Text "!" ];
      assert (Offscreen.model t = ("new!", [ "new!" ])))

let test_remove_open_editor () =
  let view =
    W.keyed_column
      ~keys:(fun (present, _) -> if present then [ "tools" ] else [])
      ~item:(fun _ -> W.popover ~text:"Edit" (editor ()))
      ()
  in
  let update (present, seen) = function
    | `Show present -> App.Continue (present, seen)
    | `Edit text -> App.Continue (present, text :: seen)
  in
  with_view (true, []) update view (fun t ->
      open_popover t;
      click_body t;
      assert (App.Inbox.post (Offscreen.inbox t) (`Show false));
      Offscreen.keys t [ Text "x" ];
      assert (Offscreen.model t = (false, [ "x" ]));
      Offscreen.keys t [ Text "stale" ];
      assert (Offscreen.model t = (false, [ "x" ]));
      assert (App.Inbox.post (Offscreen.inbox t) (`Show true));
      Offscreen.flush t;
      open_popover t;
      click_body t;
      Offscreen.keys t [ Text "z" ];
      assert (Offscreen.model t = (true, [ "z"; "x" ])))

let test_hide_and_disable () =
  List.iter
    (fun hide ->
      let value = V.from_model fst in
      let popover =
        if hide then W.visible value (W.popover ~text:"Edit" (editor ()))
        else W.popover ~enabled:value ~text:"Edit" (editor ())
      in
      let update (enabled, seen) = function
        | `Set enabled -> App.Continue (enabled, seen)
        | `Edit text -> App.Continue (enabled, text :: seen)
      in
      with_view (true, []) update popover (fun t ->
          open_popover t;
          click_body t;
          Offscreen.keys t [ Text "x" ];
          assert (App.Inbox.post (Offscreen.inbox t) (`Set false));
          Offscreen.flush t;
          Offscreen.keys t [ Text "stale" ];
          assert (Offscreen.model t = (false, [ "x" ]));
          open_popover t;
          click_body t;
          Offscreen.keys t [ Text "disabled" ];
          assert (Offscreen.model t = (false, [ "x" ]));
          assert (App.Inbox.post (Offscreen.inbox t) (`Set true));
          Offscreen.flush t;
          open_popover t;
          click_body t;
          Offscreen.keys t [ End; Text "y" ];
          assert (Offscreen.model t = (true, [ "xy"; "x" ]))))
    [ true; false ]

let test_keyed_body_updates () =
  let body =
    W.keyed_column ~spacing:0
      ~keys:(fun (extra, _) ->
        if extra then [ "field"; "extra" ] else [ "field" ])
      ~item:(function
        | "field" -> editor ()
        | "extra" -> W.label (V.const "Extra setting")
        | _ -> assert false)
      ()
  in
  let update (extra, seen) = function
    | `Extra -> App.Continue (true, seen)
    | `Edit text -> App.Continue (extra, text :: seen)
  in
  with_view (false, []) update (W.popover ~text:"Edit" body) (fun t ->
      open_popover t;
      click_body t;
      Offscreen.keys t [ Text "x" ];
      assert (App.Inbox.post (Offscreen.inbox t) `Extra);
      Offscreen.flush t;
      Offscreen.keys t [ Text "y" ];
      assert (Offscreen.model t = (true, [ "xy"; "x" ])))

let test_nested_menu_teardown () =
  let body =
    W.menu_button ~text:"Actions"
      ~items:[ Menu.action ~label:"Apply" `Apply ]
      ()
  in
  let view =
    W.keyed_column
      ~keys:(fun (present, _) -> if present then [ "tools" ] else [])
      ~item:(fun _ -> W.popover ~text:"Tools" body)
      ()
  in
  let update (present, seen) = function
    | `Remove -> App.Continue (false, seen)
    | `Apply -> App.Continue (present, `Apply :: seen)
  in
  with_view (true, []) update view (fun t ->
      open_popover t;
      click_body t;
      assert (App.Inbox.post (Offscreen.inbox t) `Remove);
      Offscreen.flush t;
      Offscreen.keys t [ Down; Enter ];
      assert (Offscreen.model t = (false, [])))

let () =
  test_button_and_closing ();
  test_editor_persistence ();
  test_reused_body ();
  test_hidden_model_update ();
  test_remove_open_editor ();
  test_hide_and_disable ();
  test_keyed_body_updates ();
  test_nested_menu_teardown ();
  print_endline "BUI popover tests passed"
