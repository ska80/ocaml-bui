open Bui
module W = Widget
module V = Value

let width, height = (80, 60)

let with_view ?theme init update view use =
  Offscreen.with_view ?theme ~width ~height ~init ~update view use

let background t =
  Bytes.sub_string (Offscreen.rgb t) (((width * height) - 1) * 3) 3

let keep () _ = App.Continue ()

let snapshot ?theme () = with_view ?theme () keep (W.column []) background

let opposite = function
  | Theme.Dark -> Theme.Light
  | Theme.Light -> Theme.Dark

let test_focus_and_redraw ~initial ~first ~second =
  let reads = ref 0 in
  let theme =
    V.from_model (fun (appearance, _) ->
        incr reads;
        appearance)
  in
  let view =
    W.column [ W.text_input ~value:(V.const "") ~on_change:Fun.id () ]
  in
  let update (appearance, _) text =
    App.Continue ((if text = "x" then opposite appearance else appearance), text)
  in
  with_view ~theme (initial, "") update view (fun t ->
      assert (background t = first);
      assert (Offscreen.render t = 0);
      assert (!reads = 1);
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ Text "x" ];
      assert (background t = second);
      assert (!reads = 2);
      Offscreen.keys t [ Text "y" ];
      assert (Offscreen.model t = (opposite initial, "xy"));
      assert (background t = second))

let test_exception_restore ~theme ~baseline =
  let theme = V.const theme in
  let invalid_view = W.label (V.const "invalid\000label") in
  (match with_view ~theme () keep invalid_view ignore with
  | exception Invalid_argument _ -> ()
  | () -> failwith "Expected a mount error");
  assert (snapshot () = baseline);
  let view = W.button ~text:"Raise" ~on_click:() () in
  (match
     with_view ~theme ()
       (fun () () -> raise Exit)
       view
       (fun t -> Offscreen.click t ~x:12 ~y:10)
   with
  | exception Exit -> ()
  | () -> failwith "Expected the update to raise");
  assert (snapshot () = baseline)

let caption () = W.column [ W.label (V.const "Font size") ]

let with_font ?theme ?font_size ~init ~update view use =
  Offscreen.with_view ?theme ?font_size ~width:220 ~height:100 ~init ~update
    view use

let font_frame ?theme ?font_size () =
  with_font ?theme ?font_size ~init:() ~update:keep (caption ()) Offscreen.rgb

let test_font_updates ~expected ~baseline =
  let image theme points =
    font_frame ~theme:(V.const theme) ~font_size:(V.const points) ()
  in
  let cases =
    [
      (expected, 6.);
      (expected, 14.);
      (opposite expected, 14.);
      (expected, 14.);
      (expected, 9.);
    ]
  in
  let frames = List.map (fun (theme, points) -> image theme points) cases in
  assert (not (Bytes.equal (image expected 6.) (image expected 14.)));
  with_font ~theme:(V.from_model fst) ~font_size:(V.from_model snd)
    ~init:(expected, 11.)
    ~update:(fun _ appearance -> App.Continue appearance)
    (caption ())
    (fun t ->
      List.iter2
        (fun appearance frame ->
          assert (App.Inbox.post (Offscreen.inbox t) appearance);
          Offscreen.flush t;
          assert (Bytes.equal frame (Offscreen.rgb t)))
        cases frames);
  assert (Bytes.equal baseline (font_frame ()))

