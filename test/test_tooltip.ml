open Bui

let button () = Widget.button ~text:"Apply" ~on_click:() ()

let with_button button use =
  Offscreen.with_view ~width:160 ~height:80 ~init:0
    ~update:(fun count () -> App.Continue (count + 1))
    (Widget.column [ button ]) use

let test_layout_and_input () =
  let bare = with_button (button ()) Offscreen.rgb in
  let described = Widget.tooltip "Apply\nKeep these changes." (button ()) in
  with_button described (fun view ->
      assert (Bytes.equal bare (Offscreen.rgb view));
      Offscreen.click view ~x:12 ~y:10;
      assert (Offscreen.model view = 1))

let test_invalid_text () =
  let reject text =
    match Widget.tooltip text (button ()) with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "Expected the tooltip to reject invalid text"
  in
  List.iter reject [ "bad\000text"; "\255" ]

let () =
  test_layout_and_input ();
  test_invalid_text ();
  print_endline "BUI tooltip tests passed"
