open Bui
module Inbox = App.Inbox

type state = Loading | Ready of Image.t | Failed of Image.decode_error

type message = Loaded of (Image.t, Image.decode_error) result | Close

let blank = Image.rgba8 ~width:1 ~height:1 "\000\000\000\000"

let status = function
  | Loading -> "Loading image..."
  | Ready image ->
      let width, height = Image.size image in
      Printf.sprintf "Decoded image: %d x %d pixels" width height
  | Failed error -> Image.error_message error

let view : (state, message) element =
  Widget.column ~padding:12 ~spacing:8
    [
      Widget.label (Value.from_model status);
      Widget.image ~height:300
        (Value.from_model (function
          | Ready image -> image
          | _ -> blank));
      Widget.button ~text:"Close" ~on_click:Close ();
    ]

let update _ = function
  | Loaded (Ok image) -> App.Continue (Ready image)
  | Loaded (Error error) -> App.Continue (Failed error)
  | Close -> App.Quit

let open_preview path =
  let worker = ref None in
  let on_ready inbox =
    worker :=
      Some
        (Domain.spawn (fun () ->
             let image = Image.load_file ~max_width:768 ~max_height:512 path in
             ignore (Inbox.post inbox (Loaded image))))
  in
  Fun.protect
    ~finally:(fun () -> Option.iter Domain.join !worker)
    (fun () ->
      App.run ~title:"BUI background image" ~width:500 ~height:380 ~init:Loading
        ~update ~on_ready view)

let choose_image () =
  let choice = ref None in
  let update () result =
    choice := result;
    App.Quit
  in
  let filters =
    [
      File_filter.extensions ~label:"Common images"
        [ "png"; "jpg"; "jpeg"; "webp"; "bmp"; "ppm"; "pnm"; "qoi" ];
      File_filter.all ();
    ]
  in
  App.run ~title:"BUI choose image" ~width:820 ~height:500 ~init:() ~update
    (Widget.file_browser ~filters ~on_result:Fun.id ());
  Option.iter open_preview !choice

let () =
  match Array.to_list Sys.argv with
  | [ _ ] -> choose_image ()
  | [ _; path ] -> open_preview path
  | _ ->
      prerr_endline "Usage: background_image [IMAGE]";
      exit 2
