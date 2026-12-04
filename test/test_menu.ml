open Bui
module M = Menu
module W = Widget
module S = Shortcut

let with_view ?shortcuts init update view use =
  Offscreen.with_view ?shortcuts ~width:320 ~height:200 ~init ~update view use

let open_menu t = Offscreen.click t ~x:12 ~y:10

let reset = S.make ~ctrl:true (S.Letter 'R')

let escape = S.make S.Escape

let test_actions () =
  let menu =
    W.menu_button ~text:"Actions"
      ~items:
        [
          M.action ~label:"Unavailable" ~enabled:false `Disabled;
          M.separator;
          M.action ~label:"Reset" ~shortcut:reset `Reset;
          M.submenu ~label:"Unavailable submenu" ~enabled:false
            [ M.action ~label:"Hidden action" `Disabled ];
          M.submenu ~label:"More"
            [
              M.submenu ~label:"Tools"
                [ M.action ~label:"Nested action" `Nested ];
            ];
        ]
      ()
  in
  let view = W.column [ menu ] in
  let update events event = App.Continue (event :: events) in
  assert (S.label reset = "Ctrl+R");
  with_view [] update view (fun t ->
      Offscreen.keys t [ Chord reset ];
      assert (Offscreen.model t = []);
      open_menu t;
      Offscreen.keys t [ Down; Enter ];
      open_menu t;
      Offscreen.keys t [ Down; Down; Right; Down; Right; Down; Enter ];
      assert (Offscreen.model t = [ `Nested; `Reset ]);
      open_menu t;
      Offscreen.keys t [ Text "Hidden"; Enter ];
      assert (Offscreen.model t = [ `Nested; `Reset ]);
      Offscreen.keys t [ Escape; Text "Nested"; Enter ];
      assert (Offscreen.model t = [ `Nested; `Nested; `Reset ]));
  with_view
    ~shortcuts:[ (escape, `Escape); (reset, `Reset) ]
    [] update view
    (fun t ->
      open_menu t;
      Offscreen.keys t [ Chord reset; Chord escape ];
      assert (Offscreen.model t = []);
      Offscreen.keys t [ Chord reset; Chord escape ];
      assert (Offscreen.model t = [ `Escape; `Reset ]))

let test_remove_open_menu () =
  let hide = S.make ~ctrl:true (S.Letter 'd') in
  let view =
    W.keyed_column
      ~keys:(fun visible -> if visible then [ "menu" ] else [])
      ~item:(fun _ ->
        W.menu_button ~text:"Tools"
          ~items:
            [ M.submenu ~label:"More" [ M.action ~label:"Action" `Action ] ]
          ())
      ()
  in
  let update _ = function
    | `Hide -> App.Continue false
    | `Action -> failwith "Removed menu sent an action"
  in
  with_view
    ~shortcuts:[ (hide, `Hide) ]
    true update view
    (fun t ->
      (* Queue the removal while the menu is closed, then open it and its
       submenu before OCaml handles the removal. *)
      Offscreen.keys t [ Chord hide; Enter; Down; Right ];
      assert (not (Offscreen.model t));
      Offscreen.keys t [ Down; Enter ];
      assert (not (Offscreen.model t)))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_validation () =
  expect_invalid (fun () -> M.action ~label:"-" ());
  expect_invalid (fun () -> M.action ~label:"" ());
  expect_invalid (fun () -> M.submenu ~label:"Submenu" []);
  expect_invalid (fun () -> W.menu_button ~text:"Empty" ~items:[] ())

let () =
  test_actions ();
  test_remove_open_menu ();
  test_validation ();
  print_endline "BUI menu tests passed"
