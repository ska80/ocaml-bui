open Bui
module W = Widget
module V = Value

type message = Select of int | Close

module Items : Element with type model = int option and type msg = message =
struct
  type model = int option

  type msg = message

  let spec =
    let rows =
      List.init 30 (fun index ->
          let item = index + 1 in
          W.button
            ~text:(Printf.sprintf "Item %02d" item)
            ~on_click:(Select item) ())
    in
    spec (W.scroll ~height_units:8 (W.column ~spacing:4 rows))
end

let view : (int option, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.from_model (function
          | None -> "Select an item from the list."
          | Some item -> Printf.sprintf "Selected item %02d" item));
      (module Items);
      W.button ~text:"Close" ~on_click:Close ();
    ]

let update _ = function
  | Select item -> App.Continue (Some item)
  | Close -> App.Quit

let () =
  App.run ~title:"BUI scroll list" ~width:340 ~height:250 ~init:None ~update
    view
