open Bui
module W = Widget
module V = Value

let render ?icon ?alignment ?color ?bold ?theme ?(width = 200) text =
  Offscreen.with_view ?theme ~width ~height:40 ~init:()
    ~update:(fun () () -> App.Continue ())
    (W.column ~padding:0 ~spacing:0
       [ W.label ?icon ?alignment ?color ?bold (V.const text) ])
    Offscreen.rgb

let bounds ~width background pixels =
  let first = ref width and last = ref (-1) in
  for y = 0 to 39 do
    for x = 0 to width - 1 do
      let offset = 3 * ((y * width) + x) in
      if
        Bytes.get pixels offset <> Bytes.get background offset
        || Bytes.get pixels (offset + 1) <> Bytes.get background (offset + 1)
        || Bytes.get pixels (offset + 2) <> Bytes.get background (offset + 2)
      then (
        first := min !first x;
        last := max !last x)
    done
  done;
  assert (!last >= !first);
  (!first, !last)

let test_positions () =
  let background = render "" in
  let draw alignment = render ~alignment:(V.const alignment) "Align" in
  let left = draw W.Left and center = draw W.Center and right = draw W.Right in
  assert (Bytes.equal left (render "Align"));
  let l0, l1 = bounds ~width:200 background left in
  let c0, c1 = bounds ~width:200 background center in
  let r0, r1 = bounds ~width:200 background right in
  assert (l0 < c0 && c0 < r0);
  assert (l1 - l0 = c1 - c0 && c1 - c0 = r1 - r0)

let test_updates () =
  let cases =
    [
      (W.Left, "First");
      (W.Center, "Middle");
      (W.Right, "Last");
      (W.Center, "Changed");
      (W.Left, "Again");
    ]
  in
  let frames =
    List.map
      (fun (alignment, text) -> render ~alignment:(V.const alignment) text)
      cases
  in
  let view = W.label ~alignment:(V.from_model fst) (V.from_model snd) in
  Offscreen.with_view ~width:200 ~height:40 ~init:(W.Left, "Initial")
    ~update:(fun _ model -> App.Continue model)
    (W.column ~padding:0 ~spacing:0 [ view ])
    (fun t ->
      List.iter2
        (fun model frame ->
          assert (App.Inbox.post (Offscreen.inbox t) model);
          Offscreen.flush t;
          assert (Offscreen.model t = model);
          assert (Bytes.equal frame (Offscreen.rgb t)))
        cases frames)

let test_resize () =
  let background = render "" and wider_background = render ~width:280 "" in
  let view =
    W.column ~padding:0 ~spacing:0
      [ W.label ~alignment:(V.const W.Right) (V.const "Align") ]
  in
  Offscreen.with_view ~width:200 ~height:40 ~init:()
    ~update:(fun () () -> App.Continue ())
    view
    (fun t ->
      let x0, x1 = bounds ~width:200 background (Offscreen.rgb t) in
      Offscreen.resize t ~width:280 ~height:40;
      let y0, y1 = bounds ~width:280 wider_background (Offscreen.rgb t) in
      assert (y0 = x0 + 80 && y1 = x1 + 80))

let test_icons () =
  let icon =
    match Icon.of_name "INFO" with
    | Some icon -> icon
    | None -> failwith "Missing INFO icon"
  in
  let background = render "" in
  let draw alignment text = render ~icon ~alignment:(V.const alignment) text in
  let left = draw W.Left "Info" and center = draw W.Center "Info" in
  let l0, _ = bounds ~width:200 background left in
  let c0, _ = bounds ~width:200 background center in
  assert (l0 < c0);
  (* These are native v0.6.0 limits, not alternate OCaml rendering. *)
  assert (Bytes.equal left (draw W.Right "Info"));
  assert (Bytes.equal (draw W.Left "") (draw W.Center ""));
  assert (Bytes.equal (draw W.Center "") (draw W.Right ""))

let red = Color.rgb ~r:1. ~g:0. ~b:0.

let green = Color.rgb ~r:0. ~g:1. ~b:0.

let blue = Color.rgb ~r:0. ~g:0. ~b:1.

let transparent = Color.rgba ~r:1. ~g:0. ~b:0. ~a:0.

let test_colors () =
  let background = render "" in
  let draw color = render ~color:(V.const color) "Color" in
  List.iteri
    (fun primary color ->
      let pixels = draw color in
      let found = ref false in
      for pixel = 0 to (Bytes.length pixels / 3) - 1 do
        let channel i = Char.code (Bytes.get pixels ((3 * pixel) + i)) in
        if
          channel primary > channel ((primary + 1) mod 3)
          && channel primary > channel ((primary + 2) mod 3)
        then found := true
      done;
      assert !found)
    [ red; green; blue ];
  assert (Bytes.equal background (draw transparent));
  let contrast pixels =
    let difference = ref 0 in
    for i = 0 to Bytes.length pixels - 1 do
      difference :=
        max !difference
          (abs
             (Char.code (Bytes.get pixels i)
             - Char.code (Bytes.get background i)))
    done;
    !difference
  in
  let half = Color.rgba ~r:1. ~g:0. ~b:0. ~a:0.5 in
  assert (contrast (draw half) > 0);
  assert (contrast (draw half) < contrast (draw red))

