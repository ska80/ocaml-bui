open Bui
module S = Text_selection
module V = Value
module W = Widget

let selection anchor caret = S.make ~anchor ~caret

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let with_view init update view =
  Offscreen.with_view ~width:240 ~height:160 ~init ~update view

let click_start t = Offscreen.click t ~x:3 ~y:10

let shift key = Offscreen.Chord (Shortcut.make ~shift:true key)

let ctrl key = Offscreen.Chord (Shortcut.make ~ctrl:true key)

let test_edits () =
  let text = "aé🙂\nb" in
  let backwards = selection 7 1 in
  assert (S.anchor backwards = 7 && S.caret backwards = 1);
  assert (S.range backwards = (1, 7));
  assert (not (S.equal backwards (selection 1 7)));
  assert (S.equal (selection 0 0) (S.cursor 0));
  assert (S.replace ~text ~selection:backwards "界" = ("a界\nb", S.cursor 4));
  assert (S.delete ~text ~first:3 ~last:7 = ("aé\nb", S.cursor 3));
  assert (S.insert ~text ~at:(String.length text) "!" = (text ^ "!", S.cursor 10));
  assert (S.insert ~text:"" ~at:0 "é\n" = ("é\n", S.cursor 3));
  expect_invalid (fun () -> S.cursor (-1));
  if Sys.word_size > 32 then
    expect_invalid (fun () -> S.cursor (Int64.to_int 2_147_483_648L));
  expect_invalid (fun () -> S.insert ~text ~at:100 "");
  expect_invalid (fun () -> S.delete ~text ~first:1 ~last:2);
  expect_invalid (fun () -> S.delete ~text ~first:7 ~last:3);
  expect_invalid (fun () -> S.insert ~text:"\255" ~at:0 "");
  expect_invalid (fun () -> S.insert ~text ~at:0 "\255");
  expect_invalid (fun () -> S.insert ~text ~at:0 "\000")

let test_observation () =
  let view =
    W.text_area ~rows:3 ~value:(V.const "é🙂\nβ")
      ~on_change:(fun text -> `Text text)
      ~on_selection_change:(fun selection -> `Selection selection)
      ()
  in
  with_view []
    (fun events message -> App.Continue (message :: events))
    view
    (fun t ->
      click_start t;
      Offscreen.keys t [ shift Right; shift Right ];
      let forward = `Selection (selection 0 6) in
      assert (Offscreen.model t = [ forward ]);
      Offscreen.drag t ~from:(150, 10) ~to_:(3, 10);
      let backwards = `Selection (selection 6 0) in
      assert (Offscreen.model t = [ backwards; forward ]);
      Offscreen.keys t [ ctrl End; shift Left ];
      let last = `Selection (selection 9 7) in
      assert (Offscreen.model t = [ last; backwards; forward ]);
      assert (App.Inbox.post (Offscreen.inbox t) `Posted);
      Offscreen.keys t [ Text "x"; Text "é" ];
      let expected =
        [
          `Posted;
          `Selection (S.cursor 10);
          `Text "é🙂\nxé";
          `Text "é🙂\nx";
          last;
          backwards;
          forward;
        ]
      in
      assert (Offscreen.model t = expected);
      Offscreen.keys t [ ctrl End ];
      ignore (Offscreen.rgb t);
      Offscreen.flush t;
      assert (Offscreen.model t = expected))

let test_initial_selection () =
  let view selected =
    W.text_area ~rows:3 ~value:(V.const "é") ~selection:(V.const selected)
      ~on_change:(fun _ -> assert false)
      ~on_selection_change:(fun selection -> `Selection selection)
      ()
  in
  let update events event = App.Continue (event :: events) in
  let plain = with_view [] update (view (S.cursor 0)) Offscreen.rgb in
  with_view [] update
    (view (selection 0 2))
    (fun t ->
      assert (not (Bytes.equal plain (Offscreen.rgb t)));
      Offscreen.flush t;
      assert (Offscreen.model t = []);
      click_start t;
      assert (Offscreen.model t = [ `Selection (S.cursor 0) ]);
      Offscreen.keys t [ Right ];
      assert (
        Offscreen.model t = [ `Selection (S.cursor 2); `Selection (S.cursor 0) ]))

type editor = { text : string; selection : S.t; reject : bool }

