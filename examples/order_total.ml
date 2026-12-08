open Bui
module W = Widget
module V = Value

type model = { quantity : int; unit_price : int }

type message = Quantity of int | Price of int | Close

let quantity = V.from_model (fun m -> m.quantity)

let unit_price = V.from_model (fun m -> m.unit_price)

let total = V.map2 ( * ) quantity unit_price

let total_text =
  V.map
    (fun cents ->
      Printf.sprintf "Total: $%d.%02d" (cents / 100) (cents mod 100))
    total

let update model = function
  | Quantity quantity -> App.Continue { model with quantity }
  | Price unit_price -> App.Continue { model with unit_price }
  | Close -> App.Quit

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label (V.const "Order total in US dollars");
      W.int_input ~label:"Quantity" ~min:0 ~max:1000 ~value:quantity
        ~on_change:(fun value -> Quantity value)
        ();
      W.int_input ~label:"Unit price (US cents)" ~min:0 ~max:100_000
        ~value:unit_price
        ~on_change:(fun value -> Price value)
        ();
      W.label total_text;
      W.button ~text:"Close" ~on_click:Close ();
    ]

let () =
  App.run ~title:"BUI derived values" ~width:360 ~height:180
    ~init:{ quantity = 2; unit_price = 1250 }
    ~update view
