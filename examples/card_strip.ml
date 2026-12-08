open Bui
module W = Widget
module V = Value

type message = Scroll of W.scroll_request | Close

let total = 16

let visible = 4

let range first =
  let fraction index = float_of_int index /. float_of_int total in
  (fraction first, fraction (first + visible))

let update first = function
  | Close -> App.Quit
  | Scroll request ->
      let next =
        match request with
        | W.Move_to fraction ->
            int_of_float (Float.round (fraction *. float_of_int total))
        | W.Scroll_units count -> first + count
        | W.Scroll_pages count -> first + (count * visible)
      in
      App.Continue (max 0 (min (total - visible) next))

let strip =
  W.keyed_row ~spacing:6
    ~keys:(fun first ->
      List.init visible (fun i -> string_of_int (first + i + 1)))
    ~item:(fun key -> W.box ~padding:8 [ W.label (V.const ("Card " ^ key)) ])
    ()

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.from_model (fun first ->
             Printf.sprintf "Cards %d to %d of %d" (first + 1) (first + visible)
               total));
      strip;
      W.scrollbar ~orientation:W.Horizontal ~range:(V.from_model range)
        ~on_scroll:(fun request -> Scroll request)
        ();
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI card strip" ~width:440 ~height:150 ~init:0 ~update view
