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
  Printf.printf "BUI theme tests passed with default %s\n" Sys.argv.(1)
