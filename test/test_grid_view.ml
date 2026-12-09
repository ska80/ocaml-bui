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

module Keyed = struct
  type item = string * int

  type tile = item * string * Color.t option

  type message =
    | Select of item option
    | Activate of item
    | Replace of tile list
    | Set of item option

  type model = {
    tiles : tile list;
    selected : item option;
    seen : message list;
  }

  let a = ("a", 0)

  and b = ("b", 0)

  and c = ("c", 0)

  and d = ("d", 0)

  let red = Color.rgb ~r:1. ~g:0. ~b:0.

  let green = Color.rgb ~r:0. ~g:1. ~b:0.

  let blue = Color.rgb ~r:0. ~g:0. ~b:1.

  let tiles =
    [
      (a, "A", Some red);
      (b, "B", Some green);
      (c, "C", Some blue);
      (d, "D", None);
    ]

  let init selected = { tiles; selected; seen = [] }

  let update model message =
    let next =
      match message with
      | Select selected | Set selected -> { model with selected }
      | Activate _ -> model
      | Replace tiles ->
          let selected =
            Option.bind model.selected (fun (key, _) ->
                List.find_map
                  (fun (((id, _) as item), _, _) ->
                    if key = id then Some item else None)
                  tiles)
          in
          { model with tiles; selected }
    in
    App.Continue { next with seen = message :: model.seen }

  let view ?enabled ?(rows = 2) ?icon_of
      ?(selected = Value.from_model (fun m -> m.selected)) () =
    Widget.keyed_grid_view ?enabled ~rows ?icon_of ~key:fst
      ~items:(fun m -> m.tiles)
      ~selected
      ~on_change:(fun item -> Select item)
      ~on_activate:(fun item -> Activate item)
      ()

  let with_view ?(height = 180) init =
    Offscreen.with_view ~width ~height ~init ~update

  let post t message = assert (App.Inbox.post (Offscreen.inbox t) message)

  let apply t message =
    post t message;
    Offscreen.flush t

  let seen t = (Offscreen.model t).seen

  let undo = Offscreen.Chord (Shortcut.make ~ctrl:true (Letter 'z'))

  let hover t = Offscreen.move_pointer t ~x:55 ~y:30

  let test_batch_and_reorder () =
    let d2 = ("d", 2) and e = ("e", 0) in
    let next =
      [
        (d2, "New D", Some blue);
        (a, "A", Some red);
        (e, "E", None);
        (b, "B", Some green);
      ]
    in
    let update_during_activation model = function
      | Activate item as message when item = b ->
          (* This model change must not reinterpret later queued tile indices. *)
          App.Continue { model with tiles = next; seen = message :: model.seen }
      | message -> update model message
    in
    Offscreen.with_view ~width ~height:180 ~init:(init (Some a))
      ~update:update_during_activation (view ()) (fun t ->
        click_first t;
        post t (Replace next);
        Offscreen.keys t [ Right; Enter; Down; Enter ];
        let expected =
          [
            Replace next;
            Activate d;
            Select (Some d);
            Activate b;
            Select (Some b);
          ]
        in
        assert (seen t = expected);
        Offscreen.keys t [ Enter ];
        assert (seen t = Activate d2 :: expected);
        let d3 = ("d", 3) in
        let metadata = (d3, "New D", Some blue) :: List.tl next in
        apply t (Replace metadata);
        Offscreen.keys t [ Enter ];
        assert (
          seen t = Activate d3 :: Replace metadata :: Activate d2 :: expected))

  let test_selection_lifetime () =
    with_view (init None)
      (view ~selected:(Value.const None) ())
      (fun t ->
        hover t;
        Offscreen.keys t [ Enter ];
        assert (seen t = []);
        click_first t;
        Offscreen.keys t [ Right; Enter ];
        assert (seen t = [ Activate b; Select (Some b); Select (Some a) ]);
        let reordered =
          [ (c, "C", Some blue); (a, "A", Some red); (b, "B", Some green) ]
        in
        apply t (Replace reordered);
        Offscreen.keys t [ undo; Enter ];
        assert (List.take 2 (seen t) = [ Activate b; Replace reordered ]);
        apply t (Replace []);
        let empty_seen = seen t in
        Offscreen.keys t [ Enter; Down; Left; undo ];
        Offscreen.scroll ~ctrl:true t ~x:55 ~y:30 (Notches 1);
        click_first t;
        assert (seen t = empty_seen);
        let returned = [ (b, "Fresh B", Some green) ] in
        apply t (Replace returned);
        Offscreen.keys t [ Enter ];
        assert (seen t = Replace returned :: empty_seen);
        Offscreen.click t ~x:65 ~y:30;
        Offscreen.keys t [ Enter; undo ];
        assert (
          List.take 4 (seen t)
          = [ Select None; Activate b; Select (Some b); Replace returned ]))

  let pixel x y rgb =
    let i = 3 * ((y * width) + x) in
    ( Bytes.get_uint8 rgb i,
      Bytes.get_uint8 rgb (i + 1),
      Bytes.get_uint8 rgb (i + 2) )

  let test_shrink_and_scroll () =
    with_view ~height:90 (init (Some a)) (view ~rows:1 ()) (fun t ->
        let sample () = pixel 55 30 (Offscreen.rgb t) in
        Offscreen.scroll t ~x:55 ~y:30 (Notches 1);
        assert (sample () = (0, 0, 255));
        apply t (Set (Some b));
        assert (sample () = (0, 0, 255));
        let short = [ (a, "A", Some red); (b, "B", Some green) ] in
        apply t (Replace short);
        assert (seen t = [ Replace short; Set (Some b) ]);
        assert (sample () = (255, 0, 0));
        click_first t;
        assert (List.hd (seen t) = Select (Some a)))

  let test_previews () =
    let icon = Option.get (Icon.of_name "FILE_FOLDER") in
    let clear = Color.rgba ~r:0. ~g:0. ~b:1. ~a:0. in
    let icon_of (_, revision) = if revision = 1 then Some icon else None in
    let band y rgb = Bytes.sub rgb (y * width * 3) (16 * width * 3) in
    with_view (init (Some a)) (view ~icon_of ()) (fun t ->
        let tail = List.tl tiles in
        let replace tile =
          apply t (Replace (tile :: tail));
          Offscreen.rgb t
        in
        let before = Offscreen.rgb t in
        let relabeled = replace (a, "New label", Some red) in
        assert (not (Bytes.equal (band 62 before) (band 62 relabeled)));
        let recolored = replace (a, "New label", Some blue) in
        assert (pixel 55 30 recolored = (0, 0, 255));
        let blank = replace (a, "New label", None) in
        let with_icon = replace (("a", 1), "New label", Some clear) in
        assert (not (Bytes.equal (band 24 blank) (band 24 with_icon)));
        let fallback_tile = (("a", 1), "New label", None) in
        let icon_fallback = replace fallback_tile in
        assert (Bytes.equal with_icon icon_fallback);
        apply t (Replace (List.rev (fallback_tile :: tail)));
        assert (pixel 145 30 (Offscreen.rgb t) = (0, 0, 255)))

  let test_validation_and_disabled () =
    expect_invalid (fun () -> view ~rows:0 ());
    let mount model = with_view model (view ()) ignore in
    expect_invalid (fun () ->
        mount
          {
            (init None) with
            tiles = [ (a, "A", None); (("a", 1), "Duplicate", None) ];
          });
    expect_invalid (fun () ->
        mount { (init None) with tiles = [ (a, "A\000B", None) ] });
    expect_invalid (fun () -> mount (init (Some ("missing", 0))));
    with_view (init (Some a)) (view ()) (fun t ->
        let inbox = Offscreen.inbox t in
        post t (Set (Some ("missing", 0)));
        expect_invalid (fun () -> Offscreen.flush t);
        assert (not (App.Inbox.post inbox (Set None))));
    with_view
      { (init None) with tiles = [] }
      (view ())
      (fun t ->
        click_first t;
        Offscreen.keys t [ Right; Enter ];
        assert (seen t = []));
    with_view (init (Some a))
      (view ~enabled:(Value.const false) ())
      (fun t ->
        Offscreen.click t ~x:145 ~y:30;
        Offscreen.keys t [ Right; Enter ];
        assert (seen t = []))
end

let () =
  test_tiles_and_activation ();
  test_icon_fallback ();
  test_scroll_and_model_selection ();
  test_invalid_items ();
  Keyed.test_batch_and_reorder ();
  Keyed.test_selection_lifetime ();
  Keyed.test_shrink_and_scroll ();
  Keyed.test_previews ();
  Keyed.test_validation_and_disabled ();
  print_endline "BUI grid view tests passed"