let test_font_editor () =
  let view =
    W.column ~padding:0 ~spacing:0
      [
        W.text_input ~value:(V.from_model snd)
          ~on_change:(fun text -> `Edit text)
          ();
      ]
  in
  let update (points, text) = function
    | `Edit text -> App.Continue (points, text)
    | `Font points -> App.Continue (points, text)
  in
  let start points font_size =
    with_font ~font_size ~init:(points, "MMMM") ~update view
  in
  let click_and_edit t =
    Offscreen.click t ~x:28 ~y:10;
    Offscreen.keys t [ Text "!" ];
    snd (Offscreen.model t)
  in
  let small = start 6. (V.const 6.) click_and_edit in
  let large = start 14. (V.const 14.) click_and_edit in
  assert (small <> large);
  start 6. (V.from_model fst) (fun t ->
      ignore (Offscreen.rgb t);
      assert (App.Inbox.post (Offscreen.inbox t) (`Font 14.));
      Offscreen.flush t;
      (* A click in the live editor uses the new glyph widths. *)
      assert (click_and_edit t = large);
      assert (App.Inbox.post (Offscreen.inbox t) (`Font 9.));
      Offscreen.flush t;
      Offscreen.keys t [ Text "é" ];
      let at = String.index large '!' + 1 in
      let expected =
        String.sub large 0 at ^ "é"
        ^ String.sub large at (String.length large - at)
      in
      assert (Offscreen.model t = (9., expected)))

let test_font_exception_restore ~theme ~baseline =
  let expect_invalid f =
    match f () with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "Expected Invalid_argument"
  in
  List.iter
    (fun size ->
      expect_invalid (fun () ->
          font_frame ~theme:(V.const theme) ~font_size:(V.const size) ()))
    [ Float.nan; Float.infinity; 5.99; 14.01 ];
  expect_invalid (fun () ->
      with_font ~theme:(V.const theme) ~font_size:(V.const 14.) ~init:()
        ~update:keep
        (W.label (V.const "bad\000label"))
        ignore);
  assert (Bytes.equal baseline (font_frame ()));
  let view = W.button ~text:"Raise" ~on_click:`Raise () in
  let update _ = function
    | `Set points -> App.Continue points
    | `Raise -> raise Exit
  in
  (match
     with_font ~theme:(V.const theme) ~font_size:(V.from_model Fun.id) ~init:9.
       ~update view (fun t ->
         assert (App.Inbox.post (Offscreen.inbox t) (`Set 14.));
         Offscreen.flush t;
         Offscreen.click t ~x:12 ~y:10)
   with
  | exception Exit -> ()
  | () -> failwith "Expected update to raise");
  assert (Bytes.equal baseline (font_frame ()));
  with_font ~font_size:(V.from_model Fun.id) ~init:14.
    ~update:(fun _ size -> App.Continue size)
    (caption ())
    (fun t ->
      let inbox = Offscreen.inbox t in
      assert (App.Inbox.post inbox 0.);
      expect_invalid (fun () -> Offscreen.flush t);
      assert (not (App.Inbox.post inbox 11.)));
  assert (Bytes.equal baseline (font_frame ()))

let () =
  let expected =
    match Array.to_list Sys.argv with
    | [ _; "dark" ] -> Theme.Dark
    | [ _; "light" ] -> Theme.Light
    | _ -> failwith "Expected dark or light as the initial BUI_THEME"
  in
  let baseline = snapshot () in
  let dark = snapshot ~theme:(V.const Theme.Dark) () in
  let light = snapshot ~theme:(V.const Theme.Light) () in
  assert (dark <> light);
  assert (baseline = if expected = Theme.Dark then dark else light);
  assert (snapshot () = baseline);
  let first, second =
    if expected = Theme.Dark then (dark, light) else (light, dark)
  in
  (* Start with the opposite preset and finish on the default. This also
     checks that focus survives when an edit triggers a theme change. *)
  test_focus_and_redraw ~initial:(opposite expected) ~first:second ~second:first;
  assert (snapshot () = baseline);
  test_exception_restore ~theme:(opposite expected) ~baseline;
  let font_baseline = font_frame () in
  test_font_updates ~expected ~baseline:font_baseline;
  test_font_editor ();
  test_font_exception_restore ~theme:(opposite expected) ~baseline:font_baseline;
  Printf.printf "BUI theme tests passed with default %s\n" Sys.argv.(1)
