open Bui

type tile = Red | Green | Blue | Blank | Clear | Missing

type message = Choose of tile | Activate of tile | Select of tile

let items =
  [
    (Red, "Red", Some (Color.rgb ~r:1. ~g:0. ~b:0.));
    (Green, "Green", Some (Color.rgb ~r:0. ~g:1. ~b:0.));
    (Blue, "Blue", Some (Color.rgb ~r:0. ~g:0. ~b:1.));
    (Blank, "Blank", None);
    (Clear, "Blank", Some (Color.rgba ~r:1. ~g:0. ~b:0. ~a:0.));
  ]

let view ?rows ?icon_of () =
  Widget.grid_view ?rows ?icon_of ~items ~equal:( = )
    ~value:(Value.from_model fst)
    ~on_change:(fun tile -> Choose tile)
    ~on_activate:(fun tile -> Activate tile)
    ()

let update (tile, events) = function
  | Select tile -> App.Continue (tile, events)
  | Choose tile as event -> App.Continue (tile, event :: events)
  | Activate _ as event -> App.Continue (tile, event :: events)

let width = 200

let with_grid ~height grid use =
  Offscreen.with_view ~width ~height ~init:(Red, []) ~update grid use

let click_first t = Offscreen.click t ~x:55 ~y:30

let test_tiles_and_activation () =
  with_grid ~height:180 (view ()) (fun t ->
      let rgb = Offscreen.rgb t in
      let pixel x y =
        let i = 3 * ((y * width) + x) in
        let get k = Bytes.get_uint8 rgb (i + k) in
        (get 0, get 1, get 2)
      in
      assert (pixel 55 30 = (255, 0, 0));
      assert (pixel 145 30 = (0, 255, 0));
      click_first t;
      Offscreen.keys t
        [ Right; Enter; Down; Enter; Left; Enter; Up; Enter; Enter ];
      let tile, events = Offscreen.model t in
      assert (tile = Red);
      assert (
        List.rev events
        = [
            Choose Green;
            Activate Green;
            Choose Blank;
            Activate Blank;
            Choose Blue;
            Activate Blue;
            Choose Red;
            Activate Red;
            Activate Red;
          ]))

let test_icon_fallback () =
  let plain = with_grid ~height:270 (view ()) Offscreen.rgb in
  let icon = Option.get (Icon.of_name "FILE_FOLDER") in
  let icon_of = function
    | Red | Blank | Clear -> Some icon
    | _ -> None
  in
  let preview x y rgb =
    List.init 32 (fun i ->
        Bytes.sub_string rgb ((x + ((y + i) * width)) * 3) (32 * 3))
  in
  with_grid ~height:270 (view ~icon_of ()) (fun t ->
      let decorated = Offscreen.rgb t in
      (* The colored Red tile hides its icon. Blank and Clear use theirs. *)
      assert (preview 40 22 plain = preview 40 22 decorated);
      assert (preview 130 110 plain <> preview 130 110 decorated);
      assert (preview 40 198 plain <> preview 40 198 decorated);
      Offscreen.click t ~x:145 ~y:118;
      Offscreen.keys t [ Enter ];
      assert (Offscreen.model t = (Blank, [ Activate Blank; Choose Blank ])))

let test_scroll_and_model_selection () =
  with_grid ~height:90 (view ~rows:1 ()) (fun t ->
      Offscreen.scroll t ~x:55 ~y:30 (Notches 1);
      assert (Offscreen.model t = (Red, []));
      click_first t;
      assert (Offscreen.model t = (Blue, [ Choose Blue ]));
      let inbox = Offscreen.inbox t in
      assert (App.Inbox.post inbox (Select Green));
      Offscreen.flush t;
      assert (Offscreen.model t = (Green, [ Choose Blue ]));
      (* Click the same tile at a different point to avoid a double-click.
         The model moved the highlight, but not the scroll position. *)
      Offscreen.click t ~x:65 ~y:30;
      assert (Offscreen.model t = (Blue, [ Choose Blue; Choose Blue ])))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_invalid_items () =
  let grid items value =
    Widget.grid_view ~items ~equal:( = ) ~value:(Value.const value)
      ~on_change:(fun tile -> Choose tile)
      ()
  in
  expect_invalid (fun () -> view ~rows:0 ());
  expect_invalid (fun () -> grid [] Red);
  expect_invalid (fun () -> grid [ (Red, "A", None); (Red, "B", None) ] Red);
  expect_invalid (fun () -> grid [ (Red, "", None) ] Red);
  expect_invalid (fun () -> with_grid ~height:90 (grid items Missing) ignore)

let () =
  test_tiles_and_activation ();
  test_icon_fallback ();
  test_scroll_and_model_selection ();
  test_invalid_items ();
  print_endline "BUI grid view tests passed"
