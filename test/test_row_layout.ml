open Bui
module W = Widget
module V = Value

let width = 160

let with_view init update view use =
  Offscreen.with_view ~width ~height:80 ~init ~update view use

let tile ?width pixel =
  W.image ?width ~fit:Image.Fill
    (V.const (Image.rgba8 ~width:1 ~height:1 pixel))

let pixel rgb x =
  let offset = 3 * ((10 * width) + x) in
  let channel i = Bytes.get_uint8 rgb (offset + i) in
  (channel 0, channel 1, channel 2)

let test_proportions () =
  let view =
    W.row ~padding:0 ~spacing:0
      [
        W.row_weight (V.from_model Fun.id) (tile "\255\000\000\255");
        tile "\000\255\000\255";
        (* The outer weight replaces the inner projection. *)
        W.row_weight (V.const 0)
          (W.row_weight (V.from_model Fun.id)
             (tile ~width:32 "\000\000\255\255"));
      ]
  in
  with_view 1
    (fun _ weight -> App.Continue weight)
    view
    (fun t ->
      let initial = Offscreen.rgb t in
      assert (pixel initial 40 = (255, 0, 0));
      assert (pixel initial 80 = (0, 255, 0));
      assert (pixel initial 142 = (0, 0, 255));
      assert (App.Inbox.post (Offscreen.inbox t) 3);
      Offscreen.flush t;
      let updated = Offscreen.rgb t in
      assert (pixel updated 80 = (255, 0, 0));
      assert (pixel updated 110 = (0, 255, 0));
      assert (pixel updated 142 = (0, 0, 255)))

let test_focus () =
  let view =
    W.row ~padding:0 ~spacing:0
      [
        W.row_weight (V.from_model fst)
          (W.text_input ~value:(V.from_model snd)
             ~on_change:(fun text -> `Edit text)
             ());
        W.label (V.const "Status");
      ]
  in
  let update (weight, text) = function
    | `Edit text -> App.Continue (weight, text)
    | `Resize weight -> App.Continue (weight, text)
  in
  with_view (1, "") update view (fun t ->
      Offscreen.click t ~x:12 ~y:10;
      Offscreen.keys t [ Text "a" ];
      assert (App.Inbox.post (Offscreen.inbox t) (`Resize 3));
      Offscreen.flush t;
      ignore (Offscreen.rgb t);
      Offscreen.keys t [ Text "b" ];
      assert (Offscreen.model t = (3, "ab")))

let test_invalid_weights () =
  List.iter
    (fun weight ->
      let child = W.row_weight (V.const weight) (W.label (V.const "Label")) in
      let view = W.row [ child ] in
      match with_view () (fun () _ -> App.Continue ()) view ignore with
      | exception Invalid_argument _ -> ()
      | () -> failwith "Expected Invalid_argument for row weight")
    [ -1; 4097 ]

let () =
  test_proportions ();
  test_focus ();
  test_invalid_weights ();
  print_endline "BUI row layout tests passed"
