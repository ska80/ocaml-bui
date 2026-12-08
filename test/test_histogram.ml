open Bui
module W = Widget
module V = Value

let flat height = Histogram.single [ height; height ]

let rgb r g b = Histogram.rgb [ (r, g, b); (r, g, b) ]

let with_histogram value init update use =
  Offscreen.with_view ~width:160 ~height:100 ~init ~update (W.histogram value)
    use

let pixel view =
  let bytes = Offscreen.rgb view in
  let offset = 3 * ((35 * 160) + 35) in
  let channel n = Char.code (Bytes.get bytes (offset + n)) in
  (channel 0, channel 1, channel 2)

let test_values () =
  assert (Histogram.bin_count (flat 0.) = 2);
  assert (
    Histogram.bin_count (Histogram.rgb [ (0., 1., 0.5); (1., 0., 0.5) ]) = 2);
  assert (Histogram.equal (flat 0.5) (flat 0.5));
  assert (not (Histogram.equal (flat 0.5) (rgb 0.5 0.5 0.5)));
  let rounded = Int32.float_of_bits (Int32.bits_of_float 0.1) in
  assert (Histogram.equal (flat 0.1) (flat rounded));
  let reject f =
    match f () with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "Expected invalid histogram data to be rejected"
  in
  List.iter
    (fun bins -> reject (fun () -> Histogram.single bins))
    [
      [];
      [ 0. ];
      List.init 4097 (fun _ -> 0.);
      [ nan; 0. ];
      [ 0.; infinity ];
      [ -0.1; 0. ];
      [ 0.; 1.1 ];
    ];
  List.iter
    (fun bins -> reject (fun () -> Histogram.rgb bins))
    [
      [];
      [ (0., 0., 0.) ];
      List.init 4097 (fun _ -> (0., 0., 0.));
      [ (nan, 0., 0.); (0., 0., 0.) ];
      [ (0., infinity, 0.); (0., 0., 0.) ];
      [ (0., 0., -0.1); (0., 0., 0.) ];
      [ (0., 0., 0.); (0., 1.1, 0.) ];
    ]

let test_render_and_updates () =
  with_histogram (V.from_model Fun.id) (flat 0.1)
    (fun _ data -> App.Continue data)
    (fun view ->
      let inbox = Offscreen.inbox view in
      let set data =
        assert (App.Inbox.post inbox data);
        Offscreen.flush view;
        assert (Histogram.equal (Offscreen.model view) data)
      in
      let background = pixel view in
      set (flat 0.8);
      let r, g, b = pixel view in
      let back_r, _, _ = background in
      assert (r = g && g = b && r > back_r);
      set (rgb 0.8 0.1 0.1);
      let r, g, b = pixel view in
      assert (r > g && r > b);
      set (rgb 0.1 0.8 0.1);
      let r, g, b = pixel view in
      assert (g > r && g > b);
      set (rgb 0.1 0.1 0.8);
      let r, g, b = pixel view in
      assert (b > r && b > g);
      set (Histogram.single [ 0.1; 0.1; 0.1; 0.1 ]);
      assert (pixel view = background);
      (* Changing the channel count and a large bin count exercises native ownership. *)
      let large = Histogram.rgb (List.init 4096 (fun _ -> (0.8, 0.1, 0.1))) in
      set large;
      Gc.full_major ();
      let r, g, b = pixel view in
      assert (r > g && r > b);
      set (flat 0.8);
      let before = Offscreen.rgb view in
      set (flat 0.8);
      assert (Bytes.equal before (Offscreen.rgb view)))

let test_layout_of_bins () =
  (* The first half is red, the last half is blue. The channels are interleaved. *)
  let data =
    Histogram.rgb [ (0.9, 0., 0.); (0.9, 0., 0.); (0., 0., 0.9); (0., 0., 0.9) ]
  in
  with_histogram (V.const data) ()
    (fun () () -> App.Continue ())
    (fun view ->
      let r, g, b = pixel view in
      assert (r > g && r > b);
      let bytes = Offscreen.rgb view in
      let offset = 3 * ((35 * 160) + 125) in
      let channel n = Char.code (Bytes.get bytes (offset + n)) in
      assert (channel 2 > channel 0 && channel 2 > channel 1))

let test_read_only () =
  with_histogram
    (V.const (flat 0.8))
    0
    (fun count () -> App.Continue (count + 1))
    (fun view ->
      let before = Offscreen.rgb view in
      Offscreen.drag view ~from:(35, 35) ~to_:(80, 60);
      Offscreen.keys view [ Delete; Text "x" ];
      Offscreen.scroll view ~x:35 ~y:35 (Notches 1);
      assert (Offscreen.model view = 0);
      assert (Bytes.equal before (Offscreen.rgb view)))

let () =
  test_values ();
  test_render_and_updates ();
  test_layout_of_bins ();
  test_read_only ();
  print_endline "BUI histogram tests passed"
