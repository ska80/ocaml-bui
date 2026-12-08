open Bui
module W = Widget
module V = Value

type model = { frame : int; opacity : float; keys : (int * float) list }

type message = Frame of int | Opacity of float | Keyframe of bool | Close

let keyed model = List.mem_assoc model.frame model.keys

let save model opacity =
  (model.frame, opacity) :: List.remove_assoc model.frame model.keys

let update model = function
  | Frame frame ->
      let opacity =
        Option.value (List.assoc_opt frame model.keys) ~default:model.opacity
      in
      App.Continue { model with frame; opacity }
  | Opacity opacity ->
      let keys = if keyed model then save model opacity else model.keys in
      App.Continue { model with opacity; keys }
  | Keyframe present ->
      let keys =
        if present then save model model.opacity
        else List.remove_assoc model.frame model.keys
      in
      App.Continue { model with keys }
  | Close -> App.Quit

let view =
  let marker =
    W.decorator ~value:(V.from_model keyed)
      ~on_change:(fun value -> Keyframe value)
      ()
    |> W.tooltip "Save or remove the opacity at this frame."
    |> W.row_weight (V.const 0)
  in
  W.column ~padding:12 ~spacing:8
    [
      W.int_input ~label:"Frame" ~min:1 ~max:100
        ~value:(V.from_model (fun m -> m.frame))
        ~on_change:(fun frame -> Frame frame)
        ();
      W.row ~spacing:8
        [
          W.slider ~label:"Opacity" ~min:0. ~max:1.
            ~value:(V.from_model (fun m -> m.opacity))
            ~on_change:(fun opacity -> Opacity opacity)
            ();
          marker;
        ];
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "%d saved frames. %s" (List.length m.keys)
               (if keyed m then "This frame has a saved opacity."
                else "This frame has no saved opacity.")));
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI keyframe markers" ~width:480 ~height:160
    ~init:{ frame = 1; opacity = 0.5; keys = [] }
    ~update view
