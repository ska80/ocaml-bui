open Bui

type message = Close

let preview path =
  match Image.load_file ~max_width:768 ~max_height:512 path with
  | Error error ->
      prerr_endline (Image.error_message error);
      exit 1
  | Ok image ->
      let width, height = Image.size image in
      let view : (unit, message) element =
        Widget.column ~padding:12 ~spacing:8
          [
            Widget.label
              (Value.const
                 (Printf.sprintf "Decoded image: %d x %d pixels" width height));
            Widget.image ~height:320 (Value.const image);
            Widget.button ~text:"Close" ~on_click:Close ();
          ]
      in
      App.run ~title:"BUI image file" ~width:500 ~height:400 ~init:()
        ~update:(fun () Close -> App.Quit)
        view

let () =
  match Array.to_list Sys.argv with
  | [ _; path ] -> preview path
  | _ ->
      prerr_endline "Usage: image_file IMAGE";
      exit 2
