open Bui
module W = Widget
module V = Value

let render ?icon ?alignment ?(width = 200) text =
  Offscreen.with_view ~width ~height:40 ~init:()
    ~update:(fun () () -> App.Continue ())
    (W.column ~padding:0 ~spacing:0 [ W.label ?icon ?alignment (V.const text) ])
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

let () =
  test_positions ();
  test_updates ();
  test_resize ();
  test_icons ();
  print_endline "BUI label tests passed"
