open Bui
module W = Widget
module V = Value

let front = Direction.make ~x:0. ~y:0. ~z:1.

let assert_near a b =
  let ax, ay, az = Direction.coordinates a in
  let bx, by, bz = Direction.coordinates b in
  assert (abs_float (ax -. bx) < 1e-6);
  assert (abs_float (ay -. by) < 1e-6);
  assert (abs_float (az -. bz) < 1e-6)

let with_direction ?(enabled = V.const true) value init update use =
  Offscreen.with_view ~width:100 ~height:100 ~init ~update
    (W.direction ~enabled ~value ~on_change:(fun d -> `Change d) ())
    use

let test_values () =
  assert (Direction.coordinates front = (0., 0., 1.));
  let d = Direction.make ~x:(-3.) ~y:0. ~z:4. in
  let x, y, z = Direction.coordinates d in
  assert (x < 0. && y = 0. && z > 0.);
  assert (abs_float ((x *. x) +. (z *. z) -. 1.) < 1e-6);
  assert (Direction.equal d (Direction.make ~x:(-6.) ~y:0. ~z:8.));
  assert_near
    (Direction.make ~x:max_float ~y:max_float ~z:max_float)
    (Direction.make ~x:1. ~y:1. ~z:1.);
  assert_near
    (Direction.make ~x:Float.min_float ~y:(-.Float.min_float) ~z:0.)
    (Direction.make ~x:1. ~y:(-1.) ~z:0.);
  let reject x y z =
    match Direction.make ~x ~y ~z with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "Expected invalid direction coordinates to be rejected"
  in
  List.iter
    (fun (x, y, z) -> reject x y z)
    [ (0., 0., 0.); (nan, 0., 1.); (0., infinity, 1.); (1., 0., neg_infinity) ]

let test_snapshots () =
  with_direction (V.from_model fst) (front, [])
    (fun (_, seen) (`Change d) -> App.Continue (d, d :: seen))
    (fun view ->
      Offscreen.drag view ~from:(26, 50) ~to_:(50, 26);
      let current, seen = Offscreen.model view in
      let left = Direction.make ~x:(-0.5) ~y:0. ~z:(sqrt 0.75) in
      let up = Direction.make ~x:0. ~y:0.5 ~z:(sqrt 0.75) in
      assert_near current up;
      (match seen with
      | [ moved; pressed ] ->
          assert_near moved up;
          assert_near pressed left
      | _ -> failwith "Expected independent press and drag snapshots");
      (* Coordinates outside the sphere project to its rim. *)
      Offscreen.click view ~x:99 ~y:50;
      let current, seen = Offscreen.model view in
      assert_near current (Direction.make ~x:1. ~y:0. ~z:0.);
      assert_near (List.nth seen (List.length seen - 1)) left)

let test_model_updates () =
  let update (_, seen) = function
    | `Set d -> App.Continue (d, seen)
    | `Change d -> App.Continue (d, d :: seen)
  in
  with_direction (V.from_model fst) (front, []) update (fun view ->
      let before = Offscreen.rgb view in
      let back = Direction.make ~x:(-1.) ~y:(-2.) ~z:(-3.) in
      assert (App.Inbox.post (Offscreen.inbox view) (`Set back));
      Offscreen.flush view;
      let current, seen = Offscreen.model view in
      assert (Direction.equal current back && seen = []);
      assert (not (Bytes.equal before (Offscreen.rgb view)));
      Offscreen.click view ~x:50 ~y:50;
      let current, seen = Offscreen.model view in
      assert_near current front;
      assert (seen <> []))

let test_rejection () =
  with_direction (V.from_model Fun.id) front
    (fun d (`Change _) -> App.Continue d)
    (fun view ->
      Offscreen.move_pointer view ~x:26 ~y:50;
      let before = Offscreen.rgb view in
      Offscreen.drag view ~from:(26, 50) ~to_:(50, 26);
      assert (Direction.equal (Offscreen.model view) front);
      assert (Bytes.equal before (Offscreen.rgb view)))

let test_disabled () =
  with_direction ~enabled:(V.const false) (V.const front) []
    (fun seen (`Change d) -> App.Continue (d :: seen))
    (fun view ->
      Offscreen.drag view ~from:(26, 50) ~to_:(50, 26);
      assert (Offscreen.model view = []))

let () =
  test_values ();
  test_snapshots ();
  test_model_updates ();
  test_rejection ();
  test_disabled ();
  print_endline "BUI direction tests passed"
