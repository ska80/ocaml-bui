open Bui
module W = Widget
module V = Value

let initial = Color.rgba ~r:1. ~g:0. ~b:0. ~a:0.5

let with_view init update view use =
  Offscreen.with_view ~width:320 ~height:420 ~init ~update view use

let swatch value on_change = W.swatch ~label:"Accent" ~value ~on_change ()

(* At scale 1, a 320 px swatch at y=0 opens its picker just below y=20. *)
let open_picker t y = Offscreen.click t ~x:12 ~y:(y + 10)

let start_dropper t y = Offscreen.click t ~x:302 ~y:(y + 304)

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_channels () =
  let color = Color.rgb ~r:0.25 ~g:0.5 ~b:0.75 in
  assert (Color.channels color = (0.25, 0.5, 0.75, 1.));
  assert (Color.equal color (Color.rgba ~r:0.25 ~g:0.5 ~b:0.75 ~a:1.));
  expect_invalid (fun () -> Color.rgb ~r:nan ~g:0. ~b:0.);
  expect_invalid (fun () -> Color.rgb ~r:0. ~g:infinity ~b:0.);
  expect_invalid (fun () -> Color.rgb ~r:0. ~g:0. ~b:(-0.1));
  expect_invalid (fun () -> Color.rgba ~r:0. ~g:0. ~b:0. ~a:1.1)

let test_live_picker () =
  let view = W.column [ swatch (V.from_model fst) Fun.id ] in
  let update (_, edits) color = App.Continue (color, color :: edits) in
  with_view (initial, []) update view (fun t ->
      open_picker t 0;
      Offscreen.drag t ~from:(146, 103) ~to_:(176, 103);
      let current, edits = Offscreen.model t in
      (match List.rev edits with
      | [ first; last ] ->
          assert (Color.channels first = (1., 1., 1., 0.5));
          assert (not (Color.equal first last));
          assert (Color.equal current last)
      | _ -> failwith "Expected separate color snapshots for press and drag");
      (* The model accepted both colors, so the picker's alpha slider is still present. *)
      Offscreen.drag t ~from:(40, 280) ~to_:(140, 280);
      let after, edits = Offscreen.model t in
      let r, g, b, a = Color.channels current in
      let r', g', b', a' = Color.channels after in
      assert (List.length edits = 3);
      assert ((r, g, b) = (r', g', b') && a' > a))

let test_rejected_color_closes_picker () =
  let view = W.column [ swatch (V.from_model fst) Fun.id ] in
  let reject (color, edits) changed = App.Continue (color, changed :: edits) in
  with_view (initial, []) reject view (fun t ->
      open_picker t 0;
      Offscreen.click t ~x:146 ~y:103;
      let color, edits = Offscreen.model t in
      assert (Color.equal color initial);
      assert (List.length edits = 1);
      Offscreen.click t ~x:176 ~y:103;
      assert (List.length (snd (Offscreen.model t)) = 1);
      open_picker t 0;
      Offscreen.click t ~x:146 ~y:103;
      assert (List.length (snd (Offscreen.model t)) = 2))

let test_eyedropper () =
  let view = W.column [ swatch (V.const initial) Fun.id ] in
  let update events color = App.Continue (color :: events) in
  with_view [] update view (fun t ->
      open_picker t 0;
      start_dropper t 0;
      Offscreen.click t ~x:12 ~y:380;
      match Offscreen.model t with
      | [ sample ] ->
          let r, g, b, a = Color.channels sample in
          assert (r = g && g = b && a = 0.5)
      | _ -> failwith "The eyedropper did not sample the window");
  (* Ending the session must release the eyedropper and its picker. *)
  with_view [] update view (fun t ->
      open_picker t 0;
      start_dropper t 0)

let test_hide_picker () =
  let view =
    W.tabs ~equal:Bool.equal
      ~pages:
        [
          (false, "A", W.column [ swatch (V.const initial) (fun c -> `Color c) ]);
          (true, "B", W.button ~text:"Visible" ~on_click:`Clicked ());
        ]
      ~selected:(V.const false)
      ~on_change:(fun page -> `Selected page)
      ()
  in
  with_view []
    (fun events event -> App.Continue (event :: events))
    view
    (fun t ->
      open_picker t 25;
      start_dropper t 25;
      Offscreen.scroll ~ctrl:true t ~x:12 ~y:10 (Notches 1);
      (* The click must reach the new page, not the eyedropper from the old one. *)
      Offscreen.click t ~x:12 ~y:35;
      assert (Offscreen.model t = [ `Clicked; `Selected true ]))

let () =
  test_channels ();
  test_live_picker ();
  test_rejected_color_closes_picker ();
  test_eyedropper ();
  test_hide_picker ();
  print_endline "BUI color tests passed"
