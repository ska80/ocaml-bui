open Bui

let ppm width height rgb = Printf.sprintf "P6\n%d %d\n255\n%s" width height rgb

let sample = ppm 2 2 "\xff\x00\x00\x00\xff\x00\x00\x00\xff\xff\xff\xff"

(* The valid GIF that exercises the pinned kit's disabled decoder. *)
let gif =
  "\x47\x49\x46\x38\x39\x61\x01\x00\x01\x00\xf0\x00\x00\xff\x00\x00"
  ^ "\x00\x00\x00\x21\xff\x0b\x4e\x45\x54\x53\x43\x41\x50\x45\x32\x2e"
  ^ "\x30\x03\x01\x00\x00\x00\x21\xf9\x04\x00\x14\x00\x00\x00\x2c\x00"
  ^ "\x00\x00\x00\x01\x00\x01\x00\x00\x02\x02\x44\x01\x00\x21\xf9\x04"
  ^ "\x00\x14\x00\x00\x00\x2c\x00\x00\x00\x00\x01\x00\x01\x00\x80\x00"
  ^ "\x00\xff\x00\x00\x00\x02\x02\x44\x01\x00\x3b"

(* Two lossless 1 x 1 WebP frames, red then blue. *)
let animated =
  "\x52\x49\x46\x46\x84\x00\x00\x00\x57\x45\x42\x50\x56\x50\x38\x58"
  ^ "\x0a\x00\x00\x00\x02\x00\x00\x00\x00\x00\x00\x00\x00\x00\x41\x4e"
  ^ "\x49\x4d\x06\x00\x00\x00\xff\xff\xff\xff\x00\x00\x41\x4e\x4d\x46"
  ^ "\x28\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
  ^ "\xc8\x00\x00\x02\x56\x50\x38\x4c\x0f\x00\x00\x00\x2f\x00\x00\x00"
  ^ "\x00\x07\x10\xfd\x8f\xfe\x07\x22\xa2\xff\x01\x00\x41\x4e\x4d\x46"
  ^ "\x28\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
  ^ "\xc8\x00\x00\x00\x56\x50\x38\x4c\x0f\x00\x00\x00\x2f\x00\x00\x00"
  ^ "\x00\x07\x10\xd1\xff\xfe\x07\x22\xa2\xff\x01\x00"

let require_image = function
  | Ok image -> image
  | Error error -> failwith (Image.error_message error)

let render image =
  let width, height = Image.size image in
  Offscreen.with_view ~width ~height ~init:()
    ~update:(fun () _ -> App.Continue ())
    (Widget.image ~fit:Image.Fill (Value.const image))
    Offscreen.rgb
  |> Bytes.to_string

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected Invalid_argument"

let test_decode () =
  let image = require_image (Image.decode sample) in
  assert (Image.size image = (2, 2));
  assert (render image = "\xff\x00\x00\x00\xff\x00\x00\x00\xff\xff\xff\xff");
  let red = "\xff\x00\x00" in
  let landscape = ppm 8 4 (String.init 96 (fun i -> red.[i mod 3])) in
  let preview =
    require_image (Image.decode ~max_width:4 ~max_height:3 landscape)
  in
  assert (Image.size preview = (4, 2));
  assert (render preview = String.init 24 (fun i -> red.[i mod 3]));
  let first = require_image (Image.decode animated) in
  assert (Image.size first = (1, 1));
  assert (render first = red)

let test_errors () =
  assert (Image.decode "" = Error Image.Invalid_image);
  assert (Image.decode "Not an encoded image" = Error Image.Invalid_image);
  assert (Image.decode (ppm 2 2 "") = Error Image.Invalid_image);
  assert (Image.decode (ppm 8192 8192 "") = Error Image.Too_large);
  assert (Image.decode gif = Error (Image.Unsupported_format "GIF"));
  expect_invalid (fun () -> Image.decode ~max_width:0 sample);
  expect_invalid (fun () -> Image.decode ~max_height:4097 sample);
  expect_invalid (fun () -> Image.load_file "invalid\000path")

let expect_read_error path =
  match Image.load_file path with
  | Error (Image.Read_error _) -> ()
  | _ -> failwith (Printf.sprintf "Expected a file read error for %S" path)

let test_file () =
  let path = Filename.temp_file "bui-image-" ".ppm" in
  Fun.protect
    ~finally:(fun () -> if Sys.file_exists path then Sys.remove path)
    (fun () ->
      Out_channel.with_open_bin path (fun out -> output_string out sample);
      let image = require_image (Image.load_file path) in
      assert (render image = render (require_image (Image.decode sample)));
      Out_channel.with_open_bin path (fun out ->
          Out_channel.seek out 33554432L;
          output_char out '\000');
      assert (Image.load_file path = Error Image.Too_large);
      Sys.remove path;
      expect_read_error path)

let test_non_regular_file () =
  expect_read_error (Filename.get_temp_dir_name ());
  let path = Filename.temp_file "bui-image-" ".fifo" in
  Sys.remove path;
  Unix.mkfifo path 0o600;
  (* No process opens the write end. A blocking open would wait indefinitely. *)
  Fun.protect
    ~finally:(fun () -> Sys.remove path)
    (fun () -> expect_read_error path)

let () =
  test_decode ();
  test_errors ();
  test_file ();
  test_non_regular_file ();
  print_endline "BUI image decode tests passed"