let test_model_control () =
  let initial = { text = "a"; selection = S.cursor 0; reject = true } in
  let target = { initial with text = "hé\n🙂!"; selection = selection 8 4 } in
  let view =
    W.text_area ~rows:3
      ~value:(V.from_model (fun (m, _) -> m.text))
      ~selection:(V.from_model (fun (m, _) -> m.selection))
      ~on_change:(fun text -> `Text text)
      ~on_selection_change:(fun selection -> `Selection selection)
      ()
  in
  let update (editor, seen) = function
    | `Set editor -> App.Continue (editor, [])
    | `Accept -> App.Continue ({ editor with reject = false }, [])
    | `Text text as event ->
        let editor = if editor.reject then editor else { editor with text } in
        App.Continue (editor, event :: seen)
    | `Selection selection as event ->
        let editor =
          if editor.reject then editor else { editor with selection }
        in
        App.Continue (editor, event :: seen)
  in
  with_view (initial, []) update view (fun t ->
      let post message =
        assert (App.Inbox.post (Offscreen.inbox t) message);
        Offscreen.flush t
      in
      click_start t;
      post (`Set target);
      Offscreen.flush t;
      assert (Offscreen.model t = (target, []));
      (* Shift+Right collapses this backward selection at its anchor. *)
      Offscreen.keys t [ shift Right ];
      let collapsed = [ `Selection (S.cursor 8) ] in
      assert (Offscreen.model t = (target, collapsed));
      let once = [ `Selection (S.cursor 5); `Text "hé\nX!" ] in
      Offscreen.keys t [ Text "X" ];
      assert (Offscreen.model t = (target, once @ collapsed));
      Offscreen.keys t [ Text "X" ];
      assert (Offscreen.model t = (target, once @ once @ collapsed));
      post `Accept;
      Offscreen.keys t [ Text "X" ];
      assert (snd (Offscreen.model t) = once);
      Offscreen.keys t [ Text "Y" ];
      let final, seen = Offscreen.model t in
      assert (final.text = "hé\nXY!" && S.equal final.selection (S.cursor 6));
      assert (seen = [ `Selection (S.cursor 6); `Text "hé\nXY!" ] @ once))

let test_invalid_widget_offsets () =
  let area ~text ~selection =
    W.text_area ~value:text ~selection
      ~on_change:(fun _ -> ())
      ~on_selection_change:(fun _ -> ())
      ()
  in
  let keep model () = App.Continue model in
  expect_invalid (fun () ->
      W.text_area ~value:(V.const "")
        ~selection:(V.from_model (fun () -> S.cursor 0))
        ~on_change:(fun _ -> ())
        ());
  List.iter
    (fun invalid ->
      expect_invalid (fun () ->
          with_view () keep
            (area ~text:(V.const "é") ~selection:(V.const invalid))
            ignore))
    [ selection 1 2; S.cursor 3 ];
  let view =
    area ~text:(V.from_model Fun.id)
      ~selection:(V.from_model (fun _ -> S.cursor 2))
  in
  with_view "é"
    (fun _ () -> App.Continue "a")
    view
    (fun t ->
      let inbox = Offscreen.inbox t in
      assert (App.Inbox.post inbox ());
      expect_invalid (fun () -> Offscreen.flush t);
      assert (not (App.Inbox.post inbox ())));
  with_view () keep
    (area ~text:(V.const "") ~selection:(V.const (S.cursor 0)))
    ignore

let test_watcher_lifetime () =
  let editor name =
    W.text_area ~rows:2 ~value:(V.const "abc")
      ~on_change:(fun _ -> assert false)
      ~on_selection_change:(fun selection -> `Selection (name, selection))
      ()
  in
  let popover =
    W.keyed_column ~padding:0 ~spacing:0
      ~keys:(fun (show, _) -> if show then [ "popup" ] else [])
      ~item:(fun name -> W.popover ~text:"Edit" (editor name))
      ()
  in
  let view = W.column ~padding:0 ~spacing:0 [ popover; editor "other" ] in
  let update (show, seen) = function
    | `Show show -> App.Continue (show, [])
    | `Selection _ as event -> App.Continue (show, event :: seen)
  in
  with_view (true, []) update view (fun t ->
      let post show =
        assert (App.Inbox.post (Offscreen.inbox t) (`Show show))
      in
      let select_popup () =
        Offscreen.click t ~x:12 ~y:10;
        Offscreen.click t ~x:20 ~y:38;
        Offscreen.keys t [ ctrl (Letter 'a') ];
        assert (
          List.hd (snd (Offscreen.model t)) = `Selection ("popup", selection 0 3))
      in
      select_popup ();
      post false;
      Offscreen.flush t;
      Offscreen.keys t [ Text "ignored" ];
      assert (Offscreen.model t = (false, []));
      click_start t;
      Offscreen.keys t [ shift Right ];
      assert (
        Offscreen.model t = (false, [ `Selection ("other", selection 0 1) ]));
      post true;
      Offscreen.flush t;
      select_popup ())

let () =
  test_edits ();
  test_observation ();
  test_initial_selection ();
  test_model_control ();
  test_invalid_widget_offsets ();
  test_watcher_lifetime ();
  print_endline "BUI text selection tests passed"
