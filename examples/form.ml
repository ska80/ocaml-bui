open Bui
module W = Widget
module V = Value

type format = Png | Jpeg | Webp

type state = { name : string; format : format; status : string }

type message =
  | Name of string
  | Format of format
  | Submit of string
  | Preview
  | Close

let init = { name = ""; format = Png; status = "Choose a name and format." }

let extension = function
  | Png -> "png"
  | Jpeg -> "jpg"
  | Webp -> "webp"

let preview model name =
  let name = String.trim name in
  let status =
    if name = "" then "Enter a name."
    else Printf.sprintf "Preview: %s.%s" name (extension model.format)
  in
  App.Continue { model with status }

let update model = function
  | Name name -> App.Continue { model with name }
  | Format format -> App.Continue { model with format }
  | Submit name -> preview model name
  | Preview -> preview model model.name
  | Close -> App.Quit

module Fields : Element with type model = state and type msg = message = struct
  type model = state

  type msg = message

  let name =
    W.text_input ~placeholder:"File name"
      ~value:(V.from_model (fun m -> m.name))
      ~on_change:(fun name -> Name name)
      ~on_submit:(fun name -> Submit name)
      ()

  let format =
    W.dropdown ~label:"Format" ~equal:( = )
      ~choices:[ (Png, "PNG"); (Jpeg, "JPEG"); (Webp, "WebP") ]
      ~value:(V.from_model (fun m -> m.format))
      ~on_change:(fun format -> Format format)
      ()
    |> W.size_request ~width:(V.const 150)
    |> W.row_weight (V.const 0)

  let spec = spec (W.box ~padding:10 [ W.row ~spacing:8 [ name; format ] ])
end

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Image name preview");
      (module Fields);
      W.label (V.from_model (fun m -> m.status));
      W.row ~spacing:8
        [
          W.button ~text:"Preview" ~on_click:Preview
            ~enabled:(V.from_model (fun m -> String.trim m.name <> ""))
            ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
    ]

let () =
  App.run ~title:"BUI image name preview" ~width:360 ~height:200 ~init ~update
    view
