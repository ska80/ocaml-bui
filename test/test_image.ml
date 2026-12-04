open Bui
module W = Widget
module V = Value

let rgba r g b a =
  String.init 4 (fun i ->
      Char.chr
        (match i with
        | 0 -> r
        | 1 -> g
        | 2 -> b
        | _ -> a))

let red = (255, 0, 0)

let green = (0, 255, 0)

let blue = (0, 0, 255)

let solid ~width ~height (r, g, b) =
  let pixel = rgba r g b 255 in
  Image.rgba8 ~width ~height
    (String.init (width * height * 4) (fun i -> pixel.[i mod 4]))

let pixel ~width pixels x y =
  let index = 3 * ((width * y) + x) in
  let get i = Char.code (Bytes.get pixels (index + i)) in
  (get 0, get 1, get 2)

let snapshot width height view =
  Offscreen.with_view ~width ~height ~init:()
    ~update:(fun () _ -> App.Continue ())
    view Offscreen.rgb

let test_pixels_and_copy () =
  let data =
    Bytes.of_string
      (rgba 255 0 0 255 ^ rgba 0 255 0 255 ^ rgba 0 0 255 255 ^ rgba 100 20 80 0)
  in
  let image = Image.rgba8_of_bytes ~width:2 ~height:2 data in
  assert (Image.size image = (2, 2));
  Bytes.fill data 0 (Bytes.length data) '\000';
  let background = snapshot 2 2 (W.column []) in
  let frame = snapshot 2 2 (W.image ~fit:Image.Fill (V.const image)) in
  assert (pixel ~width:2 frame 0 0 = red);
  assert (pixel ~width:2 frame 1 0 = green);
  assert (pixel ~width:2 frame 0 1 = blue);
  assert (pixel ~width:2 frame 1 1 = pixel ~width:2 background 1 1)

let test_fits () =
  let image = V.const (solid ~width:4 ~height:2 red) in
  let sample view = pixel ~width:12 (snapshot 12 12 view) in
  let background = sample (W.column []) 1 1 in
  assert (sample (W.image image) 1 1 = background);
  assert (sample (W.image image) 6 4 = red);
  assert (sample (W.image ~fit:Image.Cover image) 1 1 = red);
  assert (sample (W.image ~fit:Image.Fill image) 1 1 = red);
  assert (sample (W.image ~fit:Image.Center image) 6 4 = background);
  assert (sample (W.image ~fit:Image.Center image) 6 6 = red);
  assert (sample (W.image ~fit:Image.Scale_down image) 6 4 = background);
  assert (sample (W.image ~fit:Image.Scale_down image) 6 6 = red);
  let narrower = snapshot 2 2 (W.image ~height:2 ~fit:Image.Scale_down image) in
  assert (pixel ~width:2 narrower 0 1 = red)

let test_model_swap () =
  let landscape = solid ~width:4 ~height:2 red
  and portrait = solid ~width:2 ~height:4 blue in
  let view =
    W.column ~spacing:0
      [
        W.image ~height:16 (V.from_model Fun.id);
        W.button ~text:"Swap" ~on_click:() ();
      ]
  in
  let update image () =
    App.Continue (if image == landscape then portrait else landscape)
  in
  let background = pixel ~width:32 (snapshot 32 52 (W.column [])) 2 4 in
  Offscreen.with_view ~width:32 ~height:52 ~init:landscape ~update view
    (fun t ->
      assert (pixel ~width:32 (Offscreen.rgb t) 2 4 = red);
      Offscreen.click t ~x:12 ~y:24;
      assert (Offscreen.model t == portrait);
      let changed = Offscreen.rgb t in
      assert (pixel ~width:32 changed 2 4 = background);
      assert (pixel ~width:32 changed 16 4 = blue);
      Offscreen.click t ~x:12 ~y:24;
      assert (Offscreen.model t == landscape);
      assert (pixel ~width:32 (Offscreen.rgb t) 2 4 = red);
      assert (Offscreen.render t = 0))

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_validation () =
  expect_invalid (fun () -> Image.rgba8 ~width:0 ~height:1 "");
  expect_invalid (fun () -> Image.rgba8 ~width:4097 ~height:1 "");
  expect_invalid (fun () -> Image.rgba8 ~width:1 ~height:1 "RGB");
  expect_invalid (fun () ->
      Image.rgba8_of_bytes ~width:1 ~height:1 (Bytes.make 5 '\000'));
  let image = V.const (solid ~width:1 ~height:1 red) in
  expect_invalid (fun () -> W.image ~height:0 image);
  expect_invalid (fun () -> W.image ~width:4097 image)

let () =
  test_pixels_and_copy ();
  test_fits ();
  test_model_swap ();
  test_validation ();
  print_endline "BUI image tests passed"