let test_icon_colors () =
  let icon =
    match Icon.of_name "INFO" with
    | Some icon -> icon
    | None -> failwith "Missing INFO icon"
  in
  let red_frame = render ~icon ~color:(V.const red) "Info" in
  let green_frame = render ~icon ~color:(V.const green) "Info" in
  assert (not (Bytes.equal red_frame green_frame));
  (* The native icon sits in the first twenty columns. Only text changes. *)
  for y = 0 to 39 do
    for x = 0 to 19 do
      let offset = 3 * ((y * 200) + x) in
      for channel = 0 to 2 do
        assert (
          Bytes.get red_frame (offset + channel)
          = Bytes.get green_frame (offset + channel))
      done
    done
  done

let test_color_updates () =
  let colors = [ red; green; transparent; blue; red ] in
  let frames =
    List.map (fun color -> render ~color:(V.const color) "Color") colors
  in
  let view =
    W.column ~padding:0 ~spacing:0
      [ W.label ~color:(V.from_model Fun.id) (V.const "Color") ]
  in
  Offscreen.with_view ~width:200 ~height:40 ~init:red
    ~update:(fun _ color -> App.Continue color)
    view
    (fun t ->
      List.iter2
        (fun color expected ->
          assert (App.Inbox.post (Offscreen.inbox t) color);
          Offscreen.flush t;
          assert (Color.equal (Offscreen.model t) color);
          assert (Bytes.equal expected (Offscreen.rgb t)))
        colors frames)

let test_color_themes () =
  List.iter
    (fun color ->
      let expected =
        render ?color:(Option.map V.const color) ~theme:(V.const Theme.Light)
          "Themed"
      in
      let color = Option.map V.const color in
      let view =
        W.column ~padding:0 ~spacing:0 [ W.label ?color (V.const "Themed") ]
      in
      Offscreen.with_view ~width:200 ~height:40 ~init:Theme.Dark
        ~theme:(V.from_model Fun.id)
        ~update:(fun _ theme -> App.Continue theme)
        view
        (fun t ->
          assert (App.Inbox.post (Offscreen.inbox t) Theme.Light);
          Offscreen.flush t;
          assert (Bytes.equal expected (Offscreen.rgb t))))
    [ None; Some red ]

let test_bold () =
  let normal = render "Weight" in
  let bold = render ~bold:(V.const true) "Weight" in
  assert (Bytes.equal normal (render ~bold:(V.const false) "Weight"));
  assert (not (Bytes.equal normal bold));
  let view =
    W.column ~padding:0 ~spacing:0
      [ W.label ~bold:(V.from_model Fun.id) (V.const "Weight") ]
  in
  Offscreen.with_view ~width:200 ~height:40 ~init:false
    ~update:(fun _ bold -> App.Continue bold)
    view
    (fun t ->
      List.iter
        (fun flag ->
          assert (App.Inbox.post (Offscreen.inbox t) flag);
          Offscreen.flush t;
          assert (Offscreen.model t = flag);
          assert (Bytes.equal (if flag then bold else normal) (Offscreen.rgb t)))
        [ true; false; true; true; false ]);
  let icon =
    match Icon.of_name "INFO" with
    | Some icon -> icon
    | None -> failwith "Missing INFO icon"
  in
  (* Native v0.6.0 draws icon labels with the regular font. *)
  assert (
    Bytes.equal
      (render ~icon ~bold:(V.const false) "Weight")
      (render ~icon ~bold:(V.const true) "Weight"))

let test_bold_keeps_editor () =
  let view =
    W.column ~padding:0 ~spacing:0
      [
        W.row ~spacing:0
          [
            W.label ~bold:(V.from_model fst) (V.const "Heading")
            |> W.row_weight (V.const 0);
            W.text_input ~value:(V.const "")
              ~on_change:(fun text -> `Edit text)
              ();
          ];
      ]
  in
  let update (bold, seen) = function
    | `Bold bold -> App.Continue (bold, seen)
    | `Edit text -> App.Continue (bold, text :: seen)
  in
  Offscreen.with_view ~width:320 ~height:80 ~init:(false, []) ~update view
    (fun t ->
      Offscreen.click t ~x:250 ~y:10;
      Offscreen.keys t [ Text "x" ];
      assert (App.Inbox.post (Offscreen.inbox t) (`Bold true));
      Offscreen.flush t;
      Offscreen.keys t [ Text "y" ];
      assert (Offscreen.model t = (true, [ "xy"; "x" ]));
      assert (App.Inbox.post (Offscreen.inbox t) (`Bold false));
      Offscreen.flush t;
      Offscreen.keys t [ Text "z" ];
      assert (Offscreen.model t = (false, [ "xyz"; "xy"; "x" ])))

let () =
  test_positions ();
  test_updates ();
  test_resize ();
  test_icons ();
  test_colors ();
  test_icon_colors ();
  test_color_updates ();
  test_color_themes ();
  test_bold ();
  test_bold_keeps_editor ();
  print_endline "BUI label tests passed"
