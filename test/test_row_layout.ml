open Bui
module W = Widget
module V = Value

let width = 160

let with_view init update view use =
  Offscreen.with_view ~width ~height:80 ~init ~update view use

let tile ?width pixel =
  W.image ?width ~fit:Image.Fill
    (V.const (Image.rgba8 ~width:1 ~height:1 pixel))

let pixel ?(width = width) ?(y = 10) rgb x =
  let offset = 3 * ((y * width) + x) in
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
      Offscreen.resize t ~width:240 ~height:90;
      assert (Offscreen.model t = 1);
      let enlarged = Offscreen.rgb t in
      assert (Bytes.length enlarged = 240 * 90 * 3);
      assert (pixel ~width:240 enlarged 130 = (0, 255, 0));
      assert (pixel ~width:240 enlarged 220 = (0, 0, 255));
      Offscreen.flush t;
      let reweighted = Offscreen.rgb t in
      assert (pixel ~width:240 reweighted 130 = (255, 0, 0));
      assert (pixel ~width:240 reweighted 185 = (0, 255, 0));
      Offscreen.resize t ~width ~height:80;
      let updated = Offscreen.rgb t in
      assert (Bytes.length updated = Bytes.length initial);
      assert (pixel updated 80 = (255, 0, 0));
      assert (pixel updated 110 = (0, 255, 0));
      assert (pixel updated 142 = (0, 0, 255)))

let test_size_request () =
  let red =
    tile ~width:8 "\255\000\000\255"
    |> W.size_request ~width:(V.from_model fst)
    |> W.size_request ~height:(V.from_model snd)
    |> W.row_weight (V.const 0)
  in
  let view =
    W.column ~padding:0 ~spacing:0
      [
        W.row ~padding:0 ~spacing:0 [ red; tile "\000\255\000\255" ];
        W.size_request ~height:(V.const 8) (tile "\000\000\255\255");
      ]
  in
  with_view (32, 24)
    (fun _ size -> App.Continue size)
    view
    (fun t ->
      let initial = Offscreen.rgb t in
      (* The outer height request keeps the inner width request, which in
         turn overrides the image widget's width of eight pixels. *)
      assert (pixel initial 20 = (255, 0, 0));
      assert (pixel initial 45 = (0, 255, 0));
      assert (pixel ~y:25 initial 10 = (0, 0, 255));
      assert (App.Inbox.post (Offscreen.inbox t) (96, 40));
      Offscreen.flush t;
      let updated = Offscreen.rgb t in
      assert (pixel updated 80 = (255, 0, 0));
      assert (pixel updated 110 = (0, 255, 0));
      assert (pixel ~y:25 updated 10 = (255, 0, 0));
      assert (pixel ~y:41 updated 10 = (0, 0, 255)))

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
      assert (Offscreen.model t = (3, "ab"));
      Offscreen.resize t ~width:224 ~height:90;
      Offscreen.keys t [ Text "c" ];
      assert (Offscreen.model t = (3, "abc")))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_resize_input () =
  let button text = W.button ~text ~on_click:text () in
  let view = W.row ~padding:0 ~spacing:0 [ button "Left"; button "Right" ] in
  let update clicks message = App.Continue (message :: clicks) in
  with_view [] update view (fun t ->
      let initial = Offscreen.rgb t in
      expect_invalid (fun () -> Offscreen.resize t ~width:0 ~height:80);
      expect_invalid (fun () -> Offscreen.click t ~x:170 ~y:10);
      assert (Bytes.equal initial (Offscreen.rgb t));
      Offscreen.resize t ~width ~height:80;
      assert (Offscreen.render t = 0);
      Offscreen.resize t ~width:240 ~height:60;
      Offscreen.click t ~x:95 ~y:10;
      Offscreen.click t ~x:220 ~y:10;
      Offscreen.resize t ~width:60 ~height:40;
      expect_invalid (fun () -> Offscreen.click t ~x:60 ~y:10);
      expect_invalid (fun () -> Offscreen.click t ~x:10 ~y:40);
      expect_invalid (fun () -> Offscreen.click t ~x:max_int ~y:10);
      Offscreen.click t ~x:40 ~y:10;
      assert (List.rev (Offscreen.model t) = [ "Left"; "Right"; "Right" ]))

let test_invalid_weights () =
  List.iter
    (fun weight ->
      let child = W.row_weight (V.const weight) (W.label (V.const "Label")) in
      let view = W.row [ child ] in
      expect_invalid (fun () ->
          with_view () (fun () _ -> App.Continue ()) view ignore))
    [ -1; 4097 ]

let test_invalid_size_requests () =
  let label = W.label (V.const "Label") in
  let check view =
    expect_invalid (fun () ->
        with_view () (fun () _ -> App.Continue ()) view ignore)
  in
  check (W.size_request ~width:(V.const 0) label);
  check (W.size_request ~height:(V.const 4097) label)

let () =
  test_proportions ();
  test_size_request ();
  test_focus ();
  test_resize_input ();
  test_invalid_weights ();
  test_invalid_size_requests ();
  print_endline "BUI layout tests passed"
