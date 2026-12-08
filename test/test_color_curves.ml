open Bui
module W = Widget
module V = Value

type curves = {
  combined : Curve.t;
  red : Curve.t;
  green : Curve.t;
  blue : Curve.t;
}

type model = {
  curves : curves;
  channel : W.curve_channel;
  enabled : bool;
  switch : bool;
  seen : (W.curve_channel * Curve.t) list;
}

let identity = Curve.make [ (0., 0.); (1., 1.) ]

let initial =
  {
    curves =
      { combined = identity; red = identity; green = identity; blue = identity };
    channel = W.Red;
    enabled = true;
    switch = false;
    seen = [];
  }

let set curves channel curve =
  match channel with
  | W.Combined -> { curves with combined = curve }
  | W.Red -> { curves with red = curve }
  | W.Green -> { curves with green = curve }
  | W.Blue -> { curves with blue = curve }

let update model = function
  | `Edit (channel, curve) ->
      App.Continue
        {
          model with
          curves = set model.curves channel curve;
          channel = (if model.switch then W.Green else model.channel);
          seen = (channel, curve) :: model.seen;
        }
  | `Set (channel, curve) ->
      App.Continue { model with curves = set model.curves channel curve }
  | `Channel channel -> App.Continue { model with channel }
  | `Enable -> App.Continue { model with enabled = true }

let view () =
  W.color_curves
    ~combined:(V.from_model (fun m -> m.curves.combined))
    ~red:(V.from_model (fun m -> m.curves.red))
    ~green:(V.from_model (fun m -> m.curves.green))
    ~blue:(V.from_model (fun m -> m.curves.blue))
    ~channel:(V.from_model (fun m -> m.channel))
    ~enabled:(V.from_model (fun m -> m.enabled))
    ~on_change:(fun channel curve -> `Edit (channel, curve))
    ()

let with_view ?(update = update) init use =
  Offscreen.with_view ~width:160 ~height:160 ~init ~update (view ()) use

let inserted = Curve.make [ (0., 0.); (1., 1.); (0.5, 0.) ]

let moved = Curve.make [ (0., 0.); (1., 1.); (0.25, 0.75) ]

let test_each_channel () =
  List.iter
    (fun channel ->
      with_view { initial with channel } (fun t ->
          Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
          let model = Offscreen.model t in
          assert (model.curves = set initial.curves channel moved);
          assert (model.seen = [ (channel, moved); (channel, inserted) ]);
          Offscreen.keys t [ Delete ];
          let model = Offscreen.model t in
          assert (model.curves = initial.curves);
          assert (
            model.seen
            = [ (channel, identity); (channel, moved); (channel, inserted) ])))
    [ W.Combined; W.Red; W.Green; W.Blue ]

let test_constant_values () =
  let view =
    W.color_curves ~combined:(V.const identity) ~red:(V.const identity)
      ~green:(V.const identity) ~blue:(V.const identity)
      ~channel:(V.const W.Blue)
      ~on_change:(fun channel curve -> (channel, curve))
      ()
  in
  Offscreen.with_view ~width:160 ~height:160 ~init:[]
    ~update:(fun seen event -> App.Continue (event :: seen))
    view
    (fun t ->
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      Offscreen.keys t [ Delete ];
      assert (
        Offscreen.model t
        = [ (W.Blue, identity); (W.Blue, moved); (W.Blue, inserted) ]))

let test_channel_snapshot () =
  with_view { initial with switch = true } (fun t ->
      (* The first update selects Green, but both queued native edits are Red. *)
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      let model = Offscreen.model t in
      assert (model.channel = W.Green);
      assert (model.curves = set initial.curves W.Red moved);
      assert (model.seen = [ (W.Red, moved); (W.Red, inserted) ]);
      Offscreen.drag t ~from:(80, 80) ~to_:(120, 40);
      let green = Curve.make [ (0., 0.); (1., 1.); (0.75, 0.75) ] in
      let model = Offscreen.model t in
      assert (Curve.equal model.curves.red moved);
      assert (Curve.equal model.curves.green green);
      assert (
        model.seen
        = [
            (W.Green, green);
            (W.Green, inserted);
            (W.Red, moved);
            (W.Red, inserted);
          ]))

let test_model_updates () =
  with_view initial (fun t ->
      let before = Offscreen.rgb t in
      let blue = Curve.make [ (0., 0.5); (1., 0.5); (0.5, 0.75) ] in
      assert (App.Inbox.post (Offscreen.inbox t) (`Set (W.Blue, blue)));
      Offscreen.flush t;
      let model = Offscreen.model t in
      assert (model.channel = W.Red && model.seen = []);
      assert (not (Bytes.equal before (Offscreen.rgb t)));
      assert (App.Inbox.post (Offscreen.inbox t) (`Channel W.Blue));
      Offscreen.flush t;
      assert ((Offscreen.model t).seen = []);
      Offscreen.click t ~x:80 ~y:40;
      assert ((Offscreen.model t).seen = []);
      Offscreen.keys t [ Delete ];
      let expected = Curve.make [ (0., 0.5); (1., 0.5) ] in
      let model = Offscreen.model t in
      assert (model.seen = [ (W.Blue, expected) ]);
      assert (Curve.equal model.curves.blue expected);
      assert (Curve.equal model.curves.red identity))

let test_rejected_and_disabled () =
  let reject model = function
    | `Edit event -> App.Continue { model with seen = event :: model.seen }
    | other -> update model other
  in
  with_view ~update:reject initial (fun t ->
      let before = Offscreen.rgb t in
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      let model = Offscreen.model t in
      assert (model.curves = initial.curves);
      assert (model.seen = [ (W.Red, moved); (W.Red, inserted) ]);
      assert (Bytes.equal before (Offscreen.rgb t)));
  with_view { initial with enabled = false; channel = W.Blue } (fun t ->
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      assert ((Offscreen.model t).seen = []);
      assert (App.Inbox.post (Offscreen.inbox t) `Enable);
      Offscreen.flush t;
      Offscreen.drag t ~from:(80, 80) ~to_:(40, 40);
      assert ((Offscreen.model t).seen = [ (W.Blue, moved); (W.Blue, inserted) ]))

let () =
  test_each_channel ();
  test_constant_values ();
  test_channel_snapshot ();
  test_model_updates ();
  test_rejected_and_disabled ();
  print_endline "BUI color curve tests passed"
